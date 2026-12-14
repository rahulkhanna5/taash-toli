import http from "node:http";
import https from "node:https";
import { attachVoice } from "./voice.mjs";
import { createReadStream } from "node:fs";
import { stat, readFile } from "node:fs/promises";
import { gzip } from "node:zlib";
import { promisify } from "node:util";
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
  ".m4a": "audio/mp4",
  ".jpg": "image/jpeg",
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
  const zipped = new Map();
  const compress = promisify(gzip);
  const handle = async (req, res) => {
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
          return json(res, 201, rooms.create(data.game, data.solo === true, data.mode === "quick"));
        if (method === "POST" && cmd === "join")
          return json(res, 200, rooms.join(id));
        if (method === "GET" && id && !cmd) {
          if (!url.searchParams.has("after"))
            return json(res, 200, rooms.read(id, token));
          const abort = new AbortController();
          res.once("close", () => abort.abort());
          const snapshot = await rooms.watch(
            id,
            token,
            Number(url.searchParams.get("after")),
            abort.signal,
          );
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
      const ext = path.extname(file);
      const etag =
        'W/"' +
        st.size.toString(16) +
        "-" +
        Math.trunc(st.mtimeMs).toString(16) +
        '"';
      const headers = {
        "Content-Type": types[ext] || "application/octet-stream",
        "Cache-Control": "no-cache",
        ETag: etag,
        Vary: "Accept-Encoding",
        "X-Content-Type-Options": "nosniff",
      };
      if ((req.headers["if-none-match"] || "").split(/,\s*/).includes(etag)) {
        res.writeHead(304, headers);
        res.end();
        return;
      }
      const acceptsGzip = (req.headers["accept-encoding"] || "")
        .split(",")
        .some((item) => {
          const [coding, preference] = item.trim().toLowerCase().split(/;\s*/);
          return (
            coding === "gzip" &&
            (!preference || Number(preference.replace(/^q=/, "")) > 0)
          );
        });
      if (
        acceptsGzip &&
        st.size >= 2048 &&
        [".js", ".wasm", ".json", ".ttf", ".otf"].includes(ext)
      ) {
        let entry = zipped.get(file);
        if (entry?.etag !== etag) {
          entry = {
            etag,
            content: readFile(file).then((bytes) =>
              compress(bytes, { level: 4 }),
            ),
          };
          zipped.set(file, entry);
        }
        let bytes;
        try {
          bytes = await entry.content;
        } catch (e) {
          if (zipped.get(file) === entry) zipped.delete(file);
          throw e;
        }
        res.writeHead(200, {
          ...headers,
          "Content-Encoding": "gzip",
          "Content-Length": bytes.length,
        });
        res.end(req.method === "HEAD" ? undefined : bytes);
        return;
      }
      res.writeHead(200, { ...headers, "Content-Length": st.size });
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
  };
  const server = config.tls ? https.createServer(config.tls, handle) : http.createServer(handle);
  attachVoice(server, rooms);
  server.on("close", rooms.close);
  return server;
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href
) {
  const port = Number(process.env.PORT || 9317),
    host = process.env.HOST || "127.0.0.1";
  const cert = process.env.TLS_CERT_FILE, key = process.env.TLS_KEY_FILE;
  if (Boolean(cert) !== Boolean(key)) throw Error("Set both TLS_CERT_FILE and TLS_KEY_FILE.");
  const tls = cert ? { cert: await readFile(cert), key: await readFile(key) } : undefined;
  createServer({ tls }).listen(port, host, () =>
    console.log("Taash Toli is listening at " + (tls ? "https://" : "http://") + host + ":" + port),
  );
}
