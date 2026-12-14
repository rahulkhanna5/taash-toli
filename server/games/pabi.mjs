import { randomInt } from "node:crypto";
import {
  cardAction, deck, finish, next, note, rank, shuffle, suit, suitNames,
  tableCards, take, winningPlay,
} from "./cards.mjs";

export function startPabi(s) {
  shuffle(deck()).forEach((card, i) => s.hands[i % s.n].push(card));
  s.turn = s.hands.findIndex((hand) => hand.includes("AS"));
  s.opening = true;
  s.trick = [];
  s.trickNumber = 1;
  s.waste = [];
  s.out = [];
  s.positions = new Map();
}

export function pabiOptions(s) {
  if (s.opening) return [cardAction("AS")];
  const hand = s.hands[s.turn];
  const follows = s.trick.length
    ? hand.filter((card) => suit(card) === suit(s.trick[0].card))
    : [];
  return (follows.length ? follows : hand).map(cardAction);
}

// A player who went out with three or more still playing is already safe.
// Only a player still in the deal can collect a cut or earn the next lead.
function highPlay(s) {
  if (!s.trick.length) return null;
  const led = suit(s.trick[0].card);
  const eligible = s.trick.filter((p) => !s.out.includes(p.seat) && suit(p.card) === led);
  return eligible.length ? winningPlay(eligible, null) : null;
}

function clockwise(s, from) {
  let seat = next(s, from);
  while (seat !== from && !s.hands[seat].length) seat = next(s, seat);
  return seat;
}

function markSafe(s, seat) {
  if (!s.hands[seat].length && !s.out.includes(seat)) {
    s.out.push(seat);
    note(s, s.names[seat] + " is safe.");
  }
}

function settle(s, cut) {
  const pile = s.trick.map((p) => p.card);
  const high = highPlay(s);
  const last = s.trick.at(-1).seat;
  let lead = high?.seat ?? last;
  const event = { number: s.trickNumber, suit: suit(pile[0]), count: pile.length };
  if (cut && high) {
    s.hands[lead].push(...pile);
    Object.assign(event, { kind: "pickup", from: last, to: lead });
    note(s, "Thulla! " + s.names[last] + " gave " + pile.length + " cards to " + s.names[lead] + ".");
  } else if (high && !s.hands[lead].length && s.n - s.out.length === 2) {
    const other = s.hands.findIndex((_, i) => i !== lead && !s.out.includes(i));
    const hand = s.hands[other];
    if (hand.length) {
      const [drawn] = hand.splice(randomInt(hand.length), 1);
      s.hands[lead].push(drawn);
      s.waste.push(...pile);
      Object.assign(event, { kind: "draw", from: other, to: lead });
      note(s, s.names[lead] + " finished high and drew a card from " + s.names[other] + ".");
      markSafe(s, other);
    } else {
      // Both final cards are on the felt. The lower card gets out first.
      s.hands[lead].push(...pile);
      event.kind = "showdown";
    }
  } else {
    s.waste.push(...pile);
    event.kind = "clear";
  }
  for (const { seat } of s.trick) markSafe(s, seat);
  if (s.n - s.out.length === 1) {
    const loser = s.hands.findIndex((_, i) => !s.out.includes(i));
    finish(s, s.names[loser] + " is the last holding cards",
      "Finish order: " + [...s.out, loser].map((i) => s.names[i]).join(", "), [...s.out]);
  } else {
    if (!s.hands[lead].length) lead = clockwise(s, lead);
    s.turn = lead;
    if (event.kind === "clear") note(s, s.names[lead] + " leads next.");
    const key = lead + "|" + s.hands.map((h) => [...h].sort().join(",")).join("|");
    const repeats = (s.positions.get(key) || 0) + 1;
    s.positions.set(key, repeats);
    if (repeats >= 3) finish(s, "Drawn deal", "The same position occurred three times.");
  }
  s.lastTrick = event;
  s.trick = [];
  s.trickNumber++;
}

export function pabiMove(s, id) {
  const card = id.slice(5), seat = s.turn;
  take(s, card);
  s.opening = false;
  s.trick.push({ seat, card });
  tableCards(s, s.trick);
  if (s.n - s.out.length > 2) markSafe(s, seat);
  const cut = suit(card) !== suit(s.trick[0].card);
  const nextSeat = clockwise(s, seat);
  if (cut || s.trick.some((p) => p.seat === nextSeat)) settle(s, cut);
  else s.turn = nextSeat;
}

export function thullaView(s, seat) {
  const led = s.trick.length ? suit(s.trick[0].card) : null;
  const high = highPlay(s);
  const guidance = s.opening ? "The ace of spades opens the deal."
    : s.out.includes(seat) ? "You are safe. Watch the remaining players."
    : !led ? (s.turn === seat ? "Lead any card from your hand." : s.names[s.turn] + " leads next.")
    : s.turn === seat && !s.hands[seat].some((card) => suit(card) === led)
      ? (high ? "No " + suitNames[led].toLowerCase() + "? Give " + s.names[high.seat] + " a thulla." : "Play any card. The lead player is already safe.")
      : "Follow " + suitNames[led].toLowerCase() + " if you can.";
  return {
    prompt: s.over ? s.prompt : guidance,
    thulla: {
      number: s.trickNumber, led, highSeat: high?.seat ?? null, highCard: high?.card ?? null,
      last: s.lastTrick ?? null, opening: s.opening, remaining: s.n - s.out.length,
    },
  };
}

export function pabiBot(s, opts) {
  const descending = [...opts].sort((a, b) => rank(b.card) - rank(a.card));
  const high = highPlay(s);
  if (!high || suit(descending[0].card) !== suit(high.card)) return descending[0];
  // Shed a high card under cover, otherwise keep the exposure as low as possible.
  return descending.find((a) => rank(a.card) < rank(high.card)) ?? descending.at(-1);
}
