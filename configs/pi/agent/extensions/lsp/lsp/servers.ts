/** Servers from lib/lsp.nix, passed in by the sandbox as $PI_LSP_SERVERS. */

import * as fs from "node:fs";
import * as path from "node:path";

interface RegistryEntry {
	config?: { settings?: Record<string, unknown>; init_options?: Record<string, unknown> };
	agent?: { cmd: string[]; files: string[]; root_markers: string[] };
}

export interface LSPServerDef {
	id: string;
	cmd: string[];
	files: string[];
	rootMarkers: string[];
	settings?: Record<string, unknown>;
	initOptions?: Record<string, unknown>;
}

function loadServers(): LSPServerDef[] {
	const file = process.env.PI_LSP_SERVERS;
	if (!file) return [];
	const registry = JSON.parse(fs.readFileSync(file, "utf8")) as Record<string, RegistryEntry>;
	return Object.entries(registry).flatMap(([id, entry]) =>
		entry.agent
			? [{
				id,
				cmd: entry.agent.cmd,
				files: entry.agent.files.map((f) => f.toLowerCase()),
				rootMarkers: entry.agent.root_markers,
				settings: entry.config?.settings,
				initOptions: entry.config?.init_options,
			}]
			: [],
	);
}

export const SERVERS = loadServers();

/** `files` entries are extensions (".rs") or exact basenames ("justfile"). */
export function getServersForFile(filePath: string): LSPServerDef[] {
	const base = path.basename(filePath).toLowerCase();
	const ext = path.extname(filePath).toLowerCase();
	return SERVERS.filter((s) => s.files.includes(base) || (ext !== "" && s.files.includes(ext)));
}

/** Nearest ancestor holding a root marker, else the file's own directory. */
export async function findRoot(server: LSPServerDef, filePath: string): Promise<string> {
	const start = path.dirname(path.resolve(filePath));
	for (let dir = start; ; dir = path.dirname(dir)) {
		for (const marker of server.rootMarkers) {
			if (fs.existsSync(path.join(dir, marker))) return dir;
		}
		if (dir === path.dirname(dir)) return start;
	}
}
