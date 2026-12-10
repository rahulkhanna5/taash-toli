import {
  cardAction,
  deck,
  finish,
  next,
  note,
  rank,
  shuffle,
  suit,
  tableCards,
  take,
  winningPlay,
} from "./cards.mjs";
export function startPabi(s) {
  const cards = shuffle(deck());
  cards.forEach((c, i) => s.hands[i % s.n].push(c));
  s.turn = s.hands.findIndex((h) => h.includes("AS"));
  s.opening = true;
  s.trick = [];
  s.waste = [];
  s.out = [];
  s.positions = new Map();
  s.prompt = "Open with the ace of spades.";
}
export function pabiOptions(s) {
  const hand = s.hands[s.turn];
  if (s.opening && !s.trick.length) return [cardAction("AS")];
  const matches = s.trick.length
    ? hand.filter((c) => suit(c) === suit(s.trick[0].card))
    : [];
  return (matches.length ? matches : hand).map(cardAction);
}
function activeAfter(s, i) {
  let n = i;
  do {
    n = next(s, n);
  } while (!s.hands[n].length);
  return n;
}
export function pabiMove(s, id) {
  const c = id.slice(5),
    seat = s.turn;
  take(s, c);
  s.trick.push({ seat, card: c });
  tableCards(s, s.trick);
  const cut = !s.opening && suit(c) !== suit(s.trick[0].card);
  const active = s.hands
    .map((h, i) => (h.length ? i : -1))
    .filter((i) => i >= 0);
  const complete =
    cut || active.every((i) => s.trick.some((p) => p.seat === i));
  if (complete) {
    const winner = winningPlay(s.trick, null).seat;
    if (cut) {
      s.hands[winner].push(...s.trick.map((p) => p.card));
      note(s, s.names[winner] + " picked up " + s.trick.length + " cards.");
    } else {
      s.waste.push(...s.trick.map((p) => p.card));
      note(s, s.names[winner] + " takes the lead.");
    }
    s.trick = [];
    s.opening = false;
    s.hands.forEach((h, i) => {
      if (!h.length && !s.out.includes(i)) s.out.push(i);
    });
    const left = s.hands
      .map((h, i) => (h.length ? i : -1))
      .filter((i) => i >= 0);
    if (left.length <= 1) {
      finish(
        s,
        left.length
          ? s.names[left[0]] + " is the last holding cards"
          : "Everyone is out!",
        "Finish order: " +
          [...s.out, ...left].map((i) => s.names[i]).join(", "),
        left.length ? [...s.out] : [],
      );
      return;
    }
    s.turn = s.hands[winner].length ? winner : activeAfter(s, winner);
    const key =
      s.turn + "|" + s.hands.map((h) => [...h].sort().join(",")).join("|");
    const count = (s.positions.get(key) || 0) + 1;
    s.positions.set(key, count);
    if (count >= 3) {
      finish(s, "Drawn deal", "The same position occurred three times.");
      return;
    }
  } else {
    s.turn = activeAfter(s, seat);
  }
  s.prompt =
    "Follow suit if you can. An off-suit card makes the highest lead-suit player pick up.";
}
export function pabiBot(s, opts) {
  return [...opts].sort((a, b) => rank(b.card) - rank(a.card))[0];
}
