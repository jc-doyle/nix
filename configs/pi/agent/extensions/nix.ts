/**
 * Nix helpers for this repo. Everything runs through pi.exec, so it never
 * trips the bash safety gate and never needs `cat`/store-path spelunking.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";

const sourceCache = new Map<string, string>();

function findRepo(start: string): string | undefined {
	let dir = resolve(start);
	for (;;) {
		if (existsSync(join(dir, "flake.nix")) && existsSync(join(dir, "hosts"))) return dir;
		const parent = dirname(dir);
		if (parent === dir) return undefined;
		dir = parent;
	}
}

function readHost(repo: string): string | undefined {
	try {
		const match = readFileSync(join(repo, ".env"), "utf8").match(/^NIXOS_HOST=(.+)$/m);
		if (match) return match[1].trim();
	} catch {
		/* no .env */
	}
	try {
		const hosts = readdirSync(join(repo, "hosts"), { withFileTypes: true })
			.filter(
				(entry) =>
					entry.isDirectory() &&
					existsSync(join(repo, "hosts", entry.name, "default.nix")),
			)
			.map((entry) => entry.name);
		if (hosts.length === 1) return hosts[0];
	} catch {
		/* no hosts/ */
	}
	return undefined;
}

function tail(text: string, lines = 30): string {
	return text.trim().split("\n").slice(-lines).join("\n");
}

function repoOrThrow(repo: string | undefined, cwd: string): string {
	const found = repo ? resolve(cwd, repo) : findRepo(cwd);
	if (!found) throw new Error("No flake.nix + hosts/ found from the current directory; pass repo.");
	return found;
}

async function inputPath(
	pi: ExtensionAPI,
	repo: string,
	input: string,
	signal?: AbortSignal,
): Promise<string> {
	const key = `${repo}:${input}`;
	const cached = sourceCache.get(key);
	if (cached) return cached;
	const expr = `(builtins.getFlake ${JSON.stringify(repo)}).inputs.${JSON.stringify(input)}.outPath`;
	const result = await pi.exec("nix", ["eval", "--raw", "--impure", "--expr", expr], {
		cwd: repo,
		signal,
		timeout: 120_000,
	});
	if (result.code !== 0) throw new Error(result.stderr.trim() || `could not resolve input ${input}`);
	const path = result.stdout.trim();
	sourceCache.set(key, path);
	return path;
}

interface OptionDeclaration {
	path: string;
	line: number;
}

async function optionDeclarations(
	pi: ExtensionAPI,
	repo: string,
	host: string,
	query: string,
	signal?: AbortSignal,
): Promise<OptionDeclaration[]> {
	const attrs = query.split(".").filter(Boolean);
	if (attrs.length === 0) return [];
	const attrPath = `[ ${attrs.map((attr) => JSON.stringify(attr)).join(" ")} ]`;
	const expr = `let flake = builtins.getFlake ${JSON.stringify(repo)}; option = builtins.foldl' (set: name: builtins.getAttr name set) (builtins.getAttr ${JSON.stringify(host)} flake.nixosConfigurations).options ${attrPath}; in builtins.toJSON option.declarations`;
	const result = await pi.exec("nix", ["eval", "--raw", "--impure", "--expr", expr], {
		cwd: repo,
		signal,
		timeout: 120_000,
	});
	if (result.code !== 0) {
		throw new Error(result.stderr.trim() || `could not resolve option ${query}`);
	}

	const parsed: unknown = JSON.parse(result.stdout);
	if (!Array.isArray(parsed)) throw new Error(`Invalid declarations for option ${query}`);
	const leaf = attrs[attrs.length - 1]!.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
	const declaration = new RegExp(`^\\s*(?:"${leaf}"|${leaf})\\s*=\\s*(?:lib\\.)?mk(?:Option|EnableOption|PackageOption)\\b`);

	return parsed.flatMap((value) => {
		const file = typeof value === "string"
			? value
			: typeof value === "object" && value !== null && "_file" in value && typeof value._file === "string"
				? value._file
				: undefined;
		if (!file || !existsSync(file)) return [];
		let line = 1;
		try {
			const index = readFileSync(file, "utf8").split("\n").findIndex((text) => declaration.test(text));
			if (index >= 0) line = index + 1;
		} catch {
			/* Use line 1 when the source cannot be read. */
		}
		return [{ path: file, line }];
	});
}

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "nix_check",
		label: "Nix Check",
		description:
			"Format-check and dry-run evaluate this NixOS repo (nix fmt -- --check + nix build --dry-run of the host toplevel). " +
			"Use after every Nix module or config edit instead of running nix eval in bash.",
		promptSnippet: "Validate the NixOS repo (format + dry-run eval)",
		promptGuidelines: [
			"Use nix_check after every Nix module or config edit; it runs formatting and a dry-run evaluation in one call.",
			"Do not run `nix eval` through bash for this repo; nix_check runs it through pi.exec and is not gated.",
		],
		parameters: Type.Object({
			host: Type.Optional(
				Type.String({
					description: "Host to evaluate (defaults to NIXOS_HOST in .env)",
				}),
			),
			repo: Type.Optional(
				Type.String({ description: "Repository root (defaults to the nearest flake.nix)" }),
			),
			formatOnly: Type.Optional(
				Type.Boolean({ description: "Only run the formatting check" }),
			),
		}),

		async execute(_id, params, signal, _onUpdate, ctx) {
			const repo = repoOrThrow(params.repo, ctx.cwd);
			const lines: string[] = [];

			const fmt = await pi.exec("nix", ["fmt", "--", "--check"], {
				cwd: repo,
				signal,
				timeout: 120_000,
				maxBuffer: 4 * 1024 * 1024,
			});
			lines.push(
				fmt.code === 0 ? "format: ok" : `format: FAIL\n${tail(fmt.stderr || fmt.stdout, 20)}`,
			);

			let evaluated: boolean | undefined;
			if (!params.formatOnly) {
				const host = params.host ?? readHost(repo);
				if (!host) throw new Error("nix_check: no host set; pass host or add NIXOS_HOST to .env");
				const build = await pi.exec(
					"nix",
					[
						"build",
						"--dry-run",
						"--no-link",
						`.#nixosConfigurations.${host}.config.system.build.toplevel`,
					],
					{ cwd: repo, signal, timeout: 300_000, maxBuffer: 4 * 1024 * 1024 },
				);
				evaluated = build.code === 0;
				lines.push(
					evaluated
						? `eval: ok (${host})`
						: `eval: FAIL (${host})\n${tail(build.stderr, 40)}`,
				);
			}

			return {
				content: [{ type: "text", text: lines.join("\n") }],
				details: { repo, host: params.host ?? readHost(repo), format: fmt.code === 0, evaluated },
				isError: fmt.code !== 0 || evaluated === false,
			};
		},
	});

	pi.registerTool({
		name: "nix_option",
		label: "Nix Option",
		description:
			"Resolve NixOS option declarations through the host configuration, or search pinned nixpkgs/home-manager sources as a fallback. " +
			"Returns file:line matches instead of requiring /nix/store searches.",
		promptSnippet: "Find a NixOS or Home Manager option definition",
		promptGuidelines: [
			"Use nix_option to find NixOS or Home Manager option definitions instead of grepping /nix/store.",
		],
		parameters: Type.Object({
			query: Type.String({
				description: "Option name or text, e.g. services.displayManager.defaultSession",
			}),
			input: Type.Optional(
				Type.String({
					description: "nixpkgs (default) or home-manager",
				}),
			),
			limit: Type.Optional(Type.Number({ description: "Max matches (default 15)" })),
		}),

		async execute(_id, params, signal, _onUpdate, ctx) {
			const repo = repoOrThrow(undefined, ctx.cwd);
			const input = params.input === "home-manager" ? "home-manager" : "nixpkgs";
			const root = await inputPath(pi, repo, input, signal);
			const limit = Math.max(1, Math.min(params.limit ?? 15, 50));
			const host = readHost(repo);
			const isOptionName = /^[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+$/.test(params.query);
			if (input === "nixpkgs" && host && isOptionName) {
				const declarations = await optionDeclarations(pi, repo, host, params.query, signal);
				const lines = declarations.slice(0, limit).map(({ path, line }) => {
					const rel = relative(root, path);
					const display = rel.startsWith("..") ? path : `nixpkgs/${rel}`;
					return `${display}:${line}`;
				});
				if (lines.length > 0) {
					return {
						content: [{ type: "text", text: lines.join("\n") }],
						details: { query: params.query, input, root, matches: lines.length, declarations: true },
					};
				}
			}

			const roots =
				input === "nixpkgs"
					? [join(root, "nixos/modules"), join(root, "nixos/lib")]
					: [join(root, "modules")];
			const result = await pi.exec(
				"rg",
				[
					"-n",
					"--no-heading",
					"--color",
					"never",
					"--fixed-strings",
					"--glob",
					"*.nix",
					"--max-count",
					String(limit),
					"--",
					params.query,
					...roots.filter((p) => existsSync(p)),
				],
				{ signal, timeout: 30_000, maxBuffer: 2 * 1024 * 1024 },
			);

			if (result.truncated) {
				throw new Error("Source search output exceeded 2 MiB; use a more specific query.");
			}
			if (result.code !== 0 && result.code !== 1) {
				throw new Error(result.stderr.trim() || `ripgrep failed with exit code ${result.code}`);
			}
			const output = result.stdout.trim();
			if (!output) {
				return {
					content: [
						{
							type: "text",
							text: `No matches for "${params.query}" in ${input}. Try a shorter option suffix.`,
						},
					],
					details: { query: params.query, input, root, matches: 0 },
				};
			}

			const lines = output
				.split("\n")
				.slice(0, limit)
				.map((line) => line.replace(`${root}/`, `${input}/`));
			return {
				content: [{ type: "text", text: lines.join("\n") }],
				details: { query: params.query, input, root, matches: lines.length },
			};
		},
	});

	pi.registerTool({
		name: "nix_config_path",
		label: "Nix Config Path",
		description:
			"Resolve a path under configs/ through the host override (hosts/<host>/configs/<name>), " +
			"exactly like the link helper in modules/home/default.nix.",
		promptSnippet: "Resolve a configs/ path through the host override",
		promptGuidelines: [
			"Use nix_config_path before editing a configs/ file; the host override is the live file when it exists.",
		],
		parameters: Type.Object({
			name: Type.String({
				description: "Path under configs/, e.g. noctalia/config.toml",
			}),
		}),

		async execute(_id, params, _signal, _onUpdate, ctx) {
			const repo = repoOrThrow(undefined, ctx.cwd);
			const host = readHost(repo);
			if (!host) throw new Error("nix_config_path: no host set; add NIXOS_HOST to .env");
			const override = join(repo, "hosts", host, "configs", params.name);
			const base = join(repo, "configs", params.name);
			const path = existsSync(override) ? override : base;
			const note = path === override ? "host override (wins over configs/)" : "base config";
			return {
				content: [{ type: "text", text: `${path}\n${note}` }],
				details: { path, host, override: path === override },
			};
		},
	});
}
