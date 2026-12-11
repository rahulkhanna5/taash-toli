import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design.dart';
import 'games.dart';
import 'live_table.dart';
import 'room_api.dart';

Future<T?> _panel<T>(
  BuildContext context,
  String title,
  Widget Function(BuildContext) content,
) => showDialog<T>(
  context: context,
  barrierColor: const Color(0x8830222f),
  builder: (c) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    constraints: const BoxConstraints(maxWidth: 460),
    backgroundColor: paper,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: display(30)),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(c),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          content(c),
        ],
      ),
    ),
  ),
);
Widget _body(String s) =>
    Text(s, style: const TextStyle(fontSize: 16, height: 1.5, color: muted));
Future<void> showGuide(BuildContext context) async {
  await _panel<void>(
    context,
    'How to play',
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _body(
          'Pick a game and choose Play solo to sit down with computer players. When it is your turn, tap a card or use the buttons above your hand.',
        ),
        const SizedBox(height: 14),
        _body(
          'To play with friends, create a room and send its code or link. The host deals when everyone is seated. In team games, choose opposite seats to play as partners.',
        ),
        const SizedBox(height: 14),
        _body(
          'Each table plays for points. Open Rules at the table for that game’s house rules.',
        ),
        const SizedBox(height: 20),
        LobbyButton(
          'Back to lobby',
          Icons.style_outlined,
          () => Navigator.pop(c),
        ),
      ],
    ),
  );
}

Future<void> showGame(BuildContext context, CardGame game) async {
  final action = await _panel<String>(
    context,
    game.name,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            game.cover,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          game.players +
              ' players  ·  ' +
              (game.team ? 'Team game' : 'Individual game'),
          style: const TextStyle(color: berry, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        _body(game.objective),
        const SizedBox(height: 10),
        _body(game.firstMove),
        if (MediaQuery.orientationOf(context) == Orientation.portrait)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(Icons.screen_rotation, size: 17),
                SizedBox(width: 6),
                Flexible(child: Text('Turn your phone sideways to play.')),
              ],
            ),
          ),
        const SizedBox(height: 20),
        LobbyButton(
          'Play solo',
          Icons.person_outline,
          () => Navigator.pop(c, 'solo'),
        ),
        const SizedBox(height: 8),
        LobbyButton(
          'Create a room',
          Icons.group_outlined,
          () => Navigator.pop(c, 'room'),
          fill: Colors.white,
          foreground: ink,
          border: line,
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (action == 'solo')
    openTable(context, () => RoomApi.create(game.slug, solo: true));
  if (action == 'room') openTable(context, () => RoomApi.create(game.slug));
}

Future<void> showRoomSetup(BuildContext context) async {
  var selected = games.first;
  final chosen = await _panel<CardGame>(
    context,
    'Create a room',
    (c) => StatefulBuilder(
      builder: (c, update) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _body('Choose a game, then invite friends with a room code.'),
          const SizedBox(height: 18),
          DropdownButtonFormField<CardGame>(
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Game'),
            items: [
              for (final g in games)
                DropdownMenuItem(value: g, child: Text(g.name)),
            ],
            onChanged: (v) {
              if (v != null) update(() => selected = v);
            },
          ),
          const SizedBox(height: 18),
          LobbyButton(
            'Create room',
            Icons.group_add_outlined,
            () => Navigator.pop(c, selected),
          ),
        ],
      ),
    ),
  );
  if (chosen != null && context.mounted)
    openTable(context, () => RoomApi.create(chosen.slug));
}

Future<void> showJoinRoom(BuildContext context, {String initial = ''}) async {
  var code = initial;
  String? error;
  final chosen = await _panel<String>(
    context,
    'Join a room',
    (c) => StatefulBuilder(
      builder: (c, update) {
        void join() {
          final id = code.trim().toUpperCase();
          if (!RegExp(r'^[A-Z]{6}$').hasMatch(id)) {
            update(() => error = 'Enter the six letters of the room code.');
            return;
          }
          Navigator.pop(c, id);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _body('Enter the six-letter code your host shared.'),
            const SizedBox(height: 18),
            TextFormField(
              initialValue: initial,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (v) {
                code = v;
                if (error != null) update(() => error = null);
              },
              onFieldSubmitted: (_) => join(),
              decoration: InputDecoration(
                labelText: 'Room code',
                hintText: 'ABCDEF',
                errorText: error,
              ),
            ),
            const SizedBox(height: 18),
            LobbyButton('Join room', Icons.meeting_room_outlined, join),
          ],
        );
      },
    ),
  );
  if (chosen != null && context.mounted)
    openTable(context, () => RoomApi.join(chosen));
}
