import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taash_toli/live_table.dart';
import 'package:taash_toli/room_api.dart';
import 'package:taash_toli/table_celebration.dart';

void main() {
  for (final (name, winners, reduced, restored, showsBurst) in [
    ('a local win', [0], false, false, true),
    ('a loss', [1], false, false, false),
    ('a draw', <int>[], false, false, false),
    ('a win with reduced motion', [0], true, false, false),
    ('refreshing a finished win', [0], false, true, false),
  ]) {
    testWidgets(name, (tester) async {
      Json snapshot(bool over) => {
        'code': 'ABCDEF',
        'game': 'poker',
        'title': 'Poker',
        'rules': 'House rules',
        'revision': over ? 2 : 1,
        'deal': 1,
        'seat': 0,
        'host': true,
        'solo': true,
        'capacity': 9,
        'team': false,
        'members': [],
        'match': {
          'dealer': 1,
          'over': over,
          'phase': 'Flop',
          'prompt': 'Choose a move.',
          'info': '',
          'turn': 0,
          'players': [
            for (final name in ['Mango', 'Peacock'])
              {'name': name, 'count': 2, 'status': ''},
          ],
          'actions': [],
          'hand': ['AS', 'KH'],
          'table': [],
          'revealed': [],
          'log': [],
          if (over)
            'result': {
              'title': 'Deal complete',
              'details': 'Final score',
              'winners': winners,
            },
        },
      };
      final first = Completer<http.Response>(),
          next = Completer<http.Response>();
      var reads = 0;
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: LiveTable(
                connect: () async => TableConnection(
                  const Seat('ABCDEF', 'seat'),
                  snapshot(restored),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        first.complete(http.Response(jsonEncode(snapshot(true)), 200));
        await tester.pump();
        expect(
          find.byType(TableCelebration),
          showsBurst ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('You won!'),
          winners.contains(0) ? findsOneWidget : findsNothing,
        );
        await tester.pumpWidget(const SizedBox());
        next.complete(http.Response('{}', 200));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) => reads++ == 0 ? first.future : next.future));
    });
  }
}
