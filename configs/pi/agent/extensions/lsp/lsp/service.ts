/** One language-server client per server and project root. */

import { EventEmitter } from "node:events";
import * as fsp from "node:fs/promises";
import * as path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { launchLSP, type LSPProcess } from "./launch.js";
import { Connection } from "./rpc.js";
import { findRoot, getServersForFile, type LSPServerDef } from "./servers.js";


export interface LSPDiagnostic {
	severity: 1 | 2 | 3 | 4;
	message: string;
	range: {
		start: { line: number; character: number };
		end: { line: number; character: number };
	};
	code?: string | number;
	source?: string;
}

interface ClientEntry {
	serverId: string;
	root: string;
	connection: Connection;
	process: LSPProcess;
	alive: boolean;
	openDocs: Set<string>;
	versions: Map<string, number>;
	syncTimes: Map<string, number>;
	diagnostics: Map<string, LSPDiagnostic[]>;
	diagEmitter: EventEmitter;
	hasDiagnosticProvider: boolean;
	refreshSeen: boolean;
}


const LANG_IDS: Record<string, string> = {
	".ts": "typescript",
	".tsx": "typescriptreact",
	".mts": "typescript",
	".cts": "typescript",
	".js": "javascript",
	".jsx": "javascriptreact",
	".mjs": "javascript",
	".cjs": "javascript",
	".py": "python",
	".pyi": "python",
	".go": "go",
	".nix": "nix",
	".lua": "lua",
	".c": "c",
	".h": "c",
	".cc": "cpp",
	".cpp": "cpp",
	".hpp": "cpp",
	".rs": "rust",
	".json": "json",
	".yaml": "yaml",
	".yml": "yaml",
	".sh": "shellscript",
	".bash": "shellscript",
	".css": "css",
	".scss": "scss",
	".html": "html",
	".just": "just",
};

function getLangId(filePath: string): string {
	const base = path.basename(filePath).toLowerCase();
	if (base === "justfile" || base === ".justfile") return "just";
	if (/^(docker-)?compose\.ya?ml$/.test(base)) return "yaml";
	const ext = filePath.substring(filePath.lastIndexOf("."));
	return LANG_IDS[ext] ?? "plaintext";
}

function normalize(p: string): string {
	return p.replace(/\\/g, "/");
}

function pathKey(filePath: string): string {
	return normalize(filePath);
}


export class LSPService {
	private clients = new Map<string, ClientEntry>();
	private starting = new Map<string, Promise<ClientEntry | undefined>>();
	private startingProcesses = new Set<LSPProcess>();
	private stopped = false;
	/** Client of the first server for this file that starts. */
	private async getClient(filePath: string): Promise<ClientEntry | undefined> {
		for (const server of getServersForFile(filePath)) {
			try {
				const client = await this.ensureClient(server, await findRoot(server, filePath));
				if (client) return client;
			} catch { /* try the next server */ }
		}
		return undefined;
	}

	async getDiagnostics(
		filePath: string,
		timeoutMs = 3000,
	): Promise<LSPDiagnostic[]> {
		const client = await this.getClient(filePath);
		if (!client) return [];
		try {
			await this.resyncStaleDocs(client);

			if (client.hasDiagnosticProvider) {
				const key = pathKey(filePath);
				const state = await this.openOrUpdate(client, filePath, await fsp.readFile(filePath, "utf-8"));
				const pull = async (): Promise<LSPDiagnostic[]> => {
					try {
						const result = await timedRequest(client.connection, "textDocument/diagnostic", {
							textDocument: { uri: pathToFileURL(filePath).href },
						}, timeoutMs);
						return ((result as Record<string, unknown>)?.items as LSPDiagnostic[] | undefined) ?? [];
					} catch (e) {
						if (e instanceof TimeoutError) {
							return [{ severity: 4 as const, message: `LSP timed out after ${timeoutMs}ms`, range: { start: { line: 0, character: 0 }, end: { line: 0, character: 0 } } }];
						}
						return [];
					}
				};
				const items = await pull();
				if (items.length > 0) return items;
				// rust-analyzer's pull lags its analysis; its diagnostic/refresh request marks results final.
				if (client.refreshSeen || state === "opened") {
					if (await this.waitForRefresh(client, Math.min(timeoutMs, 3000))) {
						const again = await pull();
						return again.length > 0 ? again : (client.diagnostics.get(key) ?? []);
					}
				}
				if (client.refreshSeen) {
					const cached = client.diagnostics.get(key);
					if (!cached || cached.length === 0) await this.waitForDiags(client, filePath, timeoutMs);
				} else if (!client.diagnostics.has(key)) {
					await this.waitForDiags(client, filePath, Math.min(timeoutMs, 3000));
				}
				return client.diagnostics.get(key) ?? [];
			}

			// Listen before syncing so a fast server cannot publish in between.
			client.diagnostics.delete(pathKey(filePath));
			const published = this.waitForDiags(client, filePath, timeoutMs);
			await this.openOrUpdate(client, filePath, await fsp.readFile(filePath, "utf-8"));
			await published;
			return client.diagnostics.get(pathKey(filePath)) ?? [];
		} catch { return []; }
	}

	async request(
		filePath: string,
		method: string,
		params: unknown,
		timeoutMs = 15_000,
	): Promise<unknown> {
		const client = await this.getClient(filePath);
		if (!client) throw new Error(`No LSP server started for ${filePath}`);
		await this.resyncStaleDocs(client);
		if (method.startsWith("textDocument/") && !client.openDocs.has(pathKey(filePath))) {
			await this.openOrUpdate(client, filePath, await fsp.readFile(filePath, "utf-8"));
			// Requests on a just-opened doc race the server's first analysis pass.
			await this.waitForDiags(client, filePath, 5000);
		}
		for (let attempt = 0; ; attempt++) {
			try {
				return await timedRequest(client.connection, method, params, timeoutMs);
			} catch (e) {
				// ContentModified: retry once, as editors do.
				if (attempt < 1 && (e as { code?: number })?.code === -32801) {
					await new Promise((r) => setTimeout(r, 150));
					continue;
				}
				throw e;
			}
		}
	}

	async shutdown(): Promise<void> {
		if (this.stopped) return;
		this.stopped = true;
		for (const process of this.startingProcesses) {
			try { process.process.kill(); } catch { /* ok */ }
		}
		for (const client of this.clients.values()) {
			client.alive = false;
			try { client.process.process.kill(); } catch { /* ok */ }
			try { client.process.process.stdin?.destroy(); } catch { /* ok */ }
			try { client.process.process.stdout?.destroy(); } catch { /* ok */ }
			try { client.process.process.stderr?.destroy(); } catch { /* ok */ }
			try { client.connection.dispose(); } catch { /* ok */ }
		}
		await Promise.allSettled(this.starting.values());
		this.clients.clear();
	}


	private async ensureClient(
		server: LSPServerDef,
		root: string,
	): Promise<ClientEntry | undefined> {
		if (this.stopped) return undefined;
		const key = `${server.id}:${normalize(root)}`;
		const existing = this.clients.get(key);
		if (existing) {
			if (existing.alive && !existing.process.process.killed && existing.process.process.exitCode === null) return existing;
			try { existing.process.process.kill(); } catch { /* ok */ }
			try { existing.connection.dispose(); } catch { /* ok */ }
			this.clients.delete(key);
		}

		const pending = this.starting.get(key);
		if (pending) return pending;
		const promise = this.startClient(server, root, key);
		this.starting.set(key, promise);
		try {
			return await promise;
		} finally {
			if (this.starting.get(key) === promise) this.starting.delete(key);
		}
	}

	private async startClient(
		server: LSPServerDef,
		root: string,
		key: string,
	): Promise<ClientEntry | undefined> {
		const proc = await launchLSP(server.cmd, root).catch(() => undefined);
		if (!proc) return undefined;
		this.startingProcesses.add(proc);
		try {
			if (this.stopped) {
				proc.process.kill();
				return undefined;
			}
			const connection = new Connection(proc.stdout, proc.stdin);
			const client: ClientEntry = {
				serverId: server.id,
				root,
				connection,
				process: proc,
				alive: true,
				openDocs: new Set(),
				versions: new Map(),
				syncTimes: new Map(),
				diagnostics: new Map(),
				diagEmitter: new EventEmitter(),
				hasDiagnosticProvider: false,
				refreshSeen: false,
			};

			connection.onNotification(
				"textDocument/publishDiagnostics",
				(params: { uri: string; diagnostics?: LSPDiagnostic[] }) => {
					const fp = uriToPath(params.uri);
					client.diagnostics.set(pathKey(fp), params.diagnostics ?? []);
					client.diagEmitter.emit("diag", pathKey(fp));
				},
			);
			connection.onRequest("workspace/workspaceFolders", () => [
				{ name: "root", uri: pathToFileURL(root).href },
			]);
			connection.onRequest("workspace/diagnostic/refresh", async () => {
				client.refreshSeen = true;
				client.diagEmitter.emit("refresh");
				return null;
			});
			connection.onRequest("client/registerCapability", async () => {});
			connection.onRequest("client/unregisterCapability", async () => {});
			connection.onRequest("workspace/configuration", (params: { items?: Array<{ section?: string }> }) =>
				(params?.items ?? []).map((item) => settingsSection(server.settings, item.section)),
			);
			connection.onRequest("window/workDoneProgress/create", async () => {});
			connection.onError(() => { client.alive = false; });
			connection.onClose(() => { client.alive = false; });
			proc.process.on("exit", () => { client.alive = false; });
			connection.listen();

			try {
				const initResult = await timedRequest(connection, "initialize", {
					processId: process.pid,
					rootUri: pathToFileURL(root).href,
					capabilities: {
						workspace: { workspaceFolders: true, configuration: true },
						textDocument: {
							synchronization: { didOpen: true, didChange: true },
							publishDiagnostics: { versionSupport: true },
						},
					},
					initializationOptions: server.initOptions,
				}, 10_000);
				const caps = (initResult as Record<string, unknown>)?.capabilities as Record<string, unknown> | undefined;
				if (caps?.diagnosticProvider || (caps?.textDocument as Record<string, unknown>)?.diagnosticProvider) {
					client.hasDiagnosticProvider = true;
				}
				connection.sendNotification("initialized", {});
			} catch {
				client.alive = false;
				try { connection.dispose(); } catch { /* ok */ }
				try { proc.process.kill(); } catch { /* ok */ }
				return undefined;
			}

			if (this.stopped || !client.alive) {
				client.alive = false;
				try { connection.dispose(); } catch { /* ok */ }
				try { proc.process.kill(); } catch { /* ok */ }
				return undefined;
			}
			this.clients.set(key, client);
			return client;
		} finally {
			this.startingProcesses.delete(proc);
		}
	}

	private async openOrUpdate(
		client: ClientEntry,
		filePath: string,
		content: string,
	): Promise<"opened" | "changed" | "none"> {
		if (!client.alive) return "none";
		const uri = pathToFileURL(filePath).href;
		const key = pathKey(filePath);
		const lang = getLangId(filePath);
		const syncedMtime = await fsp.stat(filePath).then((stat) => stat.mtimeMs).catch(() => 0);
		const first = !client.openDocs.has(pathKey(filePath));

		try {
			if (client.openDocs.has(key)) {
				const version = (client.versions.get(key) ?? 0) + 1;
				client.versions.set(key, version);
				client.connection.sendNotification("textDocument/didChange", {
					textDocument: { uri, version },
					contentChanges: [{ text: content }],
				});
			} else {
				client.versions.set(key, 0);
				client.connection.sendNotification("textDocument/didOpen", {
					textDocument: { uri, languageId: lang, version: 0, text: content },
				});
				client.openDocs.add(key);
			}
		} catch {
			client.alive = false;
			return "none";
		}
		client.syncTimes.set(key, syncedMtime);
		return first ? "opened" : "changed";
	}

	/** Re-sync open docs changed on disk since their last sync (e.g. by bash edits). */
	private async resyncStaleDocs(client: ClientEntry): Promise<void> {
		for (const key of client.openDocs) {
			try {
				const st = await fsp.stat(key);
				if (st.mtimeMs > (client.syncTimes.get(key) ?? 0)) {
					await this.openOrUpdate(client, key, await fsp.readFile(key, "utf-8"));
				}
			} catch {
				/* file gone — leave last known buffer */
			}
		}
	}

	/** Resolves true if the server sent workspace/diagnostic/refresh, false on timeout. */
	private waitForRefresh(client: ClientEntry, timeoutMs: number): Promise<boolean> {
		return new Promise((resolve) => {
			const onRefresh = () => {
				cleanup();
				resolve(true);
			};
			const timer = setTimeout(() => {
				cleanup();
				resolve(false);
			}, timeoutMs);
			const cleanup = () => {
				client.diagEmitter.off("refresh", onRefresh);
				clearTimeout(timer);
			};
			client.diagEmitter.on("refresh", onRefresh);
		});
	}

	/** Resolves true if a publishDiagnostics event arrived, false on timeout. */
	private waitForDiags(
		client: ClientEntry,
		filePath: string,
		timeoutMs: number,
	): Promise<boolean> {
		const key = pathKey(filePath);

		return new Promise((resolve) => {
			let debounceTimer: ReturnType<typeof setTimeout> | undefined;
			const DEBOUNCE_MS = 500;

			const cleanup = () => {
				client.diagEmitter.off("diag", onDiag);
				if (debounceTimer) clearTimeout(debounceTimer);
				clearTimeout(deadline);
			};

			const onDiag = (fp: string) => {
				if (fp !== key) return;
				if (debounceTimer) clearTimeout(debounceTimer);
				debounceTimer = setTimeout(() => {
					cleanup();
					resolve(true);
				}, DEBOUNCE_MS);
			};

			const deadline = setTimeout(() => {
				client.diagEmitter.off("diag", onDiag);
				if (debounceTimer) clearTimeout(debounceTimer);
				resolve(false);
			}, timeoutMs);

			client.diagEmitter.on("diag", onDiag);
		});
	}
}


/** The value at a dotted section ("nil", "rust-analyzer.cargo"), or null for the server's default. */
function settingsSection(settings: Record<string, unknown> | undefined, section?: string): unknown {
	if (!section) return settings ?? null;
	let value: unknown = settings;
	for (const key of section.split(".")) {
		if (typeof value !== "object" || value === null) return null;
		value = (value as Record<string, unknown>)[key];
	}
	return value ?? null;
}

function uriToPath(uri: string): string {
	try {
		return fileURLToPath(uri);
	} catch {
		return uri;
	}
}

class TimeoutError extends Error {
	constructor(ms: number) { super(`timed out after ${ms}ms`); }
}

async function timedRequest(
	conn: Connection,
	method: string,
	params: unknown,
	timeoutMs: number,
): Promise<unknown> {
	const request = conn.sendRequest(method, params);
	return new Promise((resolve, reject) => {
		const timer = setTimeout(() => reject(new TimeoutError(timeoutMs)), timeoutMs);
		request.then(
			(result) => {
				clearTimeout(timer);
				resolve(result);
			},
			(error) => {
				clearTimeout(timer);
				reject(error);
			},
		);
	});
}
