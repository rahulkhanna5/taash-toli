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
  testWidgets(
    'a live update enables the next move before the previous POST returns',
    (tester) async {
      Json room(int rev) => {
        'code': 'ABCDEF',
        'game': 'teen-patti',
        'title': 'Teen Patti',
        'revision': rev,
        'deal': 1,
        'seat': 0,
        'host': true,
        'solo': false,
        'members': [],
        'team': false,
        'capacity': 3,
        'match': {
          'dealer': 2,
          'over': false,
          'phase': 'Teen Patti',
          'prompt': 'Choose a move.',
          'info': '',
          'turn': rev == 3 ? 1 : 0,
          'log': [],
          'table': [],
          'players': [
            for (var i = 0; i < 3; ++i)
              {'name': 'Player $i', 'count': 3, 'status': ''},
          ],
          'actions': rev == 1
              ? [
                  {'id': 'look', 'label': 'Look at cards'},
                ]
              : rev == 2
              ? [
                  {'id': 'fold', 'label': 'Fold'},
                ]
              : [],
          'blind': rev == 1,
          'hand': rev == 1 ? [] : ['AH', 'KH', 'QH'],
        },
      };
      final updates = Completer<http.Response>(),
          latePost = Completer<http.Response>(),
          idle = Completer<http.Response>();
      final moves = <String>[];
      http.Response response(int rev) =>
          http.Response(jsonEncode(room(rev)), 200);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: LiveTable(
                connect: () async =>
                    TableConnection(const Seat('ABCDEF', 'token'), room(1)),
              ),
            ),
          );
          await tester.pump();
          await tester.tap(find.text('Look at cards'));
          await tester.pump();
          updates.complete(response(2));
          await tester.pump();
          await tester.tap(find.text('Fold'));
          await tester.pump();
          expect(moves, ['look', 'fold']);
          latePost.complete(response(2));
          await tester.pump();
          expect(find.text('Fold'), findsNothing);
          await tester.pumpWidget(const SizedBox());
          idle.complete(response(3));
          await tester.pump();
        },
        () => MockClient((request) {
          if (request.method == 'GET') {
            return request.url.queryParameters['after'] == '1'
                ? updates.future
                : idle.future;
          }
          final action = jsonDecode(request.body)['action'] as String;
          moves.add(action);
          return action == 'look' ? latePost.future : Future.value(response(3));
        }),
      );
    },
  );
}
