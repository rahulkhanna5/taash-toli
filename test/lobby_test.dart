import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:taash_toli/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final entry in {
      'DM Sans': ['sans.ttf', 'sans-bold.ttf'],
      'DM Serif Text': ['serif.ttf', 'serif-italic.ttf'],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final file in entry.value) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });

  Future<void> openLobby(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const TaashToli());
    await tester.pumpAndSettle();
  }

  testWidgets('Phone finds a regional alias and offers playable modes', (
    tester,
  ) async {
    await openLobby(tester, const Size(375, 812));
    await tester.tap(find.text('Explore games'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bhabhi');
    await tester.pumpAndSettle();
    expect(find.text('Thulla'), findsOneWidget);
    expect(find.text('Poker'), findsNothing);
    await tester.tap(find.text('Thulla'));
    await tester.pumpAndSettle();
    expect(find.text('Quick match'), findsOneWidget);
    expect(find.text('Play solo'), findsOneWidget);
    expect(find.text('Create a room'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Team filter shows partner games and can be cleared', (
    tester,
  ) async {
    await openLobby(tester, const Size(1280, 900));
    await tester.tap(find.text('Team games'));
    await tester.pumpAndSettle();
    expect(find.text('Dehla Pakad'), findsOneWidget);
    expect(find.text('Teen Patti'), findsNothing);
    await tester.enterText(find.byType(TextField), 'unknown game');
    await tester.pumpAndSettle();
    expect(find.text('No games found'), findsOneWidget);
    await tester.tap(find.text('Clear search and filters'));
    await tester.pumpAndSettle();
    expect(find.text('Teen Patti'), findsOneWidget);
    expect(find.text('Teen Do Panch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Room setup offers all games and validates a short invite', (
    tester,
  ) async {
    await openLobby(tester, const Size(390, 844));
    await tester.tap(find.text('Create a room'));
    await tester.pumpAndSettle();
    expect(find.text('Create room'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join a room'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join room'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter the six letters'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
