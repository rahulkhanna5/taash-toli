import { WebSocket, WebSocketServer } from "ws";

// Each binary message contains 20 ms of mono speech at 16 kHz, signed PCM16.
// Only the relay adds the speaker ID. Audio flows straight to connected seats.
const frameBytes = 640;
export function attachVoice(server, rooms) {
  const sockets = new WebSocketServer({
    noServer: true,
    maxPayload: 1024,
    perMessageDeflate: false,
  });
  const tables = new Map();
  server.on("upgrade", (req, socket, head) => {
    const path = /^\/api\/rooms\/([A-Z]{6})\/voice$/.exec(req.url);
    let sameOrigin = false;
    try {
      const origin = new URL(req.headers.origin);
      sameOrigin =
        ["https:", "http:"].includes(origin.protocol) &&
        origin.host === req.headers.host;
    } catch {}
    if (!path || !sameOrigin) return socket.destroy();
    sockets.handleUpgrade(req, socket, head, (ws) => connect(ws, path[1]));
  });

  function roster(group) {
    const people = Array.from(group, (p) => ({
      id: p.id,
      name: p.member.name,
      muted: p.muted,
    }));
    for (const p of group) {
      if (p.ws.readyState === WebSocket.OPEN)
        p.ws.send(JSON.stringify({ type: "roster", you: p.id, people }));
    }
  }

  function connect(ws, code) {
    const peer = { ws, id: 0, muted: false, member: null };
    let group, lease;
    const authTimeout = setTimeout(
      () => ws.close(1008, "Join with a table seat."),
      5000,
    );
    let budget = 90,
      last = Date.now();
    function detach() {
      clearTimeout(authTimeout);
      if (!lease) return;
      lease.release();
      lease = null;
      group.delete(peer);
      if (group.size) roster(group);
      else tables.delete(code);
    }
    function close() {
      detach();
      ws.close(1000, "Your seat left the table.");
    }
    ws.on("close", detach);
    ws.on("error", () => ws.terminate());
    ws.alive = true;
    ws.on("pong", () => {
      ws.alive = true;
    });
    ws.on("message", (bytes, binary) => {
      if (ws.readyState !== WebSocket.OPEN) return;
      const now = Date.now();
      budget = Math.min(90, budget + (now - last) * 0.065);
      last = now;
      if (--budget < 0) return ws.close(1008, "Too many voice messages.");
      if (binary) {
        if (!lease || bytes.length !== frameBytes)
          return ws.close(1008, "Invalid audio frame.");
        if (peer.muted || group.size < 2) return;
        const frame = Buffer.concat([Buffer.from([peer.id]), bytes]);
        for (const other of group) {
          if (
            other !== peer &&
            other.ws.readyState === WebSocket.OPEN &&
            other.ws.bufferedAmount < 8192
          )
            other.ws.send(frame, { binary: true });
        }
        return;
      }
      try {
        const msg = JSON.parse(bytes.toString());
        if (!lease) {
          if (msg.type !== "join" || typeof msg.token !== "string")
            throw Error();
          lease = rooms.openVoice(code, msg.token, close);
          clearTimeout(authTimeout);
          peer.member = lease.member;
          group = tables.get(code) ?? new Set();
          tables.set(code, group);
          const used = new Set(Array.from(group, (p) => p.id));
          peer.id = 1;
          while (used.has(peer.id)) peer.id++;
          group.add(peer);
        } else {
          if (msg.type !== "mute" || typeof msg.muted !== "boolean")
            throw Error();
          if (peer.muted === msg.muted) return;
          peer.muted = msg.muted;
        }
        roster(group);
      } catch {
        ws.close(1008, "Voice needs an available seat at this table.");
      }
    });
  }
  const heartbeat = setInterval(() => {
    for (const ws of sockets.clients) {
      if (!ws.alive) ws.terminate();
      else if (ws.readyState === WebSocket.OPEN) {
        ws.alive = false;
        ws.ping();
      }
    }
  }, 15000);
  heartbeat.unref();
  server.once("close", () => {
    clearInterval(heartbeat);
    for (const ws of sockets.clients) ws.terminate();
    sockets.close();
  });
}
