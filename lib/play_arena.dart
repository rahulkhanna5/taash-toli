import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'card_table.dart';
import 'playing_card.dart';
import 'room_api.dart';

class PlayArena extends StatefulWidget {
  final Json room;
  final bool busy, musicOn, hasMusic;
  final String? error;
  final VoidCallback leave, rules, toggleMusic;
  final ValueChanged<String> copy, move;
  final ValueChanged<int> sit;
  final VoidCallback start, again;
  const PlayArena({
    super.key,
    required this.room,
    required this.busy,
    required this.error,
    required this.musicOn,
    required this.hasMusic,
    required this.leave,
    required this.rules,
    required this.toggleMusic,
    required this.copy,
    required this.move,
    required this.sit,
    required this.start,
    required this.again,
  });
  @override
  State<PlayArena> createState() => _PlayArenaState();
}

class _PlayArenaState extends State<PlayArena> {
  bool byRank = false;
  void details(Json m) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Table activity'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m['over'] == true) Text(m['result']['details']),
              if (objects(m['revealed']).isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final card in objects(m['revealed']))
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayingCard(card['card'], small: true),
                          Text(
                            card['label'],
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                  ],
                ),
              for (final p in objects(m['players']))
                Text(
                  [
                    p['name'],
                    if (p['team'] != null) p['team'],
                    if (p['status'] != '') p['status'],
                  ].join(' · '),
                ),
              for (final line in (m['log'] as List).reversed)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(line),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Back to table'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.room, m = r['match'] as Json?, me = r['seat'] as int;
    final over = m?['over'] == true,
        won = (m?['result']?['winners'] as List?)?.contains(me) == true;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 510, h = box.maxHeight;
        final musicLabel = widget.musicOn
            ? 'Mute table music'
            : 'Play table music';
        return ColoredBox(
          color: tableInk,
          child: Column(
            children: [
              Container(
                height: compact ? 44 : 58,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: const BoxDecoration(
                  color: Color(0xff142f3c),
                  border: Border(bottom: BorderSide(color: Color(0xff42636c))),
                ),
                child: Row(
                  children: [
                    _IconControl(
                      'Back to lobby',
                      Icons.arrow_back_rounded,
                      widget.leave,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Semantics(
                              header: true,
                              headingLevel: 1,
                              child: Text(
                                r['title'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: compact ? 20 : 27,
                                  letterSpacing: -.6,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (r['deal'] > 0) _Tag('Deal ${r['deal']}'),
                        ],
                      ),
                    ),
                    if (r['solo'] != true)
                      TextButton(
                        onPressed: () => widget.copy(r['code']),
                        child: Text(
                          r['code'],
                          style: const TextStyle(
                            color: tableGold,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    if (widget.hasMusic)
                      _IconControl(
                        musicLabel,
                        widget.musicOn ? Icons.music_note : Icons.music_off,
                        widget.toggleMusic,
                      ),
                    _IconControl(
                      'Rules',
                      Icons.menu_book_rounded,
                      widget.rules,
                    ),
                    if (m != null)
                      _IconControl(
                        'Table activity',
                        Icons.format_list_bulleted_rounded,
                        () => details(m),
                      ),
                  ],
                ),
              ),
              if (widget.error != null)
                Material(
                  color: const Color(0xffffdeb0),
                  child: Text(
                    widget.error!,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: tableInk, fontSize: 13),
                  ),
                ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const RepaintBoundary(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xffa66f4f),
                          image: DecorationImage(
                            image: AssetImage('assets/arena/veranda.jpg'),
                            fit: BoxFit.cover,
                            alignment: Alignment(0, .15),
                            filterQuality: FilterQuality.low,
                          ),
                        ),
                      ),
                    ),
                    CardTable(
                      r,
                      dockLocal: m != null && !over,
                      onSit: m == null && r['team'] == true && !widget.busy
                          ? widget.sit
                          : null,
                    ),
                  ],
                ),
              ),
              if (m == null)
                _waiting(r, compact)
              else if (over)
                _result(r, m, won)
              else ...[
                _moves(r, m),
                _Hand(
                  m: m,
                  me: me,
                  byRank: byRank,
                  deadline: m['turn'] == me ? r['localDeadline'] : null,
                  durationMs: r['turnDurationMs'] ?? 20000,
                  onSort: () => setState(() => byRank = !byRank),
                  onMove: widget.move,
                  height: (h * (compact ? .24 : .195))
                      .clamp(74.0, 154.0)
                      .toDouble(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _waiting(Json r, bool compact) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 4 : 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invite your toli',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  r['team'] == true
                      ? 'Tap an open seat. Partners sit opposite.'
                      : 'Share the room code to bring friends to the table.',
                  maxLines: 2,
                  style: const TextStyle(
                    color: Color(0xffc5d9db),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          _IconControl(
            'Copy room code',
            Icons.copy_rounded,
            () => widget.copy(r['code']),
          ),
          _IconControl(
            'Copy invite link',
            Icons.link_rounded,
            () =>
                widget.copy(Uri.base.resolve('/?room=${r['code']}').toString()),
          ),
          const SizedBox(width: 8),
          if (r['host'] == true)
            _MoveButton('Deal cards', widget.start, primary: true)
          else
            const _Tag('Waiting for host'),
        ],
      ),
    );
  }

  Widget _result(Json r, Json m, bool won) {
    return Container(
      color: const Color(0xff17474b),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      child: Row(
        children: [
          Icon(won ? Icons.emoji_events_rounded : Icons.flag, color: tableGold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  won ? 'You won!' : m['result']['title'],
                  maxLines: 2,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                  ),
                ),
                Text(
                  [
                    if (won) m['result']['title'],
                    m['result']['details'],
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xffdcebe6),
                    fontSize: 12,
                  ),
                ),
                if (r['host'] != true)
                  const Text(
                    'The host can deal another round.',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
              ],
            ),
          ),
          _IconControl('Deal details', Icons.info_outline, () => details(m)),
          if (r['host'] == true)
            _MoveButton('Deal again', widget.again, primary: true),
        ],
      ),
    );
  }

  Widget _moves(Json r, Json m) {
    final mine = m['turn'] == r['seat'], players = objects(m['players']);
    final folded = players[r['seat']]['playState'] == 'Folded';
    final guidance = folded
        ? 'You folded. All hands will be shown when this deal ends.'
        : m['prompt'] as String;
    final choices = objects(m['actions'])
        .where((a) => a['card'] == null)
        .toList();
    final pass = choices.indexWhere((a) => a['id'] == 'pass');
    if (choices.length > 5 && pass > 0)
      choices.insert(0, choices.removeAt(pass));
    return Container(
      height: 47,
      color: const Color(0xff21454b),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: mine ? tableGold : const Color(0xff82c7c0),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              flex: choices.isEmpty ? 10 : 3,
              fit: FlexFit.tight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mine ? 'Your turn' : "${players[m['turn']]['name']}’s turn",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: mine ? tableGold : Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  Tooltip(
                    message: guidance,
                    child: Text(
                      guidance,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xffe0ece6),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (choices.isNotEmpty)
              Flexible(
                flex: 7,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (i, a) in choices.indexed)
                          Padding(
                            padding: const EdgeInsets.only(left: 5),
                            child: _MoveButton(
                              a['label'],
                              () => widget.move(a['id']),
                              primary: i == 0,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hand extends StatelessWidget {
  final Json m;
  final int me;
  final double height;
  final bool byRank;
  final int? deadline;
  final int durationMs;
  final VoidCallback onSort;
  final ValueChanged<String> onMove;
  const _Hand({
    required this.m,
    required this.me,
    required this.height,
    required this.byRank,
    required this.deadline,
    required this.durationMs,
    required this.onSort,
    required this.onMove,
  });
  @override
  Widget build(BuildContext context) {
    final cards = (m['hand'] as List).cast<String>().toList();
    const suits = 'SHDCJ', ranks = '23456789TJQKAX';
    int order(String c) => byRank
        ? ranks.indexOf(c[0]) * 8 + suits.indexOf(c[1])
        : suits.indexOf(c[1]) * 16 + ranks.indexOf(c[0]);
    cards.sort((a, b) => order(a).compareTo(order(b)));
    final playable = {
      for (final a in objects(m['actions']))
        if (a['card'] != null) a['card']: a['id'] as String,
    };
    final blind = m['blind'] == true;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: height > 105 ? 92 : 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SeatPortrait(
                  index: me,
                  size: (height * .45).clamp(30, 53).toDouble(),
                  highlight: m['turn'] == me,
                  deadline: deadline,
                  durationMs: durationMs,
                ),
                const SizedBox(height: 3),
                const Text(
                  'Your hand',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final ch = height - 7, cw = ch * .74;
                if (blind)
                  return Semantics(
                    label: 'Three face-down cards',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: CardBack(width: cw, height: ch),
                          ),
                      ],
                    ),
                  );
                if (cards.isEmpty)
                  return const Center(
                    child: Text(
                      'You have played all your cards.',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                final step = cards.length < 2
                    ? cw
                    : ((box.maxWidth - cw) / (cards.length - 1))
                          .clamp(math.min(44, cw), cw + 3)
                          .toDouble();
                final width = cw + step * (cards.length - 1);
                return Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: Stack(
                        children: [
                          for (final (i, card) in cards.indexed)
                            Positioned(
                              left: step * i,
                              top: playable.containsKey(card) ? 1 : 5,
                              width: cw,
                              height: ch,
                              child: IgnorePointer(
                                child: ExcludeSemantics(
                                  child: FittedBox(
                                    child: PlayingCard(
                                      card,
                                      dim:
                                          playable.isNotEmpty &&
                                          !playable.containsKey(card),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          for (final (i, card) in cards.indexed)
                            Positioned(
                              left: step * i,
                              top: 0,
                              bottom: 0,
                              width: i == cards.length - 1 ? cw : step,
                              child: Semantics(
                                label: PlayingCard.name(card),
                                button: playable.containsKey(card),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    onTap: playable[card] == null
                                        ? null
                                        : () => onMove(playable[card]!),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (!blind && cards.length > 1)
            _IconControl(
              byRank ? 'Sort by suit' : 'Sort by rank',
              Icons.sort_rounded,
              onSort,
            ),
          const SizedBox(width: 5),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xff2c4c59),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xffe9f1e9),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );
}

class _IconControl extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _IconControl(this.label, this.icon, this.onTap);
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: IconButton(
      onPressed: onTap,
      icon: Icon(
        icon,
        semanticLabel: label,
        color: const Color(0xfff4efdf),
        size: 21,
      ),
    ),
  );
}

class _MoveButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;
  const _MoveButton(this.label, this.onTap, {this.primary = false});
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      foregroundColor: primary ? tableInk : Colors.white,
      backgroundColor: primary ? tableGold : const Color(0xff146b89),
      minimumSize: const Size(52, 40),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: primary ? const Color(0xffffe7a4) : const Color(0xff55a6bc),
        ),
      ),
    ),
    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w900)),
  );
}
