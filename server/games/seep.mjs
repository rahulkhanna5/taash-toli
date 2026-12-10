import {
  action,
  cardAction,
  deck,
  deal,
  next,
  note,
  rank,
  shuffle,
  suit,
  take,
  teamResult,
  label,
} from "./cards.mjs";

export const seepValue = (c) => (c[0] === "A" ? 1 : rank(c));
const cardPoints = (c) =>
  suit(c) === "S" ? seepValue(c) : c === "TD" ? 6 : c[0] === "A" ? 1 : 0;
const loose = (c) => ({
  value: seepValue(c),
  cards: [c],
  owners: [],
  cement: false,
});
const house = (p) => p.owners.length > 0;
const scorePile = (p) => p.cards.reduce((n, c) => n + cardPoints(c), 0);
function refresh(s) {
  s.table = s.floor.flatMap((p) =>
    p.cards.map((card) => ({
      card,
      label: house(p) ? (p.cement ? "Locked " : "House ") + p.value : "Loose",
    })),
  );
}
export function startSeep(s) {
  s.turn = next(s, s.dealer);
  s.points = [0, 0];
  s.captured = [[], []];
  s.first = true;
  s.lastCapture = null;
  do {
    s.stock = shuffle(deck());
    s.hands = s.names.map(() => []);
    deal(s, 4);
  } while (!s.hands[s.turn].some((c) => seepValue(c) >= 9));
  s.floor = s.stock.splice(-4).map(loose);
  s.phase = "Bid";
  s.prompt = "Choose a house value from your first four cards.";
  s.table = [];
}
// Prefer the highest-scoring compatible group when different sums overlap.
function sumGroup(piles, total) {
  if (total < 0) return null;
  const best = Array(total + 1).fill(null);
  best[0] = { piles: [], score: 0 };
  for (const p of piles.filter((p) => !house(p))) {
    for (let n = total; n >= p.value; n--) {
      const prev = best[n - p.value];
      if (!prev) continue;
      const score = prev.score + scorePile(p) * 100 + 1;
      if (!best[n] || score > best[n].score)
        best[n] = { piles: [...prev.piles, p], score };
    }
  }
  return best[total]?.piles ?? null;
}
function collect(piles, target) {
  const found = piles.filter((p) => p.value === target);
  let group;
  while (
    (group = sumGroup(
      piles.filter((p) => !found.includes(p)),
      target,
    )) !== null
  )
    found.push(...group);
  return found;
}
function plans(s, c) {
  const v = seepValue(c),
    hand = s.hands[s.turn].filter((card) => card !== c);
  const reserved = s.floor.filter(
    (p) =>
      p.owners.includes(s.turn) &&
      p.value === v &&
      !hand.some((x) => seepValue(x) === v),
  );
  const all = collect(s.floor, v),
    opts = [];
  if (!s.first || v === s.bid) {
    if (all.length) {
      opts.push({
        id: "capture",
        label: "Capture " + all.map((p) => p.value).join(" + "),
        piles: all,
      });
    } else if (!reserved.length) {
      opts.push({ id: "lay", label: "Lay " + label(c), piles: [] });
    }
  }
  if (reserved.length) return opts;
  for (let target = 9; target <= 13; target++) {
    if (s.first && target !== s.bid) continue;
    const old = s.floor.find((p) => house(p) && p.value === target);
    const held = hand.some((card) => seepValue(card) === target);
    if (!held && !old?.owners.includes((s.turn + 2) % 4)) continue;
    const groups = [];
    if (target >= v) {
      const g = sumGroup(s.floor, target - v);
      if (g && (g.length || old)) groups.push(g);
    }
    for (const p of s.floor)
      if (
        house(p) &&
        !p.cement &&
        !p.owners.includes(s.turn) &&
        p.value + v === target &&
        held
      )
        groups.push([p]);
    for (const group of groups) {
      const extras = collect(
        s.floor.filter((p) => !group.includes(p)),
        target,
      );
      const selected = [...group, ...extras];
      if (!selected.length) continue;
      const owners = new Set(old?.owners ?? []);
      if (held) owners.add(s.turn);
      opts.push({
        id: "build:" + target + ":" + groups.indexOf(group),
        label:
          (old ? "Cement " : "Build ") +
          target +
          " with " +
          selected.map((p) => p.value).join(" + "),
        piles: selected,
        target,
        owners: [...owners],
        cement: extras.length > 0,
      });
    }
  }
  return opts;
}
export function seepOptions(s) {
  if (s.phase === "Bid")
    return [
      ...new Set(s.hands[s.turn].map(seepValue).filter((n) => n >= 9)),
    ].map((n) => action("bid:" + n, "Bid " + n));
  if (s.phase === "Choose move")
    return [
      ...plans(s, s.selected).map((p) => action(p.id, p.label)),
      action("back", "Choose another card"),
    ];
  return s.hands[s.turn].filter((c) => plans(s, c).length > 0).map(cardAction);
}
export function seepMove(s, id) {
  if (s.phase === "Bid") {
    s.bid = Number(id.slice(4));
    s.phase = "Choose card";
    refresh(s);
    s.prompt = "Open by building or playing the bid value of " + s.bid + ".";
    return;
  }
  if (s.phase === "Choose card") {
    s.selected = id.slice(5);
    s.phase = "Choose move";
    s.prompt = "Choose how to play " + label(s.selected) + ".";
    return;
  }
  if (id === "back") {
    s.phase = "Choose card";
    s.prompt = "Choose a card from your hand.";
    return;
  }
  const c = s.selected,
    seat = s.turn,
    plan = plans(s, c).find((o) => o.id === id);
  take(s, c);
  s.floor = s.floor.filter((p) => !plan.piles.includes(p));
  const cards = [c, ...plan.piles.flatMap((p) => p.cards)];
  const last = s.hands.every((h) => h.length === 0) && !s.first;
  if (id === "capture") {
    s.captured[seat % 2].push(...cards);
    s.lastCapture = seat;
    if (!s.floor.length && !last) s.points[seat % 2] += s.first ? 25 : 50;
  } else if (id === "lay") s.floor.push(loose(c));
  else
    s.floor.push({
      value: plan.target,
      cards,
      owners: plan.owners,
      cement: plan.cement,
    });
  note(s, s.names[seat] + " · " + plan.label + ".");
  if (s.first) {
    deal(s, 8);
    s.first = false;
  }
  if (last) {
    if (s.lastCapture !== null)
      s.captured[s.lastCapture % 2].push(...s.floor.flatMap((p) => p.cards));
    const scores = s.points.map(
      (n, i) => n + s.captured[i].reduce((sum, x) => sum + cardPoints(x), 0),
    );
    teamResult(s, scores);
    refresh(s);
    return;
  }
  s.turn = next(s);
  s.phase = "Choose card";
  s.prompt = "Choose a card to capture, build a house or lay on the table.";
  refresh(s);
}
export function seepBot(s, opts) {
  if (s.phase === "Bid") return opts.at(-1);
  if (s.phase === "Choose move")
    return (
      opts.find((o) => o.id === "capture") ||
      opts.find((o) => o.id.startsWith("build:")) ||
      opts[0]
    );
  function value(c) {
    return Math.max(
      ...plans(s, c).map((p) =>
        p.id === "capture"
          ? 100 + p.piles.reduce((n, x) => n + scorePile(x), 0)
          : p.target
            ? 20
            : -seepValue(c),
      ),
    );
  }
  return [...opts].sort((a, b) => value(b.card) - value(a.card))[0];
}
