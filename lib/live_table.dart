import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'card_table.dart';
import 'table_celebration.dart';
import 'table_music.dart';
import 'room_api.dart';
import 'playing_card.dart';

void openTable(
  BuildContext context,
  Future<TableConnection> Function() connect, {
  Seat? restoring,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LiveTable(connect: connect, restoring: restoring),
    ),
  );
}

class LiveTable extends StatefulWidget {
  final Future<TableConnection> Function() connect;
  final Seat? restoring;
  const LiveTable({super.key, required this.connect, this.restoring});
  @override
  State<LiveTable> createState() => _LiveTableState();
}

class _LiveTableState extends State<LiveTable> {
  Seat? seat;
  Json? room;
  late final TableMusic music = TableMusic()..addListener(_musicChanged);
  int? celebratingDeal;
  void _musicChanged() {
    if (mounted) setState(() {});
  }

  bool busy = false, canLeave = false, asking = false;
  String? error;
  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    music.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.connect();
      if (!mounted) {
        return;
      }
      result.seat.save();
      seat = result.seat;
      room = result.room;
      music.start();
      unawaited(_listen(result.seat));
    } on RoomError catch (e) {
      if (e.status == 403 || e.status == 404) widget.restoring?.forget();
      error = e.message;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _accept(Json value) {
    if (!mounted || room == null || value['revision'] < room!['revision'])
      return;
    if (value['revision'] != room!['revision'] || error != null)
      setState(() {
        final match = value['match'];
        if (match?['over'] == true &&
            room?['match']?['over'] != true &&
            (match['result']?['winners'] as List?)?.contains(value['seat']) ==
                true) {
          celebratingDeal = value['deal'];
        } else if (match?['over'] != true) {
          celebratingDeal = null;
        }
        room = value;
        error = null;
      });
  }

  void _problem(RoomError e) {
    if (!mounted) return;
    if (e.status == 403 || e.status == 404) {
      music.stop();
      seat?.forget();
      setState(() {
        room = null;
        seat = null;
        error = e.message;
      });
    } else if (e.message != error)
      setState(() => error = e.message);
  }

  Future<void> _listen(Seat current) async {
    while (mounted && seat == current && room != null && !canLeave) {
      final revision = room!['revision'] as int;
      try {
        final next = await RoomApi.watch(current, revision);
        if (!mounted || seat != current || canLeave) return;
        _accept(next);
        // Older servers return immediately. Keep their fallback polling paced.
        if (next['revision'] == revision)
          await Future<void>.delayed(const Duration(milliseconds: 320));
      } on RoomError catch (e) {
        if (!mounted || seat != current || canLeave) return;
        _problem(e);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  Future<void> _send(String command, [Json data = const {}]) async {
    if (busy || room == null || seat == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      _accept(await RoomApi.send(seat!, command, room!['revision'], data));
    } on RoomError catch (e) {
      _problem(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _exit() async {
    if (asking || busy) return;
    final s = seat, r = room;
    if (s != null && r != null && r['match']?['over'] != true) {
      asking = true;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Leave the table?'),
          content: Text(
            r['solo'] == true ? 'This solo deal will end.' : 'A computer player will cover your seat if the deal is in progress.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Leave table'),
            ),
          ],
        ),
      );
      asking = false;
      if (ok != true || !mounted) return;
    }
    if (s != null && r != null) {
      setState(() => busy = true);
      try {
        await RoomApi.send(s, 'leave', r['revision']);
      } on RoomError catch (e) {
        if (e.status != 404 && e.status != 403) {
          if (mounted)
            setState(() {
              error = e.message;
              busy = false;
            });
          return;
        }
      }
      s.forget();
    }
    if (!mounted) return;
    music.stop();
    setState(() => canLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Copied')));
    } catch (_) {
      if (mounted)
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Room invitation'),
            content: SelectableText(value),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Close'),
              ),
            ],
          ),
        );
    }
  }

  void _rules() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(room!['title'] + ' rules', style: display(26)),
      content: Text(room!['rules'], style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Back to table'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final r = room;
    final musicLabel = music.playing ? 'Mute table music' : 'Play table music';
    return PopScope(
      canPop: canLeave || r == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: paper,
        appBar: AppBar(
          backgroundColor: paper,
          foregroundColor: ink,
          leading: IconButton(
            tooltip: 'Back to lobby',
            onPressed: busy ? null : _exit,
            icon: const Icon(Icons.arrow_back),
          ),
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Brand(small: true),
          ),
          actions: [
            if (r != null && music.supported)
              Tooltip(
                message: musicLabel,
                excludeFromSemantics: true,
                child: IconButton(
                  onPressed: music.toggle,
                  icon: Icon(
                    music.playing ? Icons.music_note : Icons.music_off,
                    semanticLabel: musicLabel,
                  ),
                ),
              ),
            if (r != null)
              TextButton.icon(
                onPressed: _rules,
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('Rules'),
              ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: r == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: busy
                                ? [
                                    const CircularProgressIndicator(),
                                    const SizedBox(height: 16),
                                    const Text('Opening your table…'),
                                  ]
                                : [
                                    Text(
                                      error ?? 'Table closed',
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 16),
                                    LobbyButton(
                                      'Try again',
                                      Icons.refresh,
                                      _connect,
                                    ),
                                    TextButton(
                                      onPressed: _exit,
                                      child: const Text('Back to lobby'),
                                    ),
                                  ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1000),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                12,
                                18,
                                36,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: Text(
                                        error!,
                                        style: const TextStyle(color: berry),
                                      ),
                                    ),
                                  Semantics(
                                    header: true,
                                    headingLevel: 1,
                                    child: Text(r['title'], style: display(38)),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    [
                                      if (r['solo'] == true)
                                        'Solo table'
                                      else
                                        'Private room ' + r['code'],
                                      if (r['deal'] > 0) 'Deal ${r['deal']}',
                                    ].join('  ·  '),
                                    style: const TextStyle(color: muted),
                                  ),
                                  const SizedBox(height: 18),
                                  if (r['match'] == null)
                                    ..._waiting(r)
                                  else
                                    ..._playing(r, r['match'] as Json),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            if (r != null &&
                celebratingDeal != null &&
                celebratingDeal == r['deal'] &&
                !MediaQuery.disableAnimationsOf(context))
              Positioned.fill(
                child: TableCelebration(key: ValueKey(celebratingDeal)),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _waiting(Json r) {
    final team = r['team'] == true;
    return [
      CardTable(
        r,
        onSit: team && !busy ? (i) => _send('sit', {'seat': i}) : null,
      ),
      const SizedBox(height: 20),
      Text('Invite your toli', style: display(27)),
      const SizedBox(height: 5),
      const Text(
        'Send the code or invite link to someone using the same server.',
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SelectableText(r['code'], style: display(30)),
          IconButton(
            tooltip: 'Copy room code',
            onPressed: () => _copy(r['code']),
            icon: const Icon(Icons.copy, size: 19),
          ),
          TextButton.icon(
            onPressed: () => _copy(
              Uri.base
                  .replace(
                    path: '/',
                    queryParameters: {'room': r['code']},
                    fragment: '',
                  )
                  .toString(),
            ),
            icon: const Icon(Icons.link),
            label: const Text('Copy invite link'),
          ),
        ],
      ),
      if (team)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Tap an open seat to move. Partners sit opposite each other.',
          ),
        ),
      const SizedBox(height: 10),
      Text(
        r['host'] == true
            ? 'Open seats needed for the game will be filled by bots.'
            : 'The host will deal when everyone is ready.',
        style: const TextStyle(color: muted),
      ),
      if (r['host'] == true)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FilledButton.icon(
            onPressed: busy ? null : () => _send('start'),
            icon: const Icon(Icons.style_outlined),
            label: const Text('Deal cards'),
          ),
        ),
    ];
  }

  List<Widget> _playing(Json r, Json m) {
    final players = objects(m['players']),
        me = r['seat'] as int,
        turn = m['turn'] as int,
        over = m['over'] == true;
    final actions = objects(m['actions']);
    final cards = (m['hand'] as List).cast<String>().toList();
    cards.sort((a, b) {
      const suits = 'SHDCJ', ranks = '23456789TJQKAX';
      final cmp = suits.indexOf(a[1]).compareTo(suits.indexOf(b[1]));
      return cmp != 0
          ? cmp
          : ranks.indexOf(a[0]).compareTo(ranks.indexOf(b[0]));
    });
    final playable = {
      for (final a in actions)
        if (a['card'] != null) a['card']: a['id'],
    };
    final other = actions.where((a) => a['card'] == null);
    final won = (m['result']?['winners'] as List?)?.contains(me) == true;
    final revealed = objects(m['revealed']);
    return [
      CardTable(r),
      const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(
          color: won ? const Color(0xffffefd3) : const Color(0xffefece5),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                won
                    ? Icons.emoji_events_rounded
                    : over
                    ? Icons.flag_outlined
                    : turn == me
                    ? Icons.touch_app_outlined
                    : Icons.hourglass_empty,
                size: 23,
                color: berry,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    over
                        ? (won ? 'You won!' : m['result']['title'])
                        : turn == me
                        ? 'Your turn'
                        : players[turn]['name'] + '’s turn',
                    style: display(23),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    over
                        ? [
                            if (won) m['result']['title'],
                            m['result']['details'],
                          ].join(' · ')
                        : m['prompt'],
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (over && revealed.isNotEmpty)
        ExpansionTile(
          title: const Text('Revealed hands'),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in revealed)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlayingCard(c['card'], small: true),
                      Text(c['label'], style: const TextStyle(fontSize: 12)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      if (!over) ...[
        const SizedBox(height: 20),
        Text('Your hand', style: display(25)),
        const SizedBox(height: 8),
        if (m['blind'] == true) ...[
          const Row(
            children: [
              CardBack(),
              SizedBox(width: 5),
              CardBack(),
              SizedBox(width: 5),
              CardBack(),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Your three cards are face down. You can play blind or look on your turn.',
          ),
        ] else if (cards.isEmpty)
          const Text('You have played all your cards.')
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xfff1ede4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 7,
                children: [
                  for (final card in cards)
                    PlayingCard(
                      card,
                      onTap: !busy && playable.containsKey(card)
                          ? () => _send('move', {'action': playable[card]})
                          : null,
                      dim: playable.isNotEmpty && !playable.containsKey(card),
                    ),
                ],
              ),
            ),
          ),
        if (other.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              for (final a in other)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _send('move', {'action': a['id']}),
                  child: Text(a['label']),
                ),
            ],
          ),
        ],
        if (turn != me)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Waiting for ' + players[turn]['name'] + '…',
              style: const TextStyle(color: muted),
            ),
          ),
      ] else ...[
        const SizedBox(height: 16),
        if (r['host'] == true)
          FilledButton(
            onPressed: busy ? null : () => _send('again'),
            child: const Text('Deal again'),
          )
        else
          const Text('The host can deal another round.'),
        TextButton(onPressed: _exit, child: const Text('Back to lobby')),
      ],
      if ((m['log'] as List).isNotEmpty) ...[
        const Divider(height: 30),
        Text('Table activity', style: display(21)),
        for (final line in (m['log'] as List).reversed.take(4))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(line, style: const TextStyle(color: muted)),
          ),
      ],
    ];
  }
}
