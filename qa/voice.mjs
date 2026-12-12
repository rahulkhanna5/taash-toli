import assert from "node:assert/strict";
import { once } from "node:events";
import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { chromium } from "playwright";
import { createServer } from "../server/main.mjs";

// Feed Chrome a repeatable signal through its microphone permission and capture path.
const temp = await mkdtemp(path.join(tmpdir(), "taash-voice-"));
const wavPath = path.join(temp, "mic.wav");
const rate = 48000,
  wav = Buffer.alloc(44 + 2 * rate);
wav.write("RIFF");
wav.writeUInt32LE(wav.length - 8, 4);
wav.write("WAVEfmt ", 8);
wav.writeUInt32LE(16, 16);
wav.writeUInt16LE(1, 20);
wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(rate, 24);
wav.writeUInt32LE(rate * 2, 28);
wav.writeUInt16LE(2, 32);
wav.writeUInt16LE(16, 34);
wav.write("data", 36);
wav.writeUInt32LE(2 * rate, 40);
for (let i = 0; i < rate; i++)
  wav.writeInt16LE(
    Math.round(8000 * Math.sin((2 * Math.PI * 350 * i) / rate)),
    44 + 2 * i,
  );
await writeFile(wavPath, wav);

const tls = process.env.TEST_TLS_CERT
  ? {
      cert: await readFile(process.env.TEST_TLS_CERT),
      key: await readFile(process.env.TEST_TLS_KEY),
    }
  : undefined;
const server = createServer({ tls });
server.listen(0, "127.0.0.1");
await once(server, "listening");
const origin =
  (tls ? "https://" : "http://") + "127.0.0.1:" + server.address().port;
const browser = await chromium.launch({
  channel: "chrome",
  args: [
    "--use-fake-device-for-media-stream",
    "--use-file-for-fake-audio-capture=" + wavPath,
    "--disable-renderer-backgrounding",
    "--disable-background-timer-throttling",
    "--disable-backgrounding-occluded-windows",
  ],
});
const api = await browser.newContext({ ignoreHTTPSErrors: true });
const errors = [],
  contexts = [];
async function post(route, data) {
  const r = await api.request.post(origin + "/api/rooms" + route, { data });
  assert.ok(r.ok(), await r.text());
  return r.json();
}
const button = (page, label) =>
  page.getByRole("button", { name: label, exact: true });
async function player(seat, fullTable = true) {
  const context = await browser.newContext({
    viewport: { width: 844, height: 390 },
    ignoreHTTPSErrors: true,
  });
  contexts.push(context);
  await context.grantPermissions(["microphone"], { origin });
  const page = await context.newPage();
  page.setDefaultTimeout(20000);
  page.on("pageerror", (e) => errors.push(e.message));
  await page.addInitScript(
    ({ code, token }) => {
      sessionStorage.setItem(
        "taashtoli.seat.v1",
        JSON.stringify({ code, token }),
      );
      window.micTracks = [];
      const get = navigator.mediaDevices.getUserMedia.bind(
        navigator.mediaDevices,
      );
      navigator.mediaDevices.getUserMedia = async (constraints) => {
        const stream = await get(constraints);
        window.micTracks.push(...stream.getAudioTracks());
        return stream;
      };
      const Worklet = window.AudioWorkletNode;
      window.AudioWorkletNode = class extends Worklet {
        constructor(ctx, name, opts) {
          super(ctx, name, opts);
          if (name === "table-speech") {
            const meter = ctx.createAnalyser();
            this.connect(meter);
            window.level = () => {
              const samples = new Float32Array(meter.fftSize);
              meter.getFloatTimeDomainData(samples);
              return Math.max(...samples.map(Math.abs));
            };
          }
        }
      };
    },
    { code: seat.room.code, token: seat.token },
  );
  if (fullTable) {
    await page.goto(origin);
    await button(page, "Table voice")
      .click()
      .catch(async (e) => {
        console.error(
          "Opening table voice:",
          (await page.locator("body").ariaSnapshot()).slice(-1200),
          errors,
        );
        throw e;
      });
  } else {
    // Use the shipped voice client in lightweight browser peers to keep five
    // simultaneous microphone sessions runnable on a developer laptop.
    await page.goto(origin + "/version.json");
    await page.evaluate(() => {
      document.body.innerHTML =
        '<button id="join">Join voice</button><button id="mute" hidden>Mute mic</button><span id="roster"></span>';
    });
    await page.addScriptTag({ url: origin + "/table-voice.js" });
    await page.evaluate(
      ({ code, token }) => {
        const join = document.querySelector("#join"),
          mute = document.querySelector("#mute");
        const client = createTableVoice(
          location.origin + "/api/rooms/" + code + "/voice",
          token,
          (json) => {
            const state = JSON.parse(json);
            mute.hidden = state.phase !== "joined";
            join.hidden = !mute.hidden;
            mute.textContent = state.muted ? "Unmute mic" : "Mute mic";
            document.querySelector("#roster").textContent = state.people
              ? state.people.length + " in voice"
              : state.error || "";
          },
        );
        join.onclick = client.join;
        mute.onclick = client.mute;
      },
      { code: seat.room.code, token: seat.token },
    );
  }
  await button(page, "Join voice").waitFor();
  assert.equal(await page.evaluate(() => micTracks.length), 0);
  return page;
}
async function join(page) {
  await button(page, "Join voice").click();
  try {
    await button(page, "Mute mic").waitFor();
  } catch (e) {
    console.error(
      "Join voice:",
      (await page.locator("body").ariaSnapshot()).slice(-2100),
      errors,
    );
    throw e;
  }
}
async function sound(page, audible) {
  await page.waitForFunction(
    (expected) => window.level && window.level() > 0.005 === expected,
    audible,
    { timeout: 8000 },
  );
}
async function count(page, n) {
  await page.getByText(n + " in voice", { exact: true }).waitFor();
}
try {
  const host = await post("", { game: "court-piece" });
  const seats = [host];
  for (let i = 1; i < 4; i++)
    seats.push(await post("/" + host.room.code + "/join", {}));
  const other = await post("", { game: "court-piece" });
  const players = [];
  for (const [i, seat] of seats.entries())
    players.push(await player(seat, i < 2));
  const outside = await player(other, false);
  await players[0].evaluate(() => {
    const original = navigator.mediaDevices.getUserMedia.bind(
      navigator.mediaDevices,
    );
    navigator.mediaDevices.getUserMedia = () => {
      navigator.mediaDevices.getUserMedia = original;
      return Promise.reject(
        new DOMException("Test permission denial", "NotAllowedError"),
      );
    };
  });
  await button(players[0], "Join voice").click();
  await players[0].getByText(/Microphone access was denied/).first().waitFor();
  for (const [i, page] of [...players, outside].entries()) {
    await join(page);
    console.log("Joined audio seat", i + 1);
  }
  await Promise.all(players.map((p) => count(p, 4)));
  await count(outside, 1);
  for (const p of players.slice(1)) await button(p, "Mute mic").click();
  await Promise.all(players.slice(1).map((p) => sound(p, true)));
  await sound(players[0], false);
  await sound(outside, false);
  await button(players[1], "Silence Mango").click();
  await delay(250);
  await sound(players[1], false);
  await sound(players[2], true);
  await button(players[1], "Hear Mango").click();
  await sound(players[1], true);
  await button(players[0], "Mute mic").click();
  await delay(250);
  await Promise.all(players.map((p) => sound(p, false)));
  for (const speaker of players.slice(1)) {
    await button(speaker, "Unmute mic").click();
    await Promise.all(
      players.filter((p) => p !== speaker).map((p) => sound(p, true)),
    );
    await sound(speaker, false);
    await button(speaker, "Mute mic").click();
    await delay(250);
    await Promise.all(players.map((p) => sound(p, false)));
  }
  await button(players[0], "Unmute mic").click();
  await sound(players[3], true);
  await button(players[0], "Back to table").click();
  await button(players[0], "Deal cards").click();
  await button(players[0], "Spades").click();
  await sound(players[2], true);
  await button(players[0], "Mute microphone").click();
  await delay(250);
  await sound(players[2], false);
  await button(players[0], "Unmute microphone").click();
  await sound(players[2], true);
  await button(players[1], "Leave voice").click();
  await count(players[2], 3);
  assert.ok(
    await players[1].evaluate(() =>
      micTracks.every((t) => t.readyState === "ended"),
    ),
  );
  await join(players[1]);
  await count(players[2], 4);
  await players[1].reload();
  await count(players[2], 3);
  await button(players[1], "Table voice").click();
  await button(players[1], "Join voice").waitFor();
  assert.equal(await players[1].evaluate(() => micTracks.length), 0);
  await join(players[1]);
  await count(players[2], 4);
  await button(players[0], "Back to lobby").click();
  await button(players[0], "Leave table").click();
  await count(players[2], 3);
  assert.ok(
    await players[0].evaluate(() =>
      micTracks.every((t) => t.readyState === "ended"),
    ),
  );
  await count(outside, 1);
  await sound(outside, false);
  assert.deepEqual(errors, []);
  console.log(
    "PASS four opted-in seats, mixed remote audio, separate table, local and shared mic controls, play during call, leave, refresh, rejoin, microphone release",
  );
} finally {
  await browser.close();
  server.closeAllConnections();
  await new Promise((resolve) => server.close(resolve));
  await rm(temp, { recursive: true, force: true });
}
