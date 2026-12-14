import assert from "node:assert/strict";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { chromium } from "playwright";
import { createServer } from "../server/main.mjs";
import { games } from "../server/games/index.mjs";

const server = createServer({ botDelay: 16 });
server.listen(0, "127.0.0.1");
await once(server, "listening");
const origin = `http://127.0.0.1:${server.address().port}`;
const browser = await chromium.launch({
  channel: process.env.CHROME_CHANNEL || "chrome",
});
const button = (page, name) => page.getByRole("button", { name, exact: true });

function cardName(card) {
  if (card[0] === "X") return "Joker";
  const suits = { H: "hearts", D: "diamonds", C: "clubs", S: "spades" };
  return `${card[0] === "T" ? "10" : card[0]} of ${suits[card[1]]}`;
}

async function pageBoundsMatch(page, control, viewport) {
  const element = await control.elementHandle();
  await page.waitForFunction(
    ({ element, viewport }) => {
      const rect = element.getBoundingClientRect();
      return (
        rect.width > 0 &&
        rect.height > 0 &&
        rect.x >= 0 &&
        rect.y >= 0 &&
        rect.right <= viewport.width + 1 &&
        rect.bottom <= viewport.height + 1
      );
    },
    { element, viewport },
    { timeout: 4000 },
  );
}

async function dragCard(page, control) {
  await control.scrollIntoViewIfNeeded();
  const card = await control.boundingBox();
  assert.ok(card);
  const { width, height } = page.viewportSize();
  const x = card.x + card.width / 2;
  const y = card.y + card.height / 2;
  await page.mouse.move(x, y);
  await page.mouse.down();
  try {
    await page.mouse.move(x, y - 36, { steps: 4 });
    await page.getByText("Drag onto the felt", { exact: true }).waitFor();
    await page.mouse.move(width / 2, height * 0.42, { steps: 10 });
    await page.getByText("Release card", { exact: true }).waitFor();
  } finally {
    await page.mouse.up();
  }
}
async function submit(page, path, control, dragToFelt = false) {
  const [response] = await Promise.all([
    page.waitForResponse(
      (r) => r.url() === origin + path && r.request().method() === "POST",
    ),
    dragToFelt ? dragCard(page, control) : control.click(),
  ]);
  const payload = await response.json();
  if (response.status() === 409) return null;
  assert.ok(response.ok(), `${path}: ${payload.error}`);
  return payload;
}
async function read(player) {
  const response = await fetch(`${origin}/api/rooms/${player.code}`, {
    headers: { Authorization: `Bearer ${player.token}` },
  });
  assert.ok(response.ok);
  return await response.json();
}
function choose(actions) {
  const priority = [
    "look",
    "show",
    "stake",
    "check",
    "call",
    "capture",
    "stock",
    "pass",
  ];
  for (const id of priority) {
    const found = actions.find((a) => a.id === id);
    if (found) return found;
  }
  return actions.find((a) => a.id !== "back");
}
async function checkDeal(slug, live = false) {
  const title = games[slug].name;
  const contexts = [],
    errors = [];
  let stage = "open lobby",
    moves = 0;
  async function newPage(mobile) {
    const viewport = mobile
      ? { width: 844, height: 390 }
      : { width: 1360, height: 960 };
    const ctx = await browser.newContext({ viewport });
    contexts.push(ctx);
    const page = await ctx.newPage();
    page.setDefaultTimeout(12_000);
    page.on("pageerror", (err) => errors.push(err.message));
    page.on("console", (msg) => {
      if (/RenderFlex overflowed/.test(msg.text())) errors.push(msg.text());
    });
    return page;
  }
  try {
    const page = await newPage(false);
    await page.goto(origin);
    await page
      .getByRole("button", { name: new RegExp(`^View ${title},`) })
      .click();
    stage = "take host seat";
    const host = await submit(
      page,
      "/api/rooms",
      button(page.getByRole("dialog"), live ? "Create a room" : "Play solo"),
    );
    const roomPath = `/api/rooms/${host.room.code}`;
    const players = [{ page, code: host.room.code, token: host.token }];
    if (live) {
      stage = "join on mobile";
      const guest = await newPage(true);
      await guest.goto(`${origin}/?room=${host.room.code}`);
      const second = await submit(
        guest,
        roomPath + "/join",
        button(guest, "Join room"),
      );
      assert.equal(second.room.members.length, 2);
      assert.notEqual(host.token, second.token);
      players.push({ page: guest, token: second.token, code: host.room.code });
      stage = "deal and reconnect";
      let launched;
      for (let i = 0; i < 5 && !launched; i++) {
        await delay(350);
        launched = await submit(
          page,
          roomPath + "/start",
          button(page, "Deal cards"),
        );
      }
      assert.ok(launched?.match);
      await guest
        .getByText("Your hand", { exact: false })
        .first()
        .waitFor({ state: "attached" });
      if (slug === "poker") {
        const mute = button(guest, "Mute table music");
        if (!(await mute.count()))
          await button(guest, "Play table music").click();
        await mute.click();
        await button(guest, "Play table music").waitFor();
      }
      const before = await read(players[1]);
      const resumed = guest.waitForResponse(
        (r) => r.url() === origin + roomPath && r.request().method() === "GET",
      );
      await guest.reload();
      const restored = await (await resumed).json();
      assert.equal(restored.seat, before.seat);
      if (slug === "poker") {
        await button(guest, "Play table music").waitFor();
        await button(guest, "Play table music").click();
        await button(guest, "Mute table music").waitFor();
      }
      assert.deepEqual(restored.match.hand, before.match.hand);
      if (slug === "court-piece") {
        for (const viewport of [
          { width: 390, height: 844 },
          { width: 667, height: 320 },
          { width: 844, height: 390 },
        ]) {
          await guest.setViewportSize(viewport);
          const sort = button(guest, "Sort by rank");
          await sort.waitFor();
          // Flutter updates semantics coordinates on the next layout frame.
          await pageBoundsMatch(guest, sort, viewport);
          await sort.click();
          await button(guest, "Sort by suit").click();
        }
        const rotated = await read(players[1]);
        assert.equal(rotated.seat, before.seat);
        assert.deepEqual(rotated.match.hand, before.match.hand);
      }
      await guest
        .getByText("Your hand", { exact: false })
        .first()
        .waitFor({ state: "attached" });
    }
    const deadline = Date.now() + 420_000;
    let final;
    const played = new Set();
    const dragged = new Set();
    while (Date.now() < deadline) {
      const state = await read(players[0]);
      if (state.match.over) {
        final = state;
        break;
      }
      const who = state.match.turn;
      const current = players[who];
      if (!current) {
        await delay(40);
        continue;
      }
      const turn = who === 0 ? state : await read(current);
      if (!turn.match.actions.length) {
        await delay(50);
        continue;
      }
      const action = choose(turn.match.actions);
      const label = action.card ? cardName(action.card) : action.label;
      stage = `seat ${who + 1} plays ${label} on move ${moves + 1}`;
      const drag = ["court-piece", "pabi"].includes(slug) && action.card && !dragged.has(who);
      const result = await submit(
        current.page,
        roomPath + "/move",
        button(current.page, label).first(),
        drag,
      );
      if (result) {
        if (drag) dragged.add(who);
        played.add(who);
        moves++;
      } else await delay(450);
    }
    assert.ok(final?.match.result?.title, "Deal did not finish");
    assert.notEqual(final.match.result.title, "Deal interrupted");
    assert.ok(moves > 0);
    if (["court-piece", "pabi"].includes(slug)) assert.equal(dragged.size, players.length);
    stage = "confirm displayed result";
    await page
      .getByText(final.match.handCaption, { exact: true })
      .first()
      .waitFor();
    assert.equal(final.match.finalHands.length, final.match.players.length);
    for (const hand of final.match.finalHands)
      for (const card of hand)
        await page
          .getByRole("img", { name: cardName(card), exact: true })
          .first()
          .waitFor({ state: "attached" });
    await button(page, "Deal again").waitFor();
    await page
      .getByText(final.match.result.title, { exact: false })
      .first()
      .waitFor({ state: "attached" });
    if (live) {
      assert.equal(played.size, 2);
      await players[1].page
        .getByText("The host can deal another round.", { exact: false })
        .first()
        .waitFor({ state: "attached" });
      const next = await submit(
        page,
        roomPath + "/again",
        button(page, "Deal again"),
      );
      assert.equal(next.deal, 2);
    }
    assert.deepEqual(errors, []);
    console.log(
      `PASS ${title} (${live ? "live desktop + mobile; refresh and rematch" : "solo"}, ${moves} UI moves)`,
    );
  } catch (e) {
    console.error(`FAIL ${title}, ${stage}: ${e.message}`);
    for (const ctx of contexts) {
      const p = ctx.pages()[0];
      if (p)
        console.error(
          (
            await p
              .locator("body")
              .ariaSnapshot()
              .catch(() => "")
          ).slice(-2300),
        );
    }
    throw e;
  } finally {
    await Promise.all(contexts.map((ctx) => ctx.close()));
  }
}
async function checkQuickMatch() {
  const contexts = [];
  const players = [];
  try {
    for (let i = 0; i < 4; i++) {
      const context = await browser.newContext({ viewport: {width: 844, height: 390} });
      contexts.push(context);
      const page = await context.newPage();
      await page.goto(origin + "/?game=thulla");
      const joined = await submit(page, "/api/rooms", button(page, "Quick match"));
      players.push({page, code: joined.room.code, token: joined.token});
      if (i < 3) await page.getByText(`Finding players · ${i + 1} of 4 seated`).waitFor();
    }
    assert.equal(new Set(players.map((p) => p.code)).size, 1);
    const views = await Promise.all(players.map(read));
    const who = views[0].match.turn;
    assert.ok(views.every((v) => v.match.players.length === 4 && !v.voiceAvailable));
    for (const p of players) await button(p.page, "Sort by rank").waitFor();
    const opener = players[who];
    await submit(opener.page, "/api/rooms/" + opener.code + "/move",
      button(opener.page, "A of spades").first(), true);
    const updated = await Promise.all(players.map(read));
    assert.ok(updated.every((r) => r.match.thulla.led === "S" && r.match.thulla.highSeat === who));
    const peer = players[(who + 1) % 4];
    await peer.page.reload();
    await peer.page.getByText(/SPADES.*High:/).first().waitFor();
    console.log("PASS Thulla quick match (four mobile browsers, live deal, drag and reconnect)");
  } finally {
    await Promise.all(contexts.map((c) => c.close()));
  }
}
try {
  const args = process.argv.slice(2);
  const live = args.includes("--live");
  const quick = args.includes("--quick");
  if (quick) await checkQuickMatch();
  const selected = args.filter((item) => !item.startsWith("--"));
  const pending = selected.length
    ? [...selected]
    : quick ? [] : ["poker", ...Object.keys(games).filter((k) => k !== "poker")];
  const failures = [];
  async function worker() {
    while (pending.length) {
      const slug = pending.shift();
      try {
        await checkDeal(slug, live);
      } catch (e) {
        failures.push(slug);
      }
    }
  }
  await Promise.all([worker(), worker()]);
  assert.deepEqual(failures, [], "Browser checks failed");
} finally {
  await browser.close();
  server.closeAllConnections();
  await new Promise((resolve) => server.close(resolve));
}
