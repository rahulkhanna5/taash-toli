import { randomInt } from "node:crypto";

export const suits = ["S", "H", "D", "C"];
export const suitNames = {
  S: "Spades",
  H: "Hearts",
  D: "Diamonds",
  C: "Clubs",
};
export const ranks = "23456789TJQKA";
export const rank = (c) => ranks.indexOf(c[0]) + 2;
export const suit = (c) => c[1];
export const label = (c) =>
  c[0] === "X" ? "Joker" : (c[0] === "T" ? "10" : c[0]) + " " + suitNames[c[1]];
export const action = (id, title, card) => ({
  id,
  label: title,
  ...(card ? { card } : {}),
});
export const cardAction = (c) => action("card:" + c, label(c), c);
export const suitActions = () =>
  suits.map((s) => action("trump:" + s, suitNames[s]));
export const next = (s, seat = s.turn) => (seat + 1) % s.n;
export const bySeat = (s, fn) => Array.from({ length: s.n }, (_, i) => fn(i));
export function deck(allowed = ranks) {
  return suits.flatMap((s) => [...allowed].map((r) => r + s));
}
export function shuffle(cards) {
  const result = [...cards];
  for (let i = result.length - 1; i > 0; i--) {
    const j = randomInt(i + 1);
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
}
export function deal(s, count) {
  for (let k = 0; k < count; k++)
    for (const [seat, hand] of s.hands.entries()) {
      const card = s.stock.pop();
      hand.push(card);
      s.dealtHands?.[seat].push(card);
    }
}
export function take(s, c) {
  const hand = s.hands[s.turn],
    i = hand.indexOf(c);
  if (i < 0) throw Error("Card is not in this hand");
  hand.splice(i, 1);
}
export function note(s, message) {
  s.log.push(message);
  if (s.log.length > 8) s.log.shift();
}
export function finish(s, title, details, winners = []) {
  s.over = true;
  s.prompt = title;
  s.result = { title, details, winners };
}
export function teamName(s, t) {
  return s.names.filter((_, i) => i % 2 === t).join(" & ");
}
export function teamResult(s, points, unit = "points", tiesTo = null) {
  const winner =
    points[0] === points[1] ? tiesTo : Number(points[1] > points[0]);
  const detail = points
    .map((p, t) => teamName(s, t) + " · " + p + " " + unit)
    .join("  /  ");
  finish(
    s,
    winner === null ? "The teams tied" : teamName(s, winner) + " win",
    detail,
    bySeat(s, (i) => i).filter((i) => i % 2 === winner),
  );
}
export function individualResult(s, scores, unit = "points") {
  const best = Math.max(...scores);
  const winners = s.names.filter((_, i) => scores[i] === best);
  finish(
    s,
    winners.join(" & ") + (winners.length === 1 ? " wins" : " tie"),
    s.names
      .map((name, i) => name + " · " + scores[i] + " " + unit)
      .join("  /  "),
    bySeat(s, (i) => i).filter((i) => scores[i] === best && winners.length < s.n),
  );
}
export function winningPlay(trick, trump, order = ranks) {
  const led = suit(trick[0].card);
  const value = (c) =>
    (suit(c) === trump ? 32 : suit(c) === led ? 16 : 0) + order.indexOf(c[0]);
  return trick.reduce((high, p) =>
    value(p.card) > value(high.card) ? p : high,
  );
}
export function tableCards(s, trick) {
  s.table = trick.map((p) => ({ card: p.card, label: s.names[p.seat], seat: p.seat }));
}
