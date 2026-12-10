import http from "node:http";
import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { roomService } from "./rooms.mjs";

const dist = fileURLToPath(new URL("../dist/", import.meta.url));
const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript",
  ".wasm": "application/wasm",
  ".json": "application/json",
  ".webp": "image/webp",
  ".png": "image/png",
  ".ttf": "font/ttf",
  ".wav": "audio/wav",
  ".otf": "font/otf",
  ".css": "text/css",
  ".map": "application/json",
};
function json(res, status, value) {
  res.writeHead(status, {
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
  });
  res.end(JSON.stringify(value));
}
async function body(req) {
  let size = 0;
  const chunks = [];
  for await (const data of req) {
    size += data.length;
    if (size > 4096)
      throw Object.assign(Error("Request too large."), { status: 413 });
    chunks.push(data);
  }
  try {
    const x = JSON.parse(Buffer.concat(chunks).toString() || "{}");
    if (!x || typeof x !== "object" || Array.isArray(x)) throw Error();
    return x;
  } catch {
    throw Object.assign(Error("Invalid request."), { status: 400 });
  }
}
export function createServer(config = {}) {
  const rooms = roomService(config);
  const server = http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, "http://localhost");
      if (url.pathname.startsWith("/api/")) {
        const p = url.pathname.split("/"),
          method = req.method,
          id = p[3],
          cmd = p[4];
        if (p[2] !== "rooms" || p.length > 5)
          return json(res, 404, { error: "Unknown endpoint." });
        if (
          method === "POST" &&
          !req.headers["content-type"]?.startsWith("application/json")
        )
          return json(res, 415, { error: "Send JSON." });
        const data = method === "POST" ? await body(req) : {};
        const token = (req.headers.authorization || "").replace(/^Bearer /, "");
        if (method === "POST" && !id)
          return json(res, 201, rooms.create(data.game, data.solo === true));
        if (method === "POST" && cmd === "join")
          return json(res, 200, rooms.join(id));
        if (method === "GET" && id && !cmd) {
          if (!url.searchParams.has("after")) return json(res, 200, rooms.read(id, token));
          const abort = new AbortController();
          res.once("close", () => abort.abort());
          const snapshot = await rooms.watch(id, token, Number(url.searchParams.get("after")), abort.signal);
          if (!res.destroyed) json(res, 200, snapshot);
          return;
        }
        if (method === "POST" && id && cmd)
          return json(res, 200, rooms.update(id, token, cmd, data));
        return json(res, 405, { error: "Unsupported method." });
      }
      if (req.method !== "GET" && req.method !== "HEAD")
        return json(res, 405, { error: "Unsupported method." });
      const pathname = decodeURIComponent(url.pathname);
      const file = path.resolve(
        dist,
        "." + (pathname === "/" ? "/index.html" : pathname),
      );
      if (!file.startsWith(path.resolve(dist) + path.sep))
        return json(res, 404, { error: "File not found." });
      const st = await stat(file).catch(() => null);
      if (!st?.isFile()) return json(res, 404, { error: "File not found." });
      res.writeHead(200, {
        "Content-Type": types[path.extname(file)] || "application/octet-stream",
        "Content-Length": st.size,
        "Cache-Control": "no-cache",
        "X-Content-Type-Options": "nosniff",
      });
      if (req.method === "HEAD") res.end();
      else
        createReadStream(file)
          .on("error", () => res.destroy())
          .pipe(res);
    } catch (e) {
      if (!res.headersSent)
        json(res, e.status || 500, {
          error: e.status
            ? e.message
            : "The table could not complete that request.",
        });
      else res.end();
    }
  });
  server.on("close", rooms.close);
  return server;
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href
) {
  const port = Number(process.env.PORT || 9317),
    host = process.env.HOST || "127.0.0.1";
  createServer().listen(port, host, () =>
    console.log("Taash Toli is listening at http://" + host + ":" + port),
  );
}
