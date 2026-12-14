import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import 'game_sound.dart';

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
  barrierColor: const Color(0xb0192446),
  builder: (c) {
    final short = MediaQuery.sizeOf(c).height < 520;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: short ? 8 : 20,
      ),
      constraints: BoxConstraints(maxWidth: short ? 660 : 460),
      backgroundColor: paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: Color(0xffe4bb64), width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xff223b66), Color(0xff3e315d)],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 3, 5, 3),
              child: Row(
                children: [
                  const Icon(
                    Icons.style_rounded,
                    color: Color(0xffffd579),
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: withClick(() => Navigator.pop(c)),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(short ? 12 : 20),
              child: content(c),
            ),
          ),
        ],
      ),
    );
  },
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
          'Pick a game and choose Play solo to sit down with computer players. When it is your turn, drag a highlighted card onto the felt, tap it, or choose a move above your hand.',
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
  final action = await _panel<String>(context, game.name, (c) {
    final short =
        MediaQuery.sizeOf(c).height < 520 && MediaQuery.sizeOf(c).width > 530;
    final cover = ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: AspectRatio(
        aspectRatio: short ? 1.32 : 2.55,
        child: Image.asset(
          game.cover,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
    );
    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${game.players} players  ·  ${game.team ? 'Team game' : 'Individual game'}',
          style: const TextStyle(color: berry, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        _body(game.objective),
        if (!short) ...[const SizedBox(height: 8), _body(game.firstMove)],
        if (MediaQuery.orientationOf(c) == Orientation.portrait)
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
        const SizedBox(height: 12),
        if (game.slug == 'pabi') ...[
          LobbyButton(
            'Quick match', Icons.groups_rounded, () => Navigator.pop(c, 'quick'),
            tight: short, fill: const Color(0xff235a49), foreground: Colors.white,
          ),
          const SizedBox(height: 6),
        ],
        LobbyButton(
          'Play solo',
          Icons.play_arrow_rounded,
          () => Navigator.pop(c, 'solo'),
          tight: short,
          fill: const Color(0xffffce69),
          foreground: const Color(0xff332449),
        ),
        const SizedBox(height: 6),
        LobbyButton(
          'Create a room',
          Icons.group_outlined,
          () => Navigator.pop(c, 'room'),
          tight: short,
          fill: Colors.white,
          foreground: ink,
          border: line,
        ),
      ],
    );
    if (short)
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: 4, child: cover),
          const SizedBox(width: 16),
          Expanded(flex: 6, child: choices),
        ],
      );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [cover, const SizedBox(height: 12), choices],
    );
  });
  if (!context.mounted) return;
  if (action == 'quick') openTable(context, RoomApi.quickThulla);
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
