import {
  action,
  cardAction,
  deal,
  deck,
  finish,
  label,
  next,
  note,
  rank,
  shuffle,
  suit,
  take,
} from "./cards.mjs";

const wild = (c, w) => c[0] === "X" || c[0] === w;
function consecutive(cards) {
  if (cards.some((c) => c[0] === "X" || suit(c) !== suit(cards[0])))
    return false;
  const nums = [...new Set(cards.map(rank))].sort((a, b) => a - b);
  if (nums.length !== cards.length) return false;
  return (
    nums.at(-1) - nums[0] === nums.length - 1 ||
    (nums.at(-1) === 14 && nums.at(-2) === nums.length && nums[0] === 2)
  );
}
function meldType(cards, w) {
  if (consecutive(cards)) return 3; // pure run
  const naturals = cards.filter((c) => !wild(c, w)),
    len = cards.length;
  if (!naturals.length || len > 13) return 0;
  if (
    len <= 4 &&
    naturals.every((c) => c[0] === naturals[0][0]) &&
    new Set(naturals.map(suit)).size === naturals.length
  )
    return 1;
  if (naturals.some((c) => suit(c) !== suit(naturals[0]))) return 0;
  const values = [...new Set(naturals.map(rank))];
  if (values.length !== naturals.length) return 0;
  if (Math.max(...values) - Math.min(...values) < len) return 2;
  const low = values.map((r) => (r === 14 ? 1 : r));
  return Math.max(...low) - Math.min(...low) < len ? 2 : 0;
}
// Search complete disjoint partitions. A pure run and a second run are mandatory.
export function rummyMelds(hand, w = "") {
  if (hand.length !== 13) return null;
  const all = (1 << hand.length) - 1,
    pool = new Map(),
    failed = new Set();
  function candidates(rem, first) {
    const key = rem + ":" + first;
    if (pool.has(key)) return pool.get(key);
    const others = rem ^ (1 << first),
      out = [];
    for (let part = others; part; part = (part - 1) & others) {
      if ((part & (part - 1)) === 0) continue;
      const mask = part | (1 << first),
        cards = [];
      for (let i = first; i < hand.length; i++)
        if (mask & (1 << i)) cards.push(hand[i]);
      const type = meldType(cards, w);
      if (type) out.push({ mask, type, cards });
    }
    pool.set(key, out);
    return out;
  }
  function search(rem, runs, pure) {
    if (rem === 0) return runs >= 2 && pure ? [] : null;
    const key = (rem << 3) + (Math.min(runs, 2) << 1) + Number(pure);
    if (failed.has(key)) return null;
    const first = 31 - Math.clz32(rem & -rem);
    for (const m of candidates(rem, first)) {
      const rest = search(
        rem ^ m.mask,
        runs + Number(m.type >= 2),
        pure || m.type === 3,
      );
      if (rest !== null) return [m.cards, ...rest];
    }
    failed.add(key);
    return null;
  }
  return search(all, 0, false);
}
export function startRummy(s) {
  const cards = [...deck(), "XJ"];
  s.stock = shuffle([0, 1].flatMap((i) => cards.map((c) => c + "." + i)));
  const indicator = s.stock.pop();
  s.wild = indicator[0] === "X" ? "" : indicator[0];
  deal(s, 13);
  s.discards = [s.stock.pop()];
  s.noStock = 0;
  s.turn = next(s, s.dealer);
  s.phase = "Draw";
  update(s);
  for (let i = 0; i < s.n; i++) {
    const groups = rummyMelds(s.hands[i], s.wild);
    if (groups) {
      declare(s, i, groups);
      return;
    }
  }
}
function update(s) {
  s.table = [{ card: s.discards.at(-1), label: "Discard pile" }];
  s.prompt =
    (s.phase === "Draw" ? "Draw one card." : "Choose a card to discard.") +
    (s.wild
      ? " Wild rank: " + (s.wild === "T" ? "10" : s.wild) + "."
      : " Printed jokers are wild.") +
    " Stock: " +
    s.stock.length +
    ".";
}
function declare(s, i, groups) {
  s.revealed = groups.flatMap((group, j) =>
    group.map((card) => ({ card, label: "Meld " + (j + 1) })),
  );
  finish(
    s,
    s.names[i] + " declares!",
    "All 13 cards form valid groups, including a pure run and a second sequence.",
    [i],
  );
}
export function rummyOptions(s) {
  if (s.phase === "Draw")
    return [
      action("stock", "Draw from stock"),
      action("open", "Take " + label(s.discards.at(-1))),
    ];
  return s.hands[s.turn].filter((c) => c !== s.pickedOpen).map(cardAction);
}
export function rummyMove(s, id) {
  const seat = s.turn;
  if (s.phase === "Draw") {
    const open = id === "open";
    const c = open ? s.discards.pop() : s.stock.pop();
    s.hands[seat].push(c);
    s.pickedOpen = open ? c : null;
    s.noStock = open ? s.noStock + 1 : 0;
    s.phase = "Discard";
    // The open pile can be empty until the current player discards.
    s.table = s.discards.length
      ? [{ card: s.discards.at(-1), label: "Discard pile" }]
      : [];
    s.prompt =
      "Choose a card to discard. A valid 13-card hand declares automatically.";
    return;
  }
  const c = id.slice(5);
  take(s, c);
  s.discards.push(c);
  note(s, s.names[seat] + " discarded " + label(c) + ".");
  const groups = rummyMelds(s.hands[seat], s.wild);
  if (groups) {
    declare(s, seat, groups);
    return;
  }
  if (!s.stock.length || s.noStock >= s.n * 15) {
    finish(
      s,
      "Drawn deal",
      s.stock.length
        ? "The open pile repeated for too long."
        : "The stock ran out before a declaration.",
    );
    return;
  }
  s.turn = next(s);
  s.phase = "Draw";
  s.pickedOpen = null;
  update(s);
}
function affinity(card, other, w) {
  if (wild(card, w)) return 100;
  let quality = 0;
  for (const c of other) {
    if (c === card || wild(c, w)) continue;
    if (c[0] === card[0] && suit(c) !== suit(card)) quality += 4;
    if (suit(c) === suit(card)) {
      let gap = Math.abs(rank(c) - rank(card));
      if (gap >= 11) gap = 13 - gap;
      quality += gap === 1 ? 5 : gap === 2 ? 2 : 0;
    }
  }
  return quality;
}
export function rummyBot(s, opts) {
  const hand = s.hands[s.turn];
  if (s.phase === "Draw") {
    const c = s.discards.at(-1);
    return opts[affinity(c, hand, s.wild) >= 8 && s.noStock < s.n * 2 ? 1 : 0];
  }
  return [...opts].sort(
    (a, b) =>
      affinity(a.card, hand, s.wild) - affinity(b.card, hand, s.wild) ||
      rank(b.card) - rank(a.card),
  )[0];
}
