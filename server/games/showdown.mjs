import {
  action,
  bySeat,
  deal,
  deck,
  finish,
  next,
  note,
  rank,
  shuffle,
  suit,
} from "./cards.mjs";

export function compare(a, b) {
  for (let i = 0; i < Math.max(a.length, b.length); i++) {
    const d = (a[i] || 0) - (b[i] || 0);
    if (d) return d;
  }
  return 0;
}
function groups(cards) {
  const counts = new Map();
  for (const card of cards) {
    const r = rank(card);
    counts.set(r, (counts.get(r) || 0) + 1);
  }
  return [...counts].sort((a, b) => b[1] - a[1] || b[0] - a[0]);
}
function straight(ranks, size) {
  if (ranks.length !== size) return 0;
  if (ranks[0] - ranks.at(-1) === size - 1) return ranks[0];
  if (ranks[0] === 14 && ranks[1] === size && ranks.at(-1) === 2)
    return size === 3 ? 15 : size;
  return 0;
}
export function teenValue(cards) {
  const g = groups(cards),
    r = g.map(([a]) => a),
    run = straight(r, 3),
    flush = cards.every((c) => suit(c) === suit(cards[0]));
  if (g[0][1] === 3) return [5, r[0]];
  if (run) return [flush ? 4 : 3, run];
  if (flush) return [2, ...r];
  return [g[0][1] === 2 ? 1 : 0, ...r];
}
function five(cards) {
  const g = groups(cards),
    r = g.map(([a]) => a),
    run = straight(r, 5),
    flush = cards.every((c) => suit(c) === suit(cards[0]));
  if (run && flush) return [8, run];
  if (g[0][1] === 4) return [7, ...r];
  if (g[0][1] === 3 && g[1][1] === 2) return [6, ...r];
  if (flush) return [5, ...r];
  if (run) return [4, run];
  if (g[0][1] === 3) return [3, ...r];
  if (g[0][1] === 2) return [g[1][1] === 2 ? 2 : 1, ...r];
  return [0, ...r];
}
export function pokerValue(cards) {
  let best = [];
  for (let a = 0; a < cards.length - 4; a++)
    for (let b = a + 1; b < cards.length - 3; b++)
      for (let c = b + 1; c < cards.length - 2; c++)
        for (let d = c + 1; d < cards.length - 1; d++)
          for (let e = d + 1; e < cards.length; e++) {
            const val = five([
              cards[a],
              cards[b],
              cards[c],
              cards[d],
              cards[e],
            ]);
            if (compare(val, best) > 0) best = val;
          }
  return best;
}
const live = (s) => bySeat(s, (i) => i).filter((i) => !s.folded.includes(i));
function pay(s, i, n) {
  s.pot += n;
  s.paid[i] += n;
  s.roundPaid[i] += n;
}
function nextIn(s, i, allowed) {
  do {
    i = next(s, i);
  } while (!allowed.includes(i));
  return i;
}
function done(s, show) {
  const left = live(s);
  let winners = left,
    category = "Everyone else folded.";
  if (show) {
    const teen = s.slug === "teen-patti";
    const values = left.map((i) =>
      teen
        ? teenValue(s.hands[i])
        : pokerValue([...s.hands[i], ...s.community]),
    );
    const best = values.reduce((a, b) => (compare(a, b) > 0 ? a : b));
    winners = left.filter((_, i) => compare(values[i], best) === 0);
    const names = teen
      ? ["High card", "Pair", "Colour", "Run", "Pure run", "Trio"]
      : [
          "High card",
          "Pair",
          "Two pair",
          "Three of a kind",
          "Straight",
          "Flush",
          "Full house",
          "Four of a kind",
          "Straight flush",
        ];
    category = names[best[0]] + ".";
  }
  s.revealed = s.hands.flatMap((hand, seat) =>
    hand.map((card) => ({ card, label: s.names[seat], seat })),
  );
  const net = s.paid.map((n) => -n);
  winners.forEach(
    (i, index) =>
      (net[i] +=
        Math.floor(s.pot / winners.length) +
        (index < s.pot % winners.length ? 1 : 0)),
  );
  s.net = net;
  finish(
    s,
    winners.map((i) => s.names[i]).join(" & ") +
      (winners.length === 1 ? " wins" : " split the pot"),
    category + " " + s.pot + " points in the pot.",
    winners,
  );
}
export function startShowdown(s) {
  s.stock = shuffle(deck());
  s.folded = [];
  s.paid = bySeat(s, () => 0);
  s.roundPaid = bySeat(s, () => 0);
  s.pot = 0;
  s.community = [];
  if (s.slug === "teen-patti") {
    deal(s, 3);
    s.seen = bySeat(s, () => false);
    s.stake = 1;
    s.wagers = 0;
    s.turn = next(s, s.dealer);
    s.phase = "Teen Patti";
    for (let i = 0; i < s.n; i++) pay(s, i, 1);
    s.prompt =
      "Look at your cards or play blind. The table shows after four circuits of stakes.";
    return;
  }
  deal(s, 2);
  s.phase = "Pre-flop";
  s.target = 2;
  s.raises = 0;
  s.pending = live(s);
  const small = s.n === 2 ? s.dealer : next(s, s.dealer),
    big = next(s, small);
  pay(s, small, 1);
  pay(s, big, 2);
  s.turn = next(s, big);
  s.prompt = "The blinds are 1 and 2 points. Choose your move.";
}
export function showdownOptions(s) {
  if (s.slug === "teen-patti") {
    const cost = s.stake * (s.seen[s.turn] ? 2 : 1),
      opts = [];
    if (!s.seen[s.turn]) opts.push(action("look", "Look at cards"));
    opts.push(action("stake", "Play " + cost + " points"));
    if (s.stake < 4) opts.push(action("double", "Double to " + cost * 2));
    if (live(s).length === 2) opts.push(action("show", "Show for " + cost));
    return [...opts, action("fold", "Fold")];
  }
  const owed = s.target - s.roundPaid[s.turn],
    unit = s.community.length >= 4 ? 4 : 2;
  const opts = [
    owed ? action("call", "Call " + owed) : action("check", "Check"),
  ];
  if (s.raises < 1)
    opts.push(
      action("raise", (s.target ? "Raise to " : "Bet ") + (s.target + unit)),
    );
  if (owed) opts.push(action("fold", "Fold"));
  return opts;
}
export function showdownMove(s, id) {
  const seat = s.turn;
  if (s.slug === "teen-patti") {
    if (id === "look") {
      s.seen[seat] = true;
      note(s, s.names[seat] + " looked.");
      return;
    }
    if (id === "fold") s.folded.push(seat);
    else {
      if (id === "double") s.stake *= 2;
      pay(s, seat, s.stake * (s.seen[seat] ? 2 : 1));
      s.wagers++;
    }
    note(
      s,
      s.names[seat] +
        (id === "fold"
          ? " folded."
          : id === "show"
            ? " asks for a show."
            : " played a stake."),
    );
    if (live(s).length === 1 || id === "show" || s.wagers >= 4 * s.n) {
      done(s, live(s).length > 1);
      return;
    }
    s.turn = nextIn(s, seat, live(s));
    return;
  }
  if (id === "fold") {
    s.folded.push(seat);
  }
  if (id === "raise") {
    s.raises += s.target > 0 ? 1 : 0;
    s.target += s.community.length >= 4 ? 4 : 2;
    s.pending = live(s).filter((i) => i !== seat);
  } else s.pending = s.pending.filter((i) => i !== seat);
  if (id === "raise" || id === "call")
    pay(s, seat, s.target - s.roundPaid[seat]);
  note(
    s,
    s.names[seat] +
      " " +
      { fold: "folded", raise: "raised", check: "checked", call: "called" }[
        id
      ] +
      ".",
  );
  if (live(s).length === 1) {
    done(s, false);
    return;
  }
  if (s.pending.length) {
    s.turn = nextIn(s, seat, s.pending);
    return;
  }
  if (s.community.length === 5) {
    done(s, true);
    return;
  }
  const count = s.community.length === 0 ? 3 : 1;
  s.stock.pop();
  for (let n = 0; n < count; n++) s.community.push(s.stock.pop());
  s.phase = { 3: "Flop", 4: "Turn", 5: "River" }[s.community.length];
  s.table = s.community.map((card) => ({ card, label: "Community" }));
  s.roundPaid.fill(0);
  s.target = 0;
  s.raises = 0;
  s.pending = live(s);
  s.turn = nextIn(s, s.dealer, s.pending);
  s.prompt = s.phase + " · choose your move.";
}
export function showdownBot(s, opts) {
  const has = (id) => opts.find((o) => o.id === id);
  if (s.slug === "teen-patti") {
    if (has("look")) return has("look");
    const strong = teenValue(s.hands[s.turn])[0] > 0;
    if (has("show")) return has("show");
    if (strong && has("double")) return has("double");
    if (!strong && s.wagers >= s.n * 2 && Math.random() < 0.45)
      return has("fold");
    return has("stake");
  }
  const cards = s.hands[s.turn],
    strong = s.community.length
      ? pokerValue([...cards, ...s.community])[0] >= 2
      : cards[0][0] === cards[1][0];
  if (strong && has("raise")) return has("raise");
  return has("check") || has("call") || opts[0];
}
