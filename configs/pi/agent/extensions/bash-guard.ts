/**
 * Normalises bash and caps context. rtk.ts is the primary rewriter (cat/grep/
 * find/ls/git -> rtk commands); this only strips `cd <cwd> &&` before rtk sees
 * it, truncates oversized results, and blocks whole-file cat when rtk is absent.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { existsSync, statSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { relative, resolve } from "node:path";

const READ_BINS = new Set(["cat", "nl", "strings", "head", "tail", "sed"]);
const UNBOUNDED_BINS = new Set(["cat", "nl", "strings"]);
const NOISE_BINS = new Set(["echo", "printf", "true", ":"]);
const READ_TOTAL_BYTES = 12_000;
const TRUNCATE_AT = 14_000;

interface FileSize {
	path: string;
	size: number;
}

function expand(token: string): string | undefined {
	const value = token.replace(/^['"]|['"]$/g, "");
	if (value === "~") return homedir();
	if (value.startsWith("~/")) return `${homedir()}/${value.slice(2)}`;
	if (value === "$HOME") return homedir();
	if (value.startsWith("$HOME/")) return `${homedir()}/${value.slice(6)}`;
	if (value.includes("$")) return undefined;
	return value;
}

function stripCwdPrefix(command: string, cwd: string): string {
	let result = command;
	for (;;) {
		const match = result.match(/^\s*cd\s+(?:'([^']+)'|"([^"]+)"|(\S+))\s*(?:&&|;)\s*/);
		if (!match) return result;
		const target = match[1] ?? match[2] ?? match[3] ?? "";
		const expanded = expand(target);
		if (!expanded) return result;
		try {
			if (resolve(cwd, expanded) !== resolve(cwd)) return result;
		} catch {
			return result;
		}
		result = result.slice(match[0].length);
	}
}

function readCheck(command: string, cwd: string): { files: FileSize[]; unbounded: boolean } | undefined {
	const segments = command
		.split(/&&|;/)
		.map((segment) => segment.trim())
		.filter(Boolean);
	if (segments.length === 0) return undefined;

	const files: FileSize[] = [];
	let unbounded = false;

	for (const segment of segments) {
		if (/[|<>]/.test(segment)) return undefined;
		const tokens = segment.split(/\s+/);
		const bin = tokens[0];
		if (!bin) return undefined;
		if (NOISE_BINS.has(bin)) continue;
		if (!READ_BINS.has(bin)) return undefined;
		if (bin === "sed" && !tokens.includes("-n")) return undefined;

		for (const raw of tokens.slice(1)) {
			if (raw.startsWith("-")) continue;
			if (/^\d+$/.test(raw)) continue;
			if (/^['"]?\d+(,\d+)?p['"]?$/.test(raw)) continue;
			const expanded = expand(raw);
			if (!expanded) continue;
			const path = resolve(cwd, expanded);
			try {
				const stat = statSync(path);
				if (stat.isFile()) files.push({ path, size: stat.size });
			} catch {
				/* not a file */
			}
		}
		if (UNBOUNDED_BINS.has(bin)) unbounded = true;
	}

	return files.length > 0 ? { files, unbounded } : undefined;
}

export default async function (pi: ExtensionAPI) {
	let rtkAvailable = false;
	try {
		const version = await pi.exec("rtk", ["--version"], { timeout: 2_000 });
		rtkAvailable = version.code === 0 && process.env.RTK_DISABLED !== "1";
	} catch {
		/* rtk not in PATH */
	}

	pi.on("tool_call", async (event, ctx) => {
		if (event.toolName !== "bash") return undefined;

		const input = event.input as { command?: string };
		const command = input.command ?? "";
		const normalised = stripCwdPrefix(command, ctx.cwd);
		if (normalised !== command) input.command = normalised;

		// rtk rewrites `cat` to `rtk read` after this handler, so only guard
		// whole-file reads when rtk is not available to do it better.
		if (rtkAvailable) return undefined;

		const check = readCheck(normalised, ctx.cwd);
		if (!check) return undefined;

		const total = check.files.reduce((sum, file) => sum + file.size, 0);
		if (!check.unbounded || total <= READ_TOTAL_BYTES) return undefined;

		const list = check.files
			.slice(0, 4)
			.map((file) => `${relative(ctx.cwd, file.path)} (${Math.ceil(file.size / 1024)} KiB)`)
			.join(", ");
		return {
			block: true,
			reason: `Whole-file read costs context: ${list}. Use the read tool with offset/limit, or rg -n for a specific pattern.`,
		};
	});

	pi.on("tool_result", async (event) => {
		if (event.toolName !== "bash") return undefined;
		const blocks = (event.content ?? []) as Array<{ type?: string; text?: string }>;
		const text = blocks
			.filter((block) => block.type === "text")
			.map((block) => block.text ?? "")
			.join("\n");
		if (text.length <= TRUNCATE_AT) return undefined;

		const head = text.slice(0, 10_000);
		const tail = text.slice(-3_000);
		const omitted = text.length - head.length - tail.length;
		const log = `/tmp/pi-bash-${event.toolCallId}.log`;
		let saved = "";
		try {
			writeFileSync(log, text);
			saved = `; full output: ${log}`;
		} catch {
			/* best effort */
		}
		return {
			content: [
				{
					type: "text",
					text: `${head}\n\n… [${omitted} bytes omitted${saved}] …\n\n${tail}`,
				},
			],
		};
	});
}
