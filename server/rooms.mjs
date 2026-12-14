import { note } from "./games/cards.mjs";
import { randomBytes, randomInt } from "node:crypto";
import {
  botMove,
  createMatch,
  games,
  move,
  publicMatch,
  options,
} from "./games/index.mjs";

const names = [
  "Mango",
  "Peacock",
  "Tiger",
  "Lotus",
  "Parrot",
  "Coconut",
  "Deer",
  "Jasmine",
  "Elephant",
];
const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ";
const fail = (status, message) => {
  const err = new Error(message);
  err.status = status;
  throw err;
};

export function roomService({
  botDelay = 3_000,
  turnMs = 20_000,
  now = Date.now,
} = {}) {
  const rooms = new Map();
  function newMember(seat) {
    return {
      token: randomBytes(24).toString("base64url"),
      name: names[seat],
      seat,
      lastSeen: now(),
    };
  }
  function code() {
    let id;
    do {
      id = Array.from(
        { length: 6 },
        () => alphabet[randomInt(alphabet.length)],
      ).join("");
    } while (rooms.has(id));
    return id;
  }
  function remove(r) {
    clearTimeout(r.timer);
    for (const member of members(r)) member.disconnectVoice?.();
    rooms.delete(r.code);
    changed(r);
  }
  function members(r) {
    return r.members.filter(Boolean);
  }
  function view(r, user) {
    const g = games[r.slug],
      seat = user.seat;
    return {
      code: r.code,
      game: r.slug,
      title: g.name,
      rules: g.rules,
      revision: r.revision,
      seat,
      host: r.host === user.token,
      solo: r.solo,
      quick: r.quick,
      voiceAvailable: !r.solo && !r.quick,
      capacity: r.quick ? 4 : g.max,
      team: !!g.team,
      deal: r.deal,
      members: members(r).map((m) => ({
        seat: m.seat,
        name: m.name,
        host: m.token === r.host,
      })),
      match: r.match ? publicMatch(r.match, seat) : null,
      turnDeadline: r.deadline ?? null,
      turnDurationMs: r.durationMs ?? turnMs,
      serverNow: now(),
    };
  }
  function launch(r) {
    const g = games[r.slug],
      taken = members(r),
      count = Math.max(r.quick || (r.solo && r.slug === "pabi") ? 4 : g.min, ...taken.map((m) => m.seat + 1));
    const labels = Array.from(
      { length: count },
      (_, i) => r.members[i]?.name || names[i] + " Bot",
    );
    r.deal++;
    r.match = createMatch(r.slug, labels, (count + r.deal - 2) % count);
  }
  // Looking, selecting a Seep card and drawing in Rummy are steps within a turn.
  function continuesTurn(s, action) {
    return (
      !s.over &&
      (action === "look" ||
        action === "back" ||
        (s.slug === "seep" &&
          s.phase === "Choose move" &&
          action.startsWith("card:")) ||
        (s.slug === "indian-rummy" &&
          (action === "stock" || action === "open")))
    );
  }
  function automaticMove(r, timedOut) {
    const s = r.match,
      seat = s.turn;
    let id;
    try {
      do {
        if (timedOut && s.folded) {
          id = options(s).some((a) => a.id === "check") ? "check" : "fold";
          move(s, id);
        } else id = botMove(s);
      } while (timedOut && s.turn === seat && continuesTurn(s, id));
      if (timedOut) note(s, "Time expired for " + s.names[seat] + ".");
    } catch (err) {
      console.error("Deal error", r.slug, err.message);
      s.over = true;
      s.result = {
        title: "Deal interrupted",
        details: "The host can deal again.",
        winners: [],
      };
    }
    schedule(r, !continuesTurn(s, id || ""));
    changed(r);
  }
  function schedule(r, newTurn = true) {
    clearTimeout(r.timer);
    if (!r.match || r.match.over) {
      r.deadline = null;
      return;
    }
    const human = Boolean(r.members[r.match.turn]);
    r.durationMs = human ? turnMs : botDelay;
    // A bot visibly considers each decision, including its move after drawing.
    // Human multi-step actions keep their original turn deadline.
    if (!human || newTurn || r.deadline == null) r.deadline = now() + r.durationMs;
    const remaining = Math.max(0, r.deadline - now());
    r.timer = setTimeout(() => automaticMove(r, human), remaining);
    r.timer.unref?.();
  }
  function changed(r) {
    r.revision++;
    for (const notify of r.watchers) notify();
  }
  // Each waiting request belongs to an authenticated seat. Only that seat's
  // filtered snapshot is returned, even when several players wake together.
  async function watch(id, token, after, signal) {
    const r = getRoom(id);
    auth(r, token);
    if (r.revision === after && !signal.aborted) {
      if (r.watchers.size >= 32) fail(429, "Too many open table views.");
      await new Promise((resolve) => {
        const done = () => {
          clearTimeout(timer);
          signal.removeEventListener("abort", done);
          r.watchers.delete(done);
          resolve();
        };
        const timer = setTimeout(done, 5000);
        r.watchers.add(done);
        signal.addEventListener("abort", done, { once: true });
      });
    }
    if (!signal.aborted) return read(id, token);
  }
  function credentials(r, m) {
    return { token: m.token, room: view(r, m) };
  }
  function getRoom(id) {
    return (
      rooms.get(id) ||
      fail(404, "This room has closed or the code is incorrect.")
    );
  }
  function create(slug, solo = false, quick = false) {
    if (quick) {
      if (solo || slug !== "pabi") fail(400, "Quick match is a four-player Thulla table.");
      for (const r of rooms.values()) {
        if (!r.quick || r.match) continue;
        pruneQueue(r);
        if (rooms.has(r.code)) return addSeat(r);
      }
    }
    if (!Object.hasOwn(games, slug))
      fail(400, "Choose a game from the library.");
    if (rooms.size >= 1000)
      fail(503, "All tables are busy. Please try again soon.");
    const m = newMember(0),
      r = {
        slug,
        code: code(),
        members: [m],
        host: m.token,
        solo,
        quick,
        deal: 0,
        match: null,
        revision: 1,
        watchers: new Set(),
        active: now(),
      };
    if (solo) launch(r);
    rooms.set(r.code, r);
    schedule(r);
    return credentials(r, m);
  }
  function join(id) {
    const r = getRoom(id);
    if (r.quick) fail(409, "Use Quick match to join a public table.");
    if (r.solo || r.match)
      fail(409, "This deal has started. Join a new room to play together.");
    return addSeat(r);
  }
  function addSeat(r) {
    const capacity = r.quick ? 4 : games[r.slug].max;
    const seat = Array.from({ length: capacity }, (_, i) => i).find(
      (i) => !r.members[i],
    );
    if (seat === undefined) fail(409, "This table is full.");
    const m = newMember(seat);
    if (members(r).some((u) => u.name === m.name))
      m.name = names.find((name) => !members(r).some((u) => u.name === name));
    r.members[seat] = m;
    if (r.quick && members(r).length === capacity) {
      launch(r);
      schedule(r);
    }
    changed(r);
    r.active = now();
    return credentials(r, m);
  }
  function auth(r, token) {
    const m = members(r).find((m) => m.token === token);
    if (!m) fail(403, "This seat is no longer available.");
    r.active = m.lastSeen = now();
    return m;
  }
  function read(id, token) {
    const r = getRoom(id);
    return view(r, auth(r, token));
  }
  function update(id, token, command, body) {
    const r = getRoom(id),
      m = auth(r, token);
    if (command === "leave") {
      m.disconnectVoice?.();
      r.members[m.seat] = null;
      if (!members(r).length) remove(r);
      else {
        if (r.host === token) r.host = members(r)[0].token;
        if (r.match) r.match.names[m.seat] = m.name + " Bot";
        if (r.match && r.match.turn === m.seat) schedule(r, false);
        changed(r);
      }
      return { left: true };
    }
    if (r.deadline != null && now() >= r.deadline)
      automaticMove(r, Boolean(r.members[r.match.turn]));
    if (body.revision !== r.revision)
      fail(409, "The table has changed. Check the current turn.");
    if (command === "start" || command === "again") {
      if (r.quick && command === "start")
        fail(409, "Quick match starts when four players join.");
      if (r.host !== token) fail(403, "Only the host can deal.");
      if (
        (command === "start" && r.match) ||
        (command === "again" && !r.match?.over)
      )
        fail(409, "A deal is already in progress.");
      launch(r);
    } else if (command === "sit") {
      const seat = body.seat;
      if (
        r.match ||
        !games[r.slug].team ||
        !Number.isInteger(seat) ||
        seat < 0 ||
        seat >= games[r.slug].max ||
        r.members[seat]
      )
        fail(400, "Choose an open seat before the deal.");
      r.members[m.seat] = null;
      r.members[seat] = m;
      m.seat = seat;
    } else if (command === "move") {
      if (!r.match || r.match.over || r.match.turn !== m.seat)
        fail(409, "Wait for your turn.");
      try {
        move(r.match, body.action);
      } catch {
        fail(400, "Choose one of the available moves.");
      }
    } else fail(404, "Unknown table action.");
    schedule(r, command !== "move" || !continuesTurn(r.match, body.action));
    changed(r);
    return view(r, m);
  }
  function pruneQueue(r) {
    const stale = members(r).filter((m) => now() - m.lastSeen > 30_000);
    if (!stale.length) return;
    for (const member of stale) r.members[member.seat] = null;
    const remaining = members(r);
    if (!remaining.length) remove(r);
    else {
      if (!remaining.some((m) => m.token === r.host)) r.host = remaining[0].token;
      changed(r);
    }
  }
  const sweep = setInterval(() => {
    for (const r of rooms.values()) {
      if (r.quick && !r.match) pruneQueue(r);
      else if (now() - r.active > 2 * 60 * 60 * 1000) remove(r);
    }
  }, 60_000);
  sweep.unref();
  return {
    openVoice(id, token, disconnect) {
      const room = getRoom(id);
      const member = auth(room, token);
      if (room.solo || room.quick || member.disconnectVoice)
        fail(409, "Voice needs an available seat in a private room.");
      member.disconnectVoice = disconnect;
      return {
        member,
        release() {
          if (member.disconnectVoice === disconnect) delete member.disconnectVoice;
        },
      };
    },
    create,
    join,
    read,
    watch,
    update,
    close() {
      clearInterval(sweep);
      for (const r of rooms.values()) remove(r);
    },
  };
}
