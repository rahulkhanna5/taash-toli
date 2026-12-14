import test from "node:test";
import assert from "node:assert/strict";
import {
  games,
  createMatch,
  botMove,
  options,
  move,
  publicMatch,
} from "../games/index.mjs";
import { compare, teenValue, pokerValue } from "../games/showdown.mjs";
import { rummyMelds } from "../games/rummy.mjs";

const seats = (n) => Array.from({ length: n }, (_, i) => "Seat " + (i + 1));
for (const [slug, config] of Object.entries(games)) {
  test(slug + " completes at both supported table sizes", () => {
    for (const n of new Set([config.min, config.max])) {
      for (let round = 0; round < 5; round++) {
        const s = createMatch(slug, seats(n), round % n);
        let steps = 0;
        while (!s.over && steps++ < 2000) {
          assert.ok(options(s).length > 0);
          assert.deepEqual(publicMatch(s, (s.turn + 1) % n).actions, []);
          assert.equal(Object.hasOwn(publicMatch(s, s.turn), "stock"), false);
          botMove(s);
        }
        assert.ok(s.over, slug + " must finish");
        assert.ok(s.result.title);
        assert.ok(s.result.details);
        assert.deepEqual(options(s), []);
      }
    }
  });
}
test("three-card ranking and seven-card Hold’em kickers", () => {
  assert.ok(
    compare(teenValue(["2H", "2D", "2S"]), teenValue(["AH", "2H", "3H"])) > 0,
  );
  assert.ok(
    compare(teenValue(["AH", "2S", "3D"]), teenValue(["AS", "KD", "QH"])) > 0,
  );
  assert.ok(
    compare(
      pokerValue(["AS", "2S", "3S", "4S", "5S", "KH", "QD"]),
      pokerValue(["AC", "AD", "AH", "AS", "KC", "2S", "3S"]),
    ) > 0,
  );
  assert.deepEqual(
    pokerValue(["AS", "KD", "QS", "JC", "TD", "7H", "2C"]),
    [4, 14],
  );
  assert.ok(
    compare(
      pokerValue(["AH", "AS", "KD", "QC", "TS", "2H", "3D"]),
      pokerValue(["AD", "AC", "KH", "QS", "9D", "4S", "3H"]),
    ) > 0,
  );
});
test("rummy requires a complete partition, two sequences and a pure run", () => {
  assert.ok(rummyMelds("AH 2H 3H 4S 5S XJ KC KD KS 8H 8D 8S 8C".split(" ")));
  assert.equal(
    rummyMelds("AH AD AS 5H 5D 5S QH QD QS 8H 8D 8S 8C".split(" ")),
    null,
  );
  assert.equal(
    rummyMelds("KH AH 2H 4S 5S 6S KC KD KS 8H 8D 8S 8C".split(" ")),
    null,
  );
  assert.ok(
    rummyMelds("TH JH QH KH AH 4S 5S 6S KC KD KS 7D 8D".split(" "), "K"),
  );
  assert.ok(
    rummyMelds("AH 2H 3H 4S 5S KD 9C 9D 9S 8H 8D 8S 8C".split(" "), "K"),
  );
});
test("Call Break enforces overtaking and winning-trump obligations", () => {
  const s = createMatch("call-break", seats(4));
  s.phase = "play";
  s.turn = 1;
  s.hands[1] = ["2H", "KH", "AS"];
  s.trick = [{ seat: 0, card: "TH" }];
  assert.deepEqual(
    options(s).map((o) => o.card),
    ["KH"],
  );
  s.hands[1] = ["2S", "JS", "3C"];
  s.trick.push({ seat: 2, card: "9S" });
  assert.deepEqual(
    options(s).map((o) => o.card),
    ["JS"],
  );
  assert.throws(() => move(s, "card:3C"));
});
test("Seep takes independent sums and equal singles in one sweep", () => {
  const s = createMatch("seep", seats(4));
  s.first = false;
  s.phase = "Choose card";
  s.turn = 0;
  s.floor = ["AH", "3C", "5S", "7H", "8D"].map((card, i) => ({
    cards: [card],
    value: [1, 3, 5, 7, 8][i],
    owners: [],
    cement: false,
  }));
  s.hands[0] = ["8S", "JS"];
  move(s, "card:8S");
  move(s, "capture");
  assert.equal(s.floor.length, 0);
  assert.equal(s.points[0], 50);
  assert.equal(s.captured[0].length, 6);
});
test("Pabi interrupted trick goes to the highest led-suit player", () => {
  const s = createMatch("pabi", seats(3));
  s.turn = 0;
  s.opening = false;
  s.trick = [];
  s.hands = [
    ["5H", "2C"],
    ["KH", "5S"],
    ["TC", "9D"],
  ];
  move(s, "card:5H");
  move(s, "card:KH");
  move(s, "card:TC");
  assert.equal(s.turn, 1);
  assert.ok(["5H", "KH", "TC"].every((c) => s.hands[1].includes(c)));
});
test("Teen Patti keeps blind hands hidden even from their own seat", () => {
  const s = createMatch("teen-patti", seats(3)),
    i = s.turn;
  assert.deepEqual(publicMatch(s, i).hand, []);
  move(s, "look");
  assert.equal(publicMatch(s, i).hand.length, 3);
  assert.deepEqual(publicMatch(s, (i + 1) % 3).hand, []);
});

test("winner seats distinguish a winning partnership, individual winners, and a draw", async () => {
  const {teamResult, individualResult, finish} = await import("../games/cards.mjs");
  const sample = {n: 4, names: ["A","B","C","D"]};
  teamResult(sample, [3,5]);
  assert.deepEqual(sample.result.winners,[1,3]);
  teamResult(sample, [2,2]);
  assert.deepEqual(sample.result.winners,[]);
  individualResult(sample, [4,0,4,1]);
  assert.deepEqual(sample.result.winners,[0,2]);
  finish(sample, "Drawn deal","Stock exhausted");
  assert.deepEqual(sample.result.winners,[]);
});

test("Teen Patti keeps hands private after looking or folding, then reveals every seat", () => {
  for (const lastAction of ["show", "fold"]) {
    const s = createMatch("teen-patti", seats(3));
    move(s, "look");
    assert.deepEqual(
      publicMatch(s, 1).players.map((p) => p.playState),
      ["Seen", "Blind", "Blind"],
    );
    move(s, "fold");
    for (let seat = 0; seat < 3; seat++) {
      const view = publicMatch(s, seat);
      assert.equal(view.players[0].playState, "Folded");
      assert.equal(view.finalHands, undefined);
      assert.deepEqual(view.revealed, []);
      assert.deepEqual(view.table, []);
      assert.ok(!view.players.some((p) => "hand" in p));
    }
    move(s, lastAction);
    for (let seat = 0; seat < 3; seat++) {
      const view = publicMatch(s, seat);
      assert.ok(view.over);
      assert.deepEqual(view.finalHands, s.hands);
      assert.equal(view.revealed.length, 9);
      assert.ok(!view.result.winners.includes(0));
    }
  }
});
test("finished deals include each seat’s cards even after they have been played", () => {
  for (const [slug, game] of Object.entries(games)) {
    const s = createMatch(slug, seats(game.min));
    for (let moves = 0; !s.over && moves < 2000; ++moves) botMove(s);
    const result = publicMatch(s, 0);
    assert.equal(result.finalHands.length, game.min, slug);
    assert.ok(
      result.finalHands.every((hand) => hand.length > 0),
      slug,
    );
    if (s.dealtHands)
      assert.equal(
        new Set(s.dealtHands.flat()).size,
        s.dealtHands.flat().length,
      );
  }
});

test("Thulla opens with the spade ace, enforces suit, and cuts even on trick one", () => {
  const s = createMatch("pabi", seats(4));
  s.turn = 0;
  s.hands = [["AS", "2H"], ["2S", "9D"], ["KC", "3H"], ["8H", "4C"]];
  assert.deepEqual(options(s).map((o) => o.card), ["AS"]);
  move(s, "card:AS");
  assert.throws(() => move(s, "card:9D"));
  move(s, "card:2S");
  assert.match(publicMatch(s, 2).prompt, /give Seat 1 a thulla/i);
  assert.doesNotMatch(publicMatch(s, 3).prompt, /give Seat 1/i);
  assert.equal(publicMatch(s, 2).thulla.highSeat, 0);
  move(s, "card:KC");
  assert.equal(s.turn, 0);
  assert.deepEqual(s.hands[0], ["2H", "AS", "2S", "KC"]);
  assert.deepEqual(publicMatch(s, 3).thulla.last, {
    number: 1, suit: "S", count: 3, kind: "pickup", from: 2, to: 0,
  });
});

test("safe players finish in play order and the next-highest eligible card leads", () => {
  const s = createMatch("pabi", seats(5));
  s.turn = 3;
  s.hands = [["KS", "AC"], ["3S", "AD"], ["5S", "JD"], ["AS"], ["QS"]];
  for (const card of ["AS", "QS", "KS", "3S", "5S"]) move(s, "card:" + card);
  assert.deepEqual(s.out, [3, 4]);
  assert.equal(s.turn, 0);
  assert.equal(s.over, false);
  assert.equal(s.lastTrick.kind, "clear");
  assert.equal(s.waste.length, 5);
});

test("a final high card draws a private random card and leads it in the duel", () => {
  const s = createMatch("pabi", seats(3));
  s.opening = false;
  s.turn = 1;
  s.out = [0];
  s.hands = [[], ["KH"], ["2H", "4D", "JS"]];
  move(s, "card:KH");
  move(s, "card:2H");
  assert.equal(s.over, false);
  assert.equal(s.turn, 1);
  assert.equal(s.hands[1].length, 1);
  assert.ok(["4D", "JS"].includes(s.hands[1][0]));
  assert.equal(s.hands[2].length, 1);
  assert.equal(s.lastTrick.kind, "draw");
  assert.deepEqual(options(s).map((o) => o.card), s.hands[1]);
  const view = publicMatch(s, 0);
  assert.ok(!JSON.stringify(view).includes('"4D"') && !JSON.stringify(view).includes('"JS"'));
  assert.deepEqual(view.actions, []);
});

test("when both duelists play their last card the lower one escapes", () => {
  for (const first of ["3H", "AH"]) {
    const s = createMatch("pabi", seats(3));
    s.opening = false;
    s.turn = 0;
    s.hands = [[first], ["5H"], []];
    s.out = [2];
    move(s, "card:" + first);
    move(s, "card:5H");
    const loser = first === "AH" ? 0 : 1;
    assert.ok(s.over);
    assert.deepEqual(s.result.winners, [2, 1 - loser]);
    assert.equal(s.hands[loser].length, 2);
  }
});
