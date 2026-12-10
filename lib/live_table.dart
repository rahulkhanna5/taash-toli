import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'games.dart';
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
  Timer? timer;
  bool busy = false, polling = false, canLeave = false, asking = false;
  String? error;
  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    timer?.cancel();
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
      timer = Timer.periodic(const Duration(milliseconds: 800), (_) => _poll());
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
        room = value;
        error = null;
      });
  }

  void _problem(RoomError e) {
    if (!mounted) return;
    if (e.status == 403 || e.status == 404) {
      timer?.cancel();
      seat?.forget();
      setState(() {
        room = null;
        seat = null;
        error = e.message;
      });
    } else if (e.message != error)
      setState(() => error = e.message);
  }

  Future<void> _poll() async {
    final current = seat;
    if (polling || busy || current == null || !mounted) return;
    polling = true;
    try {
      _accept(await RoomApi.read(current));
    } on RoomError catch (e) {
      _problem(e);
    } finally {
      polling = false;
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
    timer?.cancel();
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
          title: const Brand(small: true),
          actions: [
            if (r != null)
              TextButton.icon(
                onPressed: _rules,
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('Rules'),
              ),
          ],
        ),
        body: SafeArea(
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
                              LobbyButton('Try again', Icons.refresh, _connect),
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
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (error != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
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
                              r['solo'] == true
                                  ? 'Solo table · Computer opponents'
                                  : 'Private room ' + r['code'],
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
    );
  }

  List<Widget> _waiting(Json r) {
    final members = objects(r['members']),
        team = r['team'] == true,
        me = r['seat'] as int;
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 125,
          child: Image.asset(
            games.firstWhere((g) => g.slug == r['game']).cover,
            fit: BoxFit.cover,
          ),
        ),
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
      const Divider(height: 28),
      Text('Seats', style: display(24)),
      for (final i in (team ? List<int>.generate(r['capacity'], (i) => i) : members.map((p) => p['seat'] as int)))
        Builder(
          builder: (c) {
            final m = members.where((p) => p['seat'] == i).firstOrNull;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: i.isEven
                    ? const Color(0xfff4dca9)
                    : const Color(0xffe4d2e0),
                child: Icon(
                  m == null ? Icons.event_seat_outlined : Icons.person_outline,
                  color: plum,
                ),
              ),
              title: Text(
                m == null ? 'Open seat' : m['name'] + (me == i ? ' (you)' : ''),
              ),
              subtitle: team
                  ? Text(i.isEven ? 'Gold team' : 'Plum team')
                  : null,
              trailing: m == null
                  ? TextButton(
                      onPressed: busy ? null : () => _send('sit', {'seat': i}),
                      child: const Text('Sit here'),
                    )
                  : m['host'] == true
                  ? const Text('Host')
                  : null,
            );
          },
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
    final board = objects(m['table']), revealed = objects(m['revealed']);
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, p) in players.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: !over && i == turn ? plum : Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: line),
              ),
              child: Text(
                [
                  p['name'] + (i == me ? ' (you)' : ''),
                  if (p['team'] != null) p['team'],
                  p['count'].toString() + ' cards',
                  if (p['status'] != '') p['status'],
                ].join(' · '),
                style: TextStyle(
                  color: !over && i == turn ? paper : ink,
                  fontSize: 14,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(
          color: plum,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              over
                  ? m['result']['title']
                  : turn == me
                  ? 'Your turn'
                  : players[turn]['name'] + '’s turn',
              style: display(28, color: paper),
            ),
            const SizedBox(height: 7),
            Text(
              over ? m['result']['details'] : m['prompt'],
              style: const TextStyle(color: paper, fontSize: 16, height: 1.4),
            ),
            if (m['info'] != '')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  m['info'],
                  style: const TextStyle(
                    color: saffron,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            if (board.isNotEmpty || revealed.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in [...board, ...revealed])
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlayingCard(item['card'], small: true),
                        const SizedBox(height: 3),
                        Text(
                          item['label'],
                          style: const TextStyle(color: paper, fontSize: 12),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      if (!over) ...[
        const SizedBox(height: 20),
        Text('Your hand', style: display(25)),
        const SizedBox(height: 8),
        if (m['blind'] == true)
          const Text(
            'Your three cards are face down. You can play blind or look on your turn.',
          )
        else if (cards.isEmpty)
          const Text('You have played all your cards.')
        else
          Wrap(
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
