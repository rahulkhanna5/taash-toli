import test from "node:test";
import assert from "node:assert/strict";
import { once } from "node:events";
import { createServer } from "../main.mjs";
import { roomService } from "../rooms.mjs";

test("independent HTTP clients share a deal, keep private hands and resume a seat", async (t) => {
  const server = createServer({ botDelay: 1 });
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  t.after(() => new Promise((resolve) => server.close(resolve)));
  const origin = "http://127.0.0.1:" + server.address().port + "/api/rooms";
  async function request(path, data, token) {
    const res = await fetch(origin + path, {
      method: data ? "POST" : "GET",
      headers: {
        "Content-Type": "application/json",
        ...(token ? { Authorization: "Bearer " + token } : {}),
      },
      ...(data ? { body: JSON.stringify(data) } : {}),
    });
    return { status: res.status, data: await res.json() };
  }
  const host = (await request("", { game: "poker" })).data;
  const path = "/" + host.room.code;
  const guest = (await request(path + "/join", {})).data;
  assert.equal(guest.room.members.length, 2);
  const denied = await request(
    path + "/start",
    { revision: guest.room.revision },
    guest.token,
  );
  assert.equal(denied.status, 403);
  const initial = (
    await request(
      path + "/start",
      { revision: guest.room.revision },
      host.token,
    )
  ).data;
  const peer = (await request(path, undefined, guest.token)).data;
  assert.equal(peer.revision, initial.revision);
  assert.notDeepEqual(peer.match.hand, initial.match.hand);
  assert.equal((await request(path, undefined, "invalid")).status, 403);
  assert.equal((await request(path + "/join", {})).status, 409);
  let view = initial;
  while (!view.match.over) {
    const token = view.match.turn === 0 ? host.token : guest.token;
    view = (await request(path, undefined, token)).data;
    const action = view.match.actions.find((o) =>
      ["check", "call"].includes(o.id),
    );
    assert.ok(action);
    const rev = view.revision;
    view = (
      await request(path + "/move", { revision: rev, action: action.id }, token)
    ).data;
    assert.equal(
      (
        await request(
          path + "/move",
          { revision: rev, action: action.id },
          token,
        )
      ).status,
      409,
    );
  }
  assert.equal(view.match.table.length, 5);
  assert.ok(view.match.result.title);
  const resumed = (await request(path, undefined, guest.token)).data;
  assert.equal(resumed.match.over, true);
  assert.equal(resumed.seat, 1);
  const again = (
    await request(path + "/again", { revision: resumed.revision }, host.token)
  ).data;
  assert.equal(again.deal, 2);
  assert.equal(again.match.over, false);
  assert.equal((await request(path + "/leave", {}, host.token)).status, 200);
  assert.equal((await request(path, undefined, guest.token)).data.host, true);
});

test("partners may sit opposite, host starts with bots, and codes grant no access to active seats", (t) => {
  const r = roomService({ botDelay: 1 });
  t.after(r.close);
  const h = r.create("dehla-pakad"),
    c = h.room.code,
    g = r.join(c);
  const moved = r.update(c, g.token, "sit", {
    revision: g.room.revision,
    seat: 2,
  });
  assert.equal(moved.seat, 2);
  assert.throws(() =>
    r.update(c, h.token, "sit", { revision: moved.revision, seat: 2 }),
  );
  const started = r.update(c, h.token, "start", { revision: moved.revision });
  assert.equal(started.match.players[0].team, started.match.players[2].team);
  assert.match(started.match.players[1].name, /Bot/);
  const hostTurn = r.read(c, h.token);
  assert.throws(() =>
    r.update(c, h.token, "move", {
      revision: hostTurn.revision,
      action: "made-up",
    }),
  );
  assert.equal(r.read(c, h.token).revision, hostTurn.revision);
});

test("a waiting seat receives the next room change with its own private hand", async (t) => {
  const r = roomService();
  t.after(r.close);
  const host = r.create("poker"),
    code = host.room.code,
    signal = new AbortController().signal;
  const joined = r.watch(code, host.token, host.room.revision, signal);
  const guest = r.join(code);
  assert.equal((await joined).members.length, 2);
  const guestDeal = r.watch(code, guest.token, guest.room.revision, signal);
  const hostDeal = r.update(code, host.token, "start", {
    revision: guest.room.revision,
  });
  const peer = await guestDeal;
  assert.equal(peer.revision, hostDeal.revision);
  assert.equal(peer.seat, 1);
  assert.deepEqual(peer.match.hand, r.read(code, guest.token).match.hand);
  assert.ok(
    !peer.match.hand.some((card) => hostDeal.match.hand.includes(card)),
  );
  const departed = r.watch(code, host.token, peer.revision, signal);
  r.update(code, host.token, "leave", {});
  await assert.rejects(departed, { status: 403 });
  const cancelled = new AbortController();
  const request = r.watch(
    code,
    guest.token,
    r.read(code, guest.token).revision,
    cancelled.signal,
  );
  cancelled.abort();
  assert.equal(await request, undefined);
});

test("release assets negotiate compression and revalidate without a second body", async (t) => {
  const server = createServer();
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  t.after(() => new Promise((resolve) => server.close(resolve)));
  const url = "http://127.0.0.1:" + server.address().port + "/main.dart.js";
  const packed = await fetch(url, {
    method: "HEAD",
    headers: { "accept-encoding": "gzip" },
  });
  const plain = await fetch(url, {
    method: "HEAD",
    headers: { "accept-encoding": "gzip;q=0" },
  });
  assert.equal(packed.headers.get("content-encoding"), "gzip");
  assert.equal(plain.headers.get("content-encoding"), null);
  assert.ok(
    Number(packed.headers.get("content-length")) <
      Number(plain.headers.get("content-length")),
  );
  const cached = await fetch(url, {
    headers: { "if-none-match": packed.headers.get("etag") },
  });
  assert.equal(cached.status, 304);
});

test("a 20-second turn survives looking, refresh and another seat leaving", (t) => {
  let clock = 1000;
  const r = roomService({ now: () => clock });
  t.after(r.close);
  const a = r.create("teen-patti"),
    c = a.room.code,
    b = r.join(c),
    d = r.join(c);
  const e = r.join(c);
  const deal = r.update(c, a.token, "start", { revision: e.room.revision });
  assert.equal(deal.turnDeadline, 21000);
  clock += 7200;
  const looked = r.update(c, a.token, "move", {
    action: "look",
    revision: deal.revision,
  });
  assert.equal(looked.turnDeadline, deal.turnDeadline);
  r.update(c, e.token, "leave", {});
  const peer = r.read(c, b.token);
  assert.equal(peer.turnDeadline, deal.turnDeadline);
  assert.equal(r.read(c, a.token).serverNow, clock);
  clock = deal.turnDeadline;
  assert.throws(
    () =>
      r.update(c, a.token, "move", {
        action: "stake",
        revision: peer.revision,
      }),
    { status: 409 },
  );
  const expired = r.read(c, d.token);
  assert.equal(expired.match.players[0].playState, "Folded");
  assert.equal(expired.match.turn, 1);
  assert.equal(expired.turnDeadline, clock + 20000);
  assert.equal(expired.match.finalHands, undefined);
  assert.equal(expired.revision, peer.revision + 1);
});

test("time automatically folds a spectator's opponent and sends the final hands to waiting clients", async (t) => {
  const r = roomService({ turnMs: 40 });
  t.after(r.close);
  const a = r.create("teen-patti"),
    c = a.room.code,
    b = r.join(c),
    d = r.join(c);
  const deal = r.update(c, a.token, "start", { revision: d.room.revision });
  const folded = r.update(c, a.token, "move", {
    action: "fold",
    revision: deal.revision,
  });
  const signal = AbortSignal.timeout(3000);
  // Keep the test process alive while the room’s unreferenced timer runs.
  const guard = setTimeout(() => {}, 3000);
  t.after(() => clearTimeout(guard));
  const result = await r.watch(c, a.token, folded.revision, signal);
  assert.equal(result.match.over, true);
  assert.equal(result.turnDeadline, null);
  assert.deepEqual(result.match.result.winners, [2]);
  assert.equal(result.match.finalHands.flat().length, 9);
  assert.deepEqual(
    r.read(c, b.token).match.finalHands,
    result.match.finalHands,
  );
  const rematch = r.update(c, a.token, "again", { revision: result.revision });
  assert.ok(rematch.turnDeadline);
  assert.equal(rematch.match.finalHands, undefined);
});

test("a Rummy draw uses the rest of the same turn for the discard", (t) => {
  let clock = 500;
  const r = roomService({ now: () => clock });
  t.after(r.close);
  const h = r.create("indian-rummy", true);
  if (h.room.match.over) return; // A declaration can occur on the initial deal.
  clock += 3000;
  const draw = r.update(h.room.code, h.token, "move", {
    action: "stock",
    revision: h.room.revision,
  });
  assert.equal(draw.turnDeadline, h.room.turnDeadline);
  clock = draw.turnDeadline + 1;
  assert.throws(
    () =>
      r.update(h.room.code, h.token, "move", {
        action: draw.match.actions[0].id,
        revision: draw.revision,
      }),
    { status: 409 },
  );
  const state = r.read(h.room.code, h.token);
  assert.equal(state.match.hand.length, 13);
  assert.ok(state.match.over || state.match.turn !== h.room.seat);
});

test("a bot receives three seconds per decision and plays once at its deadline", (t) => {
  let clock = 1000;
  const service = roomService({ now: () => clock });
  t.after(service.close);
  const { room, token } = service.create("court-piece", true);
  const move = (view, action) => service.update(room.code, token, "move", {
    revision: view.revision, action,
  });
  assert.equal(room.turnDurationMs, 20000);
  const trump = move(room, room.match.actions[0].id);
  const bot = move(trump, trump.match.actions[0].id);
  assert.equal(bot.turnDurationMs, 3000);
  assert.equal(bot.turnDeadline, clock + 3000);
  clock += 2999;
  const before = service.read(room.code, token);
  assert.equal(before.revision, bot.revision);
  assert.equal(before.match.table.length, 1);
  clock += 1;
  assert.throws(() => move(bot, "out-of-turn"), { status: 409 });
  const after = service.read(room.code, token);
  assert.equal(after.revision, bot.revision + 1);
  assert.equal(after.match.table.length, 2);
  assert.equal(after.turnDeadline, clock + 3000);
});

test("four public Thulla seats auto-deal, reconnect and stay separate from private rooms", (t) => {
  const rooms = roomService();
  t.after(rooms.close);
  const quick = () => rooms.create("pabi", false, true);
  const h = quick(), code = h.room.code;
  assert.equal(rooms.create("pabi", true).room.match.players.length, 4);
  const privateTable = rooms.create("pabi");
  assert.notEqual(privateTable.room.code, code);
  assert.ok(privateTable.room.voiceAvailable);
  assert.throws(() => rooms.join(code));
  assert.throws(() => rooms.update(code, h.token, "start", {revision: h.room.revision}));
  assert.throws(() => rooms.openVoice(code, h.token, () => {}));
  const a = quick(), b = quick();
  assert.equal(b.room.match, null);
  rooms.update(code, a.token, "leave", {});
  const c = quick(), d = quick();
  const seats = [h, b, c, d].map((member) => rooms.read(code, member.token));
  assert.deepEqual(new Set(seats.map((s) => s.seat)), new Set([0, 1, 2, 3]));
  assert.equal(new Set(seats.flatMap((s) => s.match.hand)).size, 52);
  assert.ok(seats.every((s) => s.members.length === 4 && s.match.hand.length === 13 && !s.voiceAvailable));
  assert.notEqual(quick().room.code, code);
});

test("an abandoned quick-match seat expires before another player is paired", (t) => {
  let clock = 1000;
  const rooms = roomService({now: () => clock});
  t.after(rooms.close);
  const first = rooms.create("pabi", false, true);
  clock += 31_000;
  const next = rooms.create("pabi", false, true);
  assert.notEqual(first.room.code, next.room.code);
  assert.equal(next.room.members.length, 1);
});
