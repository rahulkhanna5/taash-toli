import test from "node:test";
import assert from "node:assert/strict";
import { once } from "node:events";
import { WebSocket } from "ws";
import { createServer } from "../main.mjs";

test(
  "room voice relays only between opted-in seats and releases a departing seat",
  { timeout: 10000 },
  async (t) => {
    const server = createServer();
    server.listen(0, "127.0.0.1");
    await once(server, "listening");
    const origin = "http://127.0.0.1:" + server.address().port;
    const clients = [];
    t.after(async () => {
      for (const s of clients) s.terminate();
      server.closeAllConnections();
      await new Promise((resolve) => server.close(resolve));
    });
    async function post(path, body, token) {
      const r = await fetch(origin + "/api/rooms" + path, {
        method: "POST",
        headers: {
          "content-type": "application/json",
          ...(token ? { authorization: "Bearer " + token } : {}),
        },
        body: JSON.stringify(body),
      });
      assert.ok(r.ok);
      return r.json();
    }
    async function open(code) {
      const ws = new WebSocket(
        origin.replace("http:", "ws:") + "/api/rooms/" + code + "/voice",
        { origin },
      );
      clients.push(ws);
      await once(ws, "open");
      return ws;
    }
    async function join(player) {
      const ws = await open(player.room.code);
      const joined = once(ws, "message");
      ws.send(JSON.stringify({ type: "join", token: player.token }));
      await joined;
      return ws;
    }
    const a = await post("", { game: "court-piece" });
    const b = await post("/" + a.room.code + "/join", {});
    const other = await post("", { game: "court-piece" });
    const solo = await post("", { game: "poker", solo: true });
    for (const [code, token] of [
      [a.room.code, other.token],
      [solo.room.code, solo.token],
      [a.room.code, ""],
    ]) {
      const ws = await open(code);
      const closed = once(ws, "close");
      ws.send(JSON.stringify({ type: "join", token }));
      assert.equal((await closed)[0], 1008);
    }
    const sa = await join(a),
      sb = await join(b),
      outside = await join(other);
    const received = [];
    outside.on("message", (_, binary) => {
      if (binary) received.push("outside");
    });
    sa.on("message", (_, binary) => {
      if (binary) received.push("echo");
    });
    const frame = Buffer.alloc(640, 32);
    let delivered = once(sb, "message");
    sa.send(frame);
    const [audio, binary] = await delivered;
    assert.ok(binary);
    assert.deepEqual(audio.subarray(1), frame);
    assert.equal(audio.length, 641);
    let next = once(sb, "message");
    sa.send(JSON.stringify({ type: "mute", muted: true }));
    const roster = JSON.parse((await next)[0]);
    assert.ok(roster.people.find((p) => p.id === audio[0]).muted);
    next = once(sb, "message");
    sa.send(frame);
    sa.send(JSON.stringify({ type: "mute", muted: false }));
    assert.equal((await next)[1], false);
    assert.deepEqual(received, []);
    const closed = once(sa, "close");
    next = once(sb, "message");
    await post("/" + a.room.code + "/leave", {}, a.token);
    assert.equal(JSON.parse((await next)[0]).people.length, 1);
    await closed;
    const reconnect = once(sb, "close");
    sb.close();
    await reconnect;
    await join(b);
  },
);
