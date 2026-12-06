// Run a real Codex against a loopback Responses server. Exit 42 only after a
// complete, valid family sent the wrong cache identity. Other errors stop the update.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdir, mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { createInterface } from "node:readline";

const binary = resolve(process.argv[2]);
const model = "gpt-6-luna";
const mismatches = [];

async function check(transport, format) {
	const home = await mkdtemp(
		join(tmpdir(), `ama-test-${process.pid}-${format === "legacy" ? 1 : 2}-`),
	);
	const cwd = join(home, "work");
	const scratch = join(home, "tmp");
	const calls = [];
	let spawnFrom;
	function events(headers, body, protocol) {
		const thread = headers.get("thread-id");
		const id = crypto.randomUUID();
		let item = {
			type: "message",
			id: `msg_${id}`,
			role: "assistant",
			status: "completed",
			content: [{ type: "output_text", text: "OK", annotations: [] }],
		};
		if (body.generate !== false) {
			calls.push({
				thread,
				protocol,
				header: headers.get("session-id"),
				key: body.prompt_cache_key,
				metadata: JSON.parse(
					body.client_metadata?.["x-codex-turn-metadata"] ??
						headers.get("x-codex-turn-metadata") ??
						"{}",
				),
			});
			if (spawnFrom && thread === spawnFrom) {
				spawnFrom = undefined;
				item = {
					type: "function_call",
					id: `fc_${id}`,
					namespace: "collaboration",
					name: "spawn_agent",
					call_id: id,
					arguments: JSON.stringify({
						message: "Reply OK.",
						task_name: "worker",
					}),
				};
			}
		}
		const response = {
			id: `resp_${id}`,
			model,
			object: "response",
			output: [item],
			status: "completed",
			usage: { input_tokens: 10, output_tokens: 1, total_tokens: 11 },
		};
		return [
			{
				type: "response.created",
				response: { ...response, output: [], status: "in_progress" },
			},
			{ type: "response.output_item.done", output_index: 0, item },
			{ type: "response.completed", response },
		];
	}
	const server = Bun.serve({
		hostname: "127.0.0.1",
		port: 0,
		async fetch(request, server) {
			if (!request.url.endsWith("/responses"))
				return new Response(null, { status: 404 });
			if (server.upgrade(request, { data: request.headers })) return;
			const result = events(request.headers, await request.json(), "HTTP");
			return new Response(
				result
					.map((e) => `event: ${e.type}\ndata: ${JSON.stringify(e)}\n\n`)
					.join(""),
				{ headers: { "content-type": "text/event-stream" } },
			);
		},
		websocket: {
			message(ws, message) {
				for (const e of events(
					ws.data,
					JSON.parse(message.toString()),
					"WebSocket",
				))
					ws.send(JSON.stringify(e));
			},
		},
	});

	// One app-server per operation so resume and nested fork must read the rollout.
	async function session(action) {
		const child = spawn(binary, ["app-server"], {
			cwd,
			stdio: ["pipe", "pipe", "inherit"],
			env: {
				HOME: home,
				CODEX_HOME: home,
				PATH: process.env.PATH,
				TMPDIR: scratch,
				LANG: "C",
				AMA_SESSION: `ama-test-${process.pid}-${format === "legacy" ? 1 : 2}`,
				AMA_STATE_DIR: join(home, "state"),
				AMA_RUNTIME_DIR: join(home, "runtime"),
				XDG_CONFIG_HOME: home,
				XDG_CACHE_HOME: home,
				DO_NOT_TRACK: "1",
			},
		});
		const lines = createInterface({ input: child.stdout })[
			Symbol.asyncIterator
		]();
		const closed = new Promise((ok, fail) => {
			child.once("close", ok);
			child.once("error", fail);
		});
		const timer = setTimeout(() => child.kill("SIGKILL"), 45000);
		let id = 0;
		async function until(match) {
			for (;;) {
				const { value, done } = await lines.next();
				if (done) throw Error("app-server exited before replying");
				const event = JSON.parse(value);
				if (match(event)) return event;
			}
		}
		async function request(method, params) {
			child.stdin.write(`${JSON.stringify({ id: ++id, method, params })}\n`);
			const reply = await until((e) => e.id === id);
			if (reply.error) throw Error(`${method}: ${reply.error.message}`);
			return reply.result;
		}
		try {
			await request("initialize", {
				clientInfo: { name: "fork-cache-test", version: "1" },
				capabilities: { experimentalApi: true },
			});
			child.stdin.write('{"method":"initialized"}\n');
			return await action(request, async (threadId) => {
				await request("turn/start", {
					threadId,
					input: [{ type: "text", text: "Reply OK." }],
				});
				const event = await until(
					(e) =>
						e.method === "turn/completed" && e.params.threadId === threadId,
				);
				assert.equal(
					event.params.turn.status,
					"completed",
					JSON.stringify(event.params.turn.error),
				);
			});
		} finally {
			child.stdin.end();
			await closed;
			clearTimeout(timer);
		}
	}

	try {
		await mkdir(cwd);
		await mkdir(scratch);
		await writeFile(
			join(home, "config.toml"),
			`model="${model}"
model_provider="fixture"
model_reasoning_effort="low"
[features]
multi_agent_v2=true
[analytics]
enabled=false
[model_providers.fixture]
name="fixture"
base_url="http://127.0.0.1:${server.port}/v1"
wire_api="responses"
supports_websockets=${transport === "WebSocket"}
`,
		);
		async function run(method, params, delegate = false) {
			const start = calls.length;
			const thread = await session(async (request, turn) => {
				const { thread } = await request(method, { cwd, ...params });
				assert.equal(thread.historyMode, format, "unexpected history format");
				if (delegate) spawnFrom = thread.id;
				await turn(thread.id);
				if (delegate) {
					const limit = Date.now() + 10000;
					while (
						!calls.slice(start).some((c) => c.thread !== thread.id) &&
						Date.now() < limit
					)
						await Bun.sleep(20);
				}
				return thread;
			});
			return { id: thread.id, seen: calls.slice(start) };
		}
		const root = await run("thread/start", { historyMode: format });
		const control = await run("thread/start", { historyMode: format });
		const first = root.seen.find((call) => call.thread === root.id);
		const other = control.seen.find((call) => call.thread === control.id);
		assert.ok(
			first?.header && first.key && other?.header && other.key,
			"missing root cache fields",
		);
		assert.notEqual(
			first.header,
			other.header,
			"independent roots share a Session-Id",
		);
		assert.notEqual(
			first.key,
			other.key,
			"independent roots share a prompt_cache_key",
		);
		const child = await run("thread/fork", { threadId: root.id }, true);
		const nested = await run("thread/fork", { threadId: child.id });
		const restarted = await run("thread/resume", { threadId: child.id });
		assert.equal(new Set([root.id, child.id, nested.id]).size, 3);
		assert.equal(restarted.id, child.id);
		const workers = new Set(
			child.seen.map((c) => c.thread).filter((id) => id !== child.id),
		);
		assert.equal(workers.size, 1, "fixture must observe the spawned agent");
		const [worker] = workers;
		assert.ok(worker && ![root.id, child.id, nested.id].includes(worker));
		for (const [label, stage] of Object.entries({
			root,
			child,
			nested,
			restarted,
		})) {
			assert.ok(
				stage.seen.some((c) => c.thread === stage.id),
				`missing ${label} request`,
			);
			for (const call of stage.seen) {
				assert.equal(call.protocol, transport, "unexpected transport fallback");
				assert.ok(
					call.thread === stage.id ||
						(label === "child" && call.thread === worker),
				);
				assert.equal(
					call.metadata.session_id,
					stage.id,
					"control session identity changed",
				);
				assert.ok(call.header && call.key, "missing upstream cache fields");
				if (label === "root") {
					assert.equal(call.header, first.header, "unstable root Session-Id");
					assert.equal(call.key, first.key, "unstable root cache key");
				} else if (call.header !== first.header || call.key !== first.key) {
					mismatches.push(
						`${format} ${transport} ${call.thread === worker ? "subagent" : label}`,
					);
				}
			}
		}
	} finally {
		server.stop(true);
		await rm(home, { recursive: true, force: true });
	}
}

await check("HTTP", "legacy");
await check("WebSocket", "paginated");
if (mismatches.length) {
	console.error("Family cache mismatch:", [...new Set(mismatches)].join(", "));
	process.exitCode = 42;
} else
	console.log(
		"Family cache passed for direct and nested forks, restart and spawned agent.",
	);
