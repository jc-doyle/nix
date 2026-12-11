/**
 * JSON-RPC 2.0 over LSP's Content-Length framing; replaces vscode-jsonrpc so the
 * extension has no npm dependencies.
 */

type Message = {
	id?: number | string | null;
	method?: string;
	params?: unknown;
	result?: unknown;
	error?: { code: number; message: string; data?: unknown };
};

export class RpcError extends Error {
	constructor(
		readonly code: number,
		message: string,
		readonly data?: unknown,
	) {
		super(message);
	}
}

export class Connection {
	private nextId = 1;
	private pending = new Map<number | string, { resolve: (v: unknown) => void; reject: (e: unknown) => void }>();
	private notificationHandlers = new Map<string, (params: any) => void>();
	private requestHandlers = new Map<string, (params: any) => unknown>();
	private buffer = Buffer.alloc(0);
	private closed = false;
	private errorHandler?: (err: unknown) => void;
	private closeHandler?: () => void;

	constructor(
		private readonly input: NodeJS.ReadableStream,
		private readonly output: NodeJS.WritableStream,
	) {}

	listen(): void {
		this.input.on("data", (chunk: Buffer) => {
			this.buffer = Buffer.concat([this.buffer, chunk]);
			this.drain();
		});
		this.input.on("close", () => this.close());
		this.input.on("end", () => this.close());
		this.input.on("error", (err) => this.errorHandler?.(err));
		this.output.on("error", (err) => this.errorHandler?.(err));
	}

	sendRequest(method: string, params?: unknown): Promise<unknown> {
		const id = this.nextId++;
		return new Promise((resolve, reject) => {
			this.pending.set(id, { resolve, reject });
			try {
				this.write({ id, method, params });
			} catch (err) {
				this.pending.delete(id);
				reject(err);
			}
		});
	}

	sendNotification(method: string, params?: unknown): void {
		this.write({ method, params });
	}

	onNotification(method: string, handler: (params: any) => void): void {
		this.notificationHandlers.set(method, handler);
	}

	onRequest(method: string, handler: (params: any) => unknown): void {
		this.requestHandlers.set(method, handler);
	}

	onError(handler: (err: unknown) => void): void {
		this.errorHandler = handler;
	}

	onClose(handler: () => void): void {
		this.closeHandler = handler;
	}

	dispose(): void {
		this.close();
	}

	private close(): void {
		if (this.closed) return;
		this.closed = true;
		for (const { reject } of this.pending.values()) reject(new Error("LSP connection closed"));
		this.pending.clear();
		this.closeHandler?.();
	}

	private write(message: Message): void {
		if (this.closed) throw new Error("LSP connection closed");
		const body = Buffer.from(JSON.stringify({ jsonrpc: "2.0", ...message }), "utf8");
		this.output.write(`Content-Length: ${body.length}\r\n\r\n`);
		this.output.write(body);
	}

	private drain(): void {
		for (;;) {
			const headerEnd = this.buffer.indexOf("\r\n\r\n");
			if (headerEnd < 0) return;
			const length = /content-length:\s*(\d+)/i.exec(this.buffer.subarray(0, headerEnd).toString("ascii"));
			const bodyStart = headerEnd + 4;
			if (!length) {
				this.buffer = this.buffer.subarray(bodyStart);
				continue;
			}
			const bodyEnd = bodyStart + Number(length[1]);
			if (this.buffer.length < bodyEnd) return;
			const body = this.buffer.subarray(bodyStart, bodyEnd).toString("utf8");
			this.buffer = this.buffer.subarray(bodyEnd);
			try {
				this.dispatch(JSON.parse(body) as Message);
			} catch (err) {
				this.errorHandler?.(err);
			}
		}
	}

	private dispatch(message: Message): void {
		if (message.method === undefined) {
			if (message.id == null) return;
			const waiter = this.pending.get(message.id);
			if (!waiter) return;
			this.pending.delete(message.id);
			if (message.error) waiter.reject(new RpcError(message.error.code, message.error.message, message.error.data));
			else waiter.resolve(message.result ?? null);
			return;
		}

		if (message.id == null) {
			this.notificationHandlers.get(message.method)?.(message.params);
			return;
		}

		const id = message.id;
		const handler = this.requestHandlers.get(message.method);
		if (!handler) {
			this.reply({ id, error: { code: -32601, message: `Unhandled method ${message.method}` } });
			return;
		}
		Promise.resolve()
			.then(() => handler(message.params))
			.then(
				(result) => this.reply({ id, result: result ?? null }),
				(err) => this.reply({ id, error: { code: -32603, message: String(err) } }),
			);
	}

	private reply(message: Message): void {
		try {
			this.write(message);
		} catch {
			/* closed */
		}
	}
}
