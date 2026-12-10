import {
  action,
  bySeat,
  cardAction,
  deal,
  deck,
  finish,
  individualResult,
  label,
  next,
  note,
  rank,
  shuffle,
  suit,
  suitActions,
  suitNames,
  tableCards,
  take,
  teamName,
  teamResult,
  winningPlay,
} from "./cards.mjs";

const is29 = (s) => s.slug === "twenty-nine";
const isCall = (s) => s.slug === "call-break";
const isDehla = (s) => s.slug === "dehla-pakad";
const is325 = (s) => s.slug === "teen-do-panch";
const points29 = (c) => ({ J: 3, 9: 2, A: 1, T: 1 })[c[0]] || 0;
const tricksPerDeal = (s) => (is29(s) ? 8 : is325(s) ? 10 : 13);
function setPlay(s) {
  s.phase = "play";
  s.prompt = "Play a card. Follow the lead suit if you can.";
}
export function startTricks(s) {
  s.trick = [];
  s.wins = bySeat(s, () => 0);
  s.totals = [0, 0];
  s.takenTens = [0, 0];
  s.completed = 0;
  s.bids = bySeat(s, () => null);
  s.turn = s.leader = next(s, s.dealer);
  s.stock = shuffle(
    is29(s)
      ? deck("789TJQKA")
      : is325(s)
        ? [...deck("89TJQKA"), "7H", "7S"]
        : deck(),
  );
  if (is29(s)) {
    deal(s, 4);
    s.highBid = 14;
    s.bidder = null;
    s.passed = [];
    s.phase = "auction";
    s.prompt = "Bid for your team or pass. There are 28 card points.";
  } else if (isCall(s)) {
    deal(s, 13);
    s.trump = "S";
    s.phase = "calls";
    s.prompt = "Call how many tricks you will win.";
  } else {
    deal(s, 5);
    s.phase = "trump";
    s.prompt = "Choose trump from your opening five cards.";
  }
}
function legalCards(s) {
  const hand = s.hands[s.turn];
  if (!s.trick.length) return hand;
  const led = suit(s.trick[0].card),
    matching = hand.filter((c) => suit(c) === led);
  if (!isCall(s)) return matching.length ? matching : hand;
  const high = winningPlay(s.trick, "S").card;
  if (matching.length) {
    const beats =
      suit(high) === led ? matching.filter((c) => rank(c) > rank(high)) : [];
    return beats.length ? beats : matching;
  }
  const winningSpades = hand.filter(
    (c) => suit(c) === "S" && (suit(high) !== "S" || rank(c) > rank(high)),
  );
  return winningSpades.length ? winningSpades : hand;
}
export function trickOptions(s) {
  if (s.phase === "trump") return suitActions();
  if (s.phase === "auction") {
    const bids = Array.from({ length: 28 - s.highBid }, (_, i) =>
      action("bid:" + (s.highBid + i + 1), "Bid " + (s.highBid + i + 1)),
    );
    if (s.bidder !== null || s.passed.length < 3)
      bids.push(action("pass", "Pass"));
    return bids;
  }
  if (s.phase === "calls")
    return Array.from({ length: 8 }, (_, i) =>
      action("bid:" + (i + 1), "Call " + (i + 1)),
    );
  return legalCards(s).map(cardAction);
}
function selectTrump(s, value) {
  s.trump = value;
  deal(s, tricksPerDeal(s) - s.hands[0].length);
  s.turn = s.leader;
  note(s, "Trump is " + suitNames[value] + ".");
  setPlay(s);
}
function auction(s, id) {
  if (id === "pass") s.passed.push(s.turn);
  else {
    s.bidder = s.turn;
    s.highBid = Number(id.slice(4));
    note(s, s.names[s.turn] + " bids " + s.highBid + ".");
  }
  if ((s.bidder !== null && s.passed.length === 3) || s.highBid === 28) {
    s.turn = s.bidder;
    s.phase = "trump";
    s.prompt = "Choose open trump for your contract of " + s.highBid + ".";
    return;
  }
  do {
    s.turn = next(s);
  } while (s.passed.includes(s.turn));
}
function scoreDeal(s) {
  if (isCall(s)) {
    const scores = s.wins.map((won, i) =>
      won < s.bids[i]
        ? -s.bids[i]
        : Number((s.bids[i] + (won - s.bids[i]) / 10).toFixed(1)),
    );
    individualResult(s, scores);
    return;
  }
  if (is325(s)) {
    const scores = s.wins.map((won, i) => won - quota(s, i));
    individualResult(s, scores, "above target");
    return;
  }
  if (isDehla(s)) {
    teamResult(s, s.takenTens, "tens", s.leader % 2);
    return;
  }
  if (is29(s)) {
    const t = s.bidder % 2,
      made = s.totals[t] >= s.highBid;
    finish(
      s,
      teamName(s, made ? t : 1 - t) + " win",
      teamName(s, t) +
        " collected " +
        s.totals[t] +
        " of their " +
        s.highBid +
        " bid.",
      bySeat(s, (i) => i).filter((i) => i % 2 === (made ? t : 1 - t)),
    );
    return;
  }
  teamResult(s, [s.wins[0] + s.wins[2], s.wins[1] + s.wins[3]], "tricks");
}
function quota(s, seat) {
  return seat === s.dealer ? 2 : seat === s.leader ? 5 : 3;
}
export function trickMove(s, id) {
  if (s.phase === "auction") {
    auction(s, id);
    return;
  }
  if (s.phase === "calls") {
    s.bids[s.turn] = Number(id.slice(4));
    s.turn = next(s);
    if (s.bids.every((n) => n !== null)) setPlay(s);
    return;
  }
  if (s.phase === "trump") {
    selectTrump(s, id.slice(6));
    return;
  }
  const c = id.slice(5);
  take(s, c);
  s.trick.push({ seat: s.turn, card: c });
  tableCards(s, s.trick);
  if (s.trick.length < s.n) {
    s.turn = next(s);
    return;
  }
  const winner = winningPlay(
    s.trick,
    s.trump,
    is29(s) ? "78QKTA9J" : undefined,
  ).seat;
  s.completed++;
  s.wins[winner]++;
  s.turn = winner;
  note(s, s.names[winner] + " won trick " + s.completed + ".");
  if (is29(s))
    s.totals[winner % 2] += s.trick.reduce((n, p) => n + points29(p.card), 0);
  if (isDehla(s)) {
    s.looseTens =
      (s.looseTens || 0) + s.trick.filter((p) => p.card[0] === "T").length;
    if (s.lastWinner === winner || s.completed === 13) {
      s.takenTens[winner % 2] += s.looseTens;
      s.looseTens = 0;
      s.lastWinner = null;
    } else s.lastWinner = winner;
  }
  s.trick = [];
  if (
    s.completed === tricksPerDeal(s) ||
    (s.slug === "court-piece" &&
      s.wins[winner % 2] + s.wins[(winner % 2) + 2] >= 7)
  )
    scoreDeal(s);
}
export function trickStatus(s, i) {
  if (s.phase === "auction" || (is29(s) && s.phase === "trump"))
    return s.passed.includes(i)
      ? "Passed"
      : s.bidder === i
        ? "Bid " + s.highBid
        : "";
  if (is29(s))
    return (
      s.totals[i % 2] +
      " points" +
      (s.bidder === i ? " · bid " + s.highBid : "")
    );
  if (is325(s)) return s.wins[i] + " / " + quota(s, i) + " tricks";
  if (isDehla(s)) return s.takenTens[i % 2] + " tens";
  return (
    s.wins[i] +
    " tricks" +
    (isCall(s) && s.bids[i] !== null ? " · call " + s.bids[i] : "")
  );
}
export function trickBot(s, opts) {
  const hand = s.hands[s.turn];
  if (s.phase === "trump")
    return [...opts].sort(
      (a, b) => strength(b.id.slice(6)) - strength(a.id.slice(6)),
    )[0];
  function strength(trump) {
    return hand.reduce(
      (sum, c) => sum + (suit(c) === trump ? 4 + rank(c) / 5 : 0),
      0,
    );
  }
  if (s.phase === "auction") {
    const target = Math.min(28, 15 + hand.reduce((n, c) => n + points29(c), 0));
    return (
      opts.find((o) => o.id === "bid:" + target) ||
      opts.find((o) => o.id === "pass") ||
      opts[0]
    );
  }
  if (s.phase === "calls")
    return opts[
      Math.min(
        7,
        Math.max(
          0,
          hand.filter((c) => rank(c) >= 13 || (suit(c) === "S" && rank(c) >= 8))
            .length - 1,
        ),
      )
    ];
  const order = is29(s) ? "78QKTA9J" : "23456789TJQKA";
  const sorted = [...opts].sort(
    (a, b) => order.indexOf(a.card[0]) - order.indexOf(b.card[0]),
  );
  if (!s.trick.length) return sorted.at(-1);
  return (
    sorted.find(
      (o) =>
        winningPlay(
          [...s.trick, { seat: s.turn, card: o.card }],
          s.trump,
          order,
        ).seat === s.turn,
    ) || sorted[0]
  );
}
