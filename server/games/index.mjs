import { bySeat } from "./cards.mjs";
import {
  startTricks,
  trickOptions,
  trickMove,
  trickBot,
  trickStatus,
} from "./tricks.mjs";
import {
  startShowdown,
  showdownOptions,
  showdownMove,
  showdownBot,
} from "./showdown.mjs";
import { startPabi, pabiOptions, pabiMove, pabiBot, thullaView } from "./pabi.mjs";
import { startRummy, rummyOptions, rummyMove, rummyBot } from "./rummy.mjs";
import { startSeep, seepOptions, seepMove, seepBot } from "./seep.mjs";

const tricks = [startTricks, trickOptions, trickMove, trickBot];
const showdown = [startShowdown, showdownOptions, showdownMove, showdownBot];
// All games offer one complete deal; the table can immediately deal again.
export const games = {
  "teen-patti": {
    name: "Teen Patti",
    min: 3,
    max: 6,
    rules:
      "Three cards, one-point ante. Blind play costs the stake; seen play costs double. Show heads-up or at four circuits of stakes. A-2-3 is the highest run. Equal hands share. Looking is private. All three cards at every seat are revealed when the deal ends, including folds.",
    engine: showdown,
  },
  poker: {
    name: "Poker",
    min: 2,
    max: 9,
    rules:
      "Texas Hold’em. Blinds 1/2; bets of 2 before and after the flop, 4 on turn and river. One raise per street. Make the best five cards. Points reset every deal.",
    engine: showdown,
  },
  pabi: {
    name: "Thulla",
    min: 3,
    max: 8,
    rules:
      "The ace of spades opens. Follow the lead suit if you have it. An off-suit card stops play and the highest player still in that suit takes the pile. Otherwise the highest eligible player leads. With three or more players, your last card makes you safe immediately. In the final duel, finishing high means drawing a random card from your opponent to lead. If both play their last card, the lower card escapes. The last player holding cards loses. Three repeated positions draw.",
    engine: [startPabi, pabiOptions, pabiMove, pabiBot],
  },
  "dehla-pakad": {
    name: "Dehla Pakad",
    min: 4,
    max: 4,
    team: true,
    rules:
      "Choose trump from five cards. The same player must win two consecutive tricks to bank the pile. The last trick always collects. Most tens wins; 2–2 goes to the non-dealing team.",
    engine: tricks,
  },
  "call-break": {
    name: "Call Break",
    min: 4,
    max: 4,
    rules:
      "Call 1–8. Follow suit and overtake if possible. When void, play a winning spade if you can. Make your call for its value plus 0.1 per extra trick; a missed call scores minus the call. One-deal match.",
    engine: tricks,
  },
  "indian-rummy": {
    name: "Indian Rummy",
    min: 2,
    max: 6,
    rules:
      "Draw and discard to arrange all 13 cards into runs or sets of different suits. At least two runs, including one pure. Printed jokers and the indicator rank are wild. Valid hands declare automatically. An empty stock or 15 circuits without drawing stock is a draw.",
    engine: [startRummy, rummyOptions, rummyMove, rummyBot],
  },
  "twenty-nine": {
    name: "Twenty-Nine",
    min: 4,
    max: 4,
    team: true,
    rules:
      "Open-trump quick deal. Bid 15–28 using four cards. J, 9, A, 10 score 3, 2, 1, 1. Follow suit. Meet the bid across eight tricks. No marriage bonus or last-trick point.",
    engine: tricks,
  },
  seep: {
    name: "Seep",
    min: 4,
    max: 4,
    team: true,
    rules:
      "Bid 9–13. Capture equal values or sums, build and cement houses while holding their value. Compatible captures are combined automatically, with scoring groups preferred when sums overlap. Spades, aces and the diamond ten score. A sweep adds 50, opening sweep 25, last sweep 0.",
    engine: [startSeep, seepOptions, seepMove, seepBot],
  },
  "court-piece": {
    name: "Court Piece",
    min: 4,
    max: 4,
    team: true,
    rules:
      "Open Rang. Choose trump from the first five cards. Follow suit. Highest trump or highest led suit takes the trick. First partnership to win seven tricks wins the deal.",
    engine: tricks,
  },
  "teen-do-panch": {
    name: "Teen Do Panch",
    min: 3,
    max: 3,
    rules:
      "Use 30 cards. Targets are 5 for the trump caller, 3 for the next seat and 2 for the dealer. Follow suit. This single-deal table scores tricks above or below target; the highest difference wins.",
    engine: tricks,
  },
};
export function createMatch(slug, names, dealer = names.length - 1) {
  const game = Object.hasOwn(games, slug) ? games[slug] : null;
  if (!game || names.length < game.min || names.length > game.max)
    throw Error("Unsupported table size");
  const s = {
    slug,
    n: names.length,
    names: [...names],
    dealer,
    turn: 0,
    hands: names.map(() => []),
    table: [],
    log: [],
    over: false,
    phase: "Play",
    prompt: "",
  };
  game.engine[0](s);
  if (game.engine === tricks || slug === "pabi" || slug === "seep")
    s.dealtHands = s.hands.map((hand) => [...hand]);
  return s;
}
export const options = (s) => (s.over ? [] : games[s.slug].engine[1](s));
export function move(s, id) {
  if (s.over || !options(s).some((o) => o.id === id))
    throw Error("Choose a legal move.");
  games[s.slug].engine[2](s, id);
}
export function botMove(s) {
  const opts = options(s),
    pick = games[s.slug].engine[3](s, opts);
  if (!pick) throw Error("No legal move for " + s.slug + " in " + s.phase);
  games[s.slug].engine[2](s, pick.id);
  return pick.id;
}
export function publicMatch(s, seat) {
  const game = games[s.slug],
    blind = s.seen && !s.seen[seat] && !s.over;
  function status(i) {
    if (s.folded)
      return s.folded.includes(i)
        ? "Folded"
        : s.over && s.net
          ? "Net " + s.net[i] + " points"
          : s.paid[i] + " in pot";
    if (s.wins) return trickStatus(s, i);
    if (s.slug === "pabi" && s.out.includes(i)) return "Safe";
    return "";
  }
  return {
    over: s.over,
    phase: s.phase,
    dealer: s.dealer,
    prompt: s.prompt,
    ...(s.slug === "pabi" ? thullaView(s, seat) : {}),
    turn: s.turn,
    hand: blind ? [] : s.hands[seat],
    blind: !!blind,
    table: s.table,
    revealed: s.over ? s.revealed || [] : [],
    ...(s.over
      ? {
          finalHands: s.dealtHands || s.hands,
          handCaption: s.dealtHands ? "Cards dealt" : "Final hands",
        }
      : {}),
    log: s.log,
    result: s.result,
    info: [
      s.trump
        ? "Trump: " +
          { S: "Spades", H: "Hearts", D: "Diamonds", C: "Clubs" }[s.trump]
        : "",
      s.pot ? "Pot: " + s.pot + " points" : "",
      s.wild ? "Wild rank: " + s.wild : "",
      s.completed ? "Tricks: " + s.completed : "",
    ]
      .filter(Boolean)
      .join("   ·   "),
    actions: seat === s.turn ? options(s) : [],
    players: bySeat(s, (i) => ({
      name: s.names[i],
      count: s.hands[i].length,
      status: status(i),
      ...(s.folded
        ? {
            playState: s.folded.includes(i)
              ? "Folded"
              : s.seen
                ? s.seen[i]
                  ? "Seen"
                  : "Blind"
                : "Playing",
          }
        : {}),
      team: game.team ? (i % 2 === 0 ? "Gold" : "Plum") : null,
    })),
  };
}
