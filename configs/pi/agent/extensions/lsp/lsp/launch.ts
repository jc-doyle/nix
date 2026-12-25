import { type ChildProcess, spawn } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";

export interface LSPProcess {
	process: ChildProcess;
	stdin: NodeJS.WritableStream;
	stdout: NodeJS.ReadableStream;
	stderr: NodeJS.ReadableStream;
}

/** Spawn a server over stdio, preferring the project's node_modules/.bin copy. */
export async function launchLSP(cmd: string[], cwd: string): Promise<LSPProcess> {
	const [command, ...args] = cmd;
	if (!command) throw new Error("LSP server has an empty cmd");
	const localBin = path.join(cwd, "node_modules", ".bin", command);
	const proc = spawn(fs.existsSync(localBin) ? localBin : command, args, {
		cwd,
		stdio: ["pipe", "pipe", "pipe"],
	});

	if (!proc.stdin || !proc.stdout || !proc.stderr) {
		proc.kill();
		throw new Error(`Failed to spawn LSP: ${command}`);
	}
	proc.stderr.resume();

	await new Promise<void>((resolve, reject) => {
		proc.once("error", (err) => reject(new Error(`LSP spawn error: ${err.message}`)));
		proc.once("exit", (code) => reject(new Error(`LSP exited immediately with code ${code}`)));
		setTimeout(resolve, 50);
	});

	return { process: proc, stdin: proc.stdin, stdout: proc.stdout, stderr: proc.stderr };
}
