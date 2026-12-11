/** LSP for pi: diagnostics after write/edit, plus navigation queries. Servers come from lib/lsp.nix. */

import * as path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import {
	DEFAULT_MAX_BYTES,
	DEFAULT_MAX_LINES,
	truncateHead,
	type ExtensionAPI,
} from "@earendil-works/pi-coding-agent";
import { Text } from "@earendil-works/pi-tui";
import { StringEnum } from "@earendil-works/pi-ai";
import { Type } from "typebox";
import { getServersForFile } from "./lsp/servers.js";
import { type LSPDiagnostic, LSPService } from "./lsp/service.js";

let service: LSPService | undefined;

const TIMEOUT_MS = 15_000;

/** Errors and warnings, one per line; empty when there are none. */
function formatDiagnostics(diags: LSPDiagnostic[]): string {
	return diags
		.filter((d) => d.severity <= 2)
		.map((d) => `L${d.range.start.line + 1}:${d.range.start.character + 1} ${severityLabel(d.severity)}: ${d.message}`)
		.join("\n");
}

function formatLocations(
	result: unknown,
	action: string,
	cwd: string,
	filePath: string,
): string | undefined {
	if (
		!["definition", "declaration", "implementation", "type_definition", "references", "document_highlights"].includes(action)
	) return undefined;

	const values = Array.isArray(result) ? result : result == null ? [] : [result];
	const locations = values.flatMap((value) => {
		if (typeof value !== "object" || value === null) return [];
		const item = value as {
			uri?: string;
			targetUri?: string;
			range?: { start?: { line?: number; character?: number } };
			targetRange?: { start?: { line?: number; character?: number } };
			targetSelectionRange?: { start?: { line?: number; character?: number } };
		};
		const uri = item.uri ?? item.targetUri ?? (action === "document_highlights" ? pathToFileURL(filePath).href : undefined);
		const position = item.targetSelectionRange?.start ?? item.range?.start ?? item.targetRange?.start;
		if (!uri || position?.line === undefined || position.character === undefined) return [];
		let target = uri;
		try { target = fileURLToPath(uri); } catch { /* non-file URI */ }
		return [`${path.relative(cwd, target)}:${position.line + 1}:${position.character + 1}`];
	});
	return locations.length > 0 ? locations.join("\n") : undefined;
}

function severityLabel(s: number): string {
	switch (s) {
		case 1:
			return "error";
		case 2:
			return "warning";
		case 3:
			return "info";
		case 4:
			return "hint";
		default:
			return "error";
	}
}

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "lsp_diagnostics",
		label: "LSP Diagnostics",
		description:
			"Run LSP type-checking on a file and return diagnostics (errors/warnings). " +
			"Use after editing TypeScript/JavaScript, Python, Go, Rust, Nix, C/C++, shell, Lua, justfile, or docker-compose files to catch errors.",
		promptSnippet: "Check a file for LSP type errors",
		promptGuidelines: [
			"After changing a source file through bash (sed/awk/redirect), run lsp_diagnostics on it; write/edit results already include diagnostics. Prefer it over a full compiler run for per-file checks; keep the full build for a final project-wide check.",
		],
		parameters: Type.Object({
			path: Type.String({ description: "Path to the file to check" }),
		}),

		async execute(_id, params, _signal, _onUpdate, ctx) {
			const current = service;
			if (!current) throw new Error("LSP service not started — no active session");

			const filePath = path.resolve(ctx.cwd, params.path.replace(/^@/, ""));
			if (getServersForFile(filePath).length === 0) {
				throw new Error(
					`No LSP server registered for extension: ${path.extname(filePath)}`,
				);
			}

			const diags = await current.getDiagnostics(filePath, TIMEOUT_MS);
			const text = formatDiagnostics(diags) || "✓ no issues";

			return {
				content: [{ type: "text", text }],
				details: { file: filePath, diagnostics: diags },
			};
		},

		renderCall(args, theme) {
			return new Text(
				theme.fg("toolTitle", theme.bold("lsp_diagnostics ")) +
					theme.fg("muted", path.basename(args.path)),
				0,
				0,
			);
		},

		renderResult(result, { expanded }, theme) {
			const details = result.details as
				| {
						diagnostics: Array<{
							severity: number;
							message: string;
							range: { start: { line: number } };
						}>;
				  }
				| undefined;
			const diags = details?.diagnostics ?? [];
			const errors = diags.filter((d) => d.severity === 1).length;
			const warnings = diags.filter((d) => d.severity === 2).length;

			if (diags.length === 0) {
				return new Text(theme.fg("success", "✓ clean"), 0, 0);
			}

			const parts: string[] = [];
			if (errors > 0) parts.push(theme.fg("error", `${errors} err`));
			if (warnings > 0) parts.push(theme.fg("warning", `${warnings} warn`));
			const info = diags.length - errors - warnings;
			if (info > 0) parts.push(theme.fg("dim", `${info} info`));

			let line = parts.join(" ");

			if (expanded) {
				for (const d of diags.filter((d) => d.severity <= 2)) {
					const color = d.severity === 1 ? "error" : "warning";
					line +=
						"\n  " +
						theme.fg(color, `L${d.range.start.line + 1}: ${d.message}`);
				}
			}

			return new Text(line, 0, 0);
		},
	});

	pi.registerTool({
		name: "lsp",
		label: "LSP",
		description:
			"Use language-server hover, definition/declaration, implementation, type definition, references, completion, signature help, or symbol search. " +
			"Positions are zero-based; workspace_symbols needs a project file and query. Results are bounded to reduce context use.",
		promptSnippet: "Find definitions, references, and type info without reading whole files",
		promptGuidelines: [
			"Use lsp definition, references, implementation, or workspace_symbols to locate code before reading or searching whole files; use hover or type_definition for focused symbol details.",
		],
		parameters: Type.Object({
			action: StringEnum([
				"hover",
				"definition",
				"declaration",
				"implementation",
				"type_definition",
				"references",
				"completion",
				"signature_help",
				"document_highlights",
				"document_symbols",
				"workspace_symbols",
			] as const),
			path: Type.String({ description: "Source file path; anchor file for workspace_symbols" }),
			line: Type.Optional(Type.Integer({ minimum: 0, description: "Zero-based line" })),
			character: Type.Optional(Type.Integer({ minimum: 0, description: "Zero-based character" })),
			query: Type.Optional(Type.String({ description: "Required symbol query for workspace_symbols" })),
		}),
		async execute(_id, params, _signal, _onUpdate, ctx) {
			const current = service;
			if (!current) throw new Error("LSP service not started — no active session");
			const filePath = path.resolve(ctx.cwd, params.path.replace(/^@/, ""));
			if (getServersForFile(filePath).length === 0) {
				throw new Error(`No LSP server registered for extension: ${path.extname(filePath)}`);
			}

			const textDocument = { uri: pathToFileURL(filePath).href };
			let method: string;
			let request: Record<string, unknown>;
			const positionMethods: Partial<Record<typeof params.action, string>> = {
				hover: "textDocument/hover",
				definition: "textDocument/definition",
				declaration: "textDocument/declaration",
				implementation: "textDocument/implementation",
				type_definition: "textDocument/typeDefinition",
				references: "textDocument/references",
				completion: "textDocument/completion",
				signature_help: "textDocument/signatureHelp",
				document_highlights: "textDocument/documentHighlight",
			};
			const positionMethod = positionMethods[params.action];
			if (positionMethod) {
				if (params.line === undefined || params.character === undefined) {
					throw new Error(`${params.action} requires zero-based line and character`);
				}
				method = positionMethod;
				request = {
					textDocument,
					position: { line: params.line, character: params.character },
					...(params.action === "references"
						? { context: { includeDeclaration: true } }
						: {}),
				};
			} else if (params.action === "document_symbols") {
				method = "textDocument/documentSymbol";
				request = { textDocument };
			} else {
				if (!params.query?.trim()) {
					throw new Error("workspace_symbols requires a non-empty query");
				}
				method = "workspace/symbol";
				request = { query: params.query };
			}

			const result = await current.request(filePath, method, request, TIMEOUT_MS);
			const compact = formatLocations(result, params.action, ctx.cwd, filePath);
			const output = compact ?? (
				result == null || (Array.isArray(result) && result.length === 0)
					? "No results"
					: JSON.stringify(result, null, 2) ?? "No results"
			);
			const broadResult =
				params.action === "completion" ||
				params.action === "document_symbols" ||
				params.action === "workspace_symbols";
			const truncated = truncateHead(output, {
				maxBytes: broadResult ? 8_000 : Math.min(DEFAULT_MAX_BYTES, 16_000),
				maxLines: broadResult ? 300 : Math.min(DEFAULT_MAX_LINES, 500),
			});
			const text = truncated.truncated
				? `${truncated.content}\n\n[Output truncated; narrow the query or position]`
				: truncated.content;
			return { content: [{ type: "text", text }], details: { file: filePath, action: params.action } };
		},
	});

	pi.on("session_start", async () => {
		await service?.shutdown();
		service = new LSPService();
	});

	pi.on("session_shutdown", async () => {
		const current = service;
		service = undefined;
		await current?.shutdown();
	});

	pi.on("tool_result", async (event, ctx) => {
		const current = service;
		if (!current) return;
		if (event.toolName !== "write" && event.toolName !== "edit") return;

		const input = event.input as { path?: string };
		if (!input?.path) return;

		const filePath = path.resolve(ctx.cwd, input.path.replace(/^@/, ""));

		if (getServersForFile(filePath).length === 0) return;

		const text = formatDiagnostics(await current.getDiagnostics(filePath, 3000));
		if (!text) return;
		return { content: [...event.content, { type: "text", text }] };
	});
}
