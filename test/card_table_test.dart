import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taash_toli/card_table.dart';
import 'package:taash_toli/playing_card.dart';

void main() {
  testWidgets(
    'nine seats fit a small phone and the viewer sits below the dealer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final players = List.generate(
        9,
        (i) => {'name': 'Player $i', 'count': 2, 'status': ''},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CardTable({
              'capacity': 9,
              'deal': 1,
              'seat': 3,
              'members': [],
              'game': 'poker',
              'team': false,
              'match': {
                'players': players,
                'turn': 0,
                'dealer': 7,
                'over': false,
                'phase': 'Flop',
                'info': 'Pot: 8 points',
                'table': [
                  for (final c in ['KH', '8D', '2C'])
                    {'card': c, 'label': 'Community'},
                ],
              },
            }),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('FLOP'), findsOneWidget);
      final own = tester.getCenter(find.text('You · Player'));
      final other = tester.getCenter(find.text('Player 7'));
      expect(own.dy, greaterThan(other.dy));
      expect(own.dx, closeTo(160, 5));
      for (var i = 0; i < 9; i++) {
        final bounds = tester.getRect(
          find.text(i == 3 ? 'You · Player' : 'Player $i'),
        );
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(320));
      }
    },
  );

  testWidgets('the four ranks stay exposed on a short landscape table', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(667, 168);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const cards = ['2H', '4H', '6H', '8H'];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardTable({
            'seat': 1,
            'deal': 1,
            'game': 'court-piece',
            'team': true,
            'members': [],
            'match': {
              'players': List.generate(
                4,
                (i) => {'name': 'Player $i', 'count': 12, 'status': ''},
              ),
              'dealer': 0,
              'turn': 1,
              'over': false,
              'phase': 'play',
              'info': 'Trump: spades',
              'table': [
                for (var i = 0; i < 4; i++)
                  {'card': cards[i], 'seat': i, 'label': 'Player $i'},
              ],
            },
          }, dockLocal: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text('PLAY')).top,
      greaterThan(tester.getRect(find.text('Player 3')).bottom),
    );
    for (final card in cards) {
      final rank = tester.getCenter(find.text(card[0]));
      for (final other in cards.where((c) => c != card)) {
        final bounds = tester.getRect(
          find.byWidgetPredicate((w) => w is PlayingCard && w.card == other),
        );
        expect(
          bounds.contains(rank),
          isFalse,
          reason: '$other covers the rank of $card',
        );
      }
    }
  });

  testWidgets(
    'a folded player sees the timed opponent and the complete reveal',
    (tester) async {
      final room = <String, dynamic>{
        'seat': 0,
        'capacity': 3,
        'deal': 1,
        'game': 'teen-patti',
        'members': [],
        'turnDurationMs': 20000,
        'localDeadline': DateTime.now().millisecondsSinceEpoch + 18000,
        'match': <String, dynamic>{
          'over': false,
          'phase': 'Teen Patti',
          'turn': 1,
          'dealer': 2,
          'table': [],
          'players': [
            for (final (name, state) in [
              ('Mango', 'Folded'),
              ('Peacock', 'Seen'),
              ('Tiger', 'Blind'),
            ])
              {'name': name, 'status': '', 'count': 3, 'playState': state},
          ],
        },
      };
      Widget table() => MaterialApp(home: Scaffold(body: CardTable(room)));
      await tester.pumpWidget(table());
      expect(find.text('Folded'), findsOneWidget);
      expect(find.text('Seen'), findsOneWidget);
      expect(find.text('Blind'), findsOneWidget);
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value, inInclusiveRange(.75, .91));
      expect(find.byType(PlayingCard), findsNothing);
      final match = room['match'] as Map<String, dynamic>;
      match.addAll({
        'over': true,
        'handCaption': 'Final hands',
        'result': {
          'winners': [2],
        },
        'finalHands': [
          ['AH', 'KS', '7C'],
          ['4S', '5S', '6S'],
          ['9D', '9H', '9S'],
        ],
      });
      await tester.pumpWidget(table());
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Winner'), findsOneWidget);
      expect(find.text('Folded'), findsOneWidget);
      expect(find.byType(PlayingCard), findsNWidgets(9));
      expect(find.bySemanticsLabel('A of hearts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a partner can take an open seat directly at the felt', (
    tester,
  ) async {
    int? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardTable({
            'capacity': 4,
            'deal': 0,
            'seat': 0,
            'members': [
              {'seat': 0, 'name': 'Mango'},
            ],
            'team': true,
            'game': 'court-piece',
          }, onSit: (i) => chosen = i),
        ),
      ),
    );
    await tester.tap(find.text('Open seat').at(1));
    expect(chosen, 2);
  });
}
