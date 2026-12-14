import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_sound.dart';

import 'playing_card.dart';
import 'thulla_board.dart';
import 'final_hands.dart';
import 'room_api.dart';

const tableInk = Color(0xff162e37);
const tableGold = Color(0xffffcf67);
const _cream = Color(0xfffff7da);
const _gold = tableGold;

class CardTable extends StatelessWidget {
  final Json room;
  final ValueChanged<int>? onSit;
  final bool dockLocal;
  const CardTable(this.room, {super.key, this.onSit, this.dockLocal = false});
  @override
  Widget build(BuildContext context) {
    final m = room['match'] as Json?, me = room['seat'] as int;
    final players = objects(m?['players']);
    final members = {
      for (final member in objects(room['members'])) member['seat']: member,
    };
    final n = m == null ? room['capacity'] as int : players.length;
    final winners = (m?['result']?['winners'] as List?) ?? const [];
    final color = switch (room['game']) {
      'pabi' => const Color(0xff247458),
      'poker' || 'twenty-nine' => const Color(0xff365d91),
      'seep' || 'indian-rummy' => const Color(0xff277b80),
      'teen-patti' || 'teen-do-panch' => const Color(0xff795571),
      _ => const Color(0xff31815e),
    };
    if (m?['over'] == true && m?['finalHands'] is List) {
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: _Felt(color))),
          FinalHands(room: room),
        ],
      );
    }
    final showStates =
        m != null &&
        m['over'] != true &&
        players.any((p) => p['playState'] != null);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth,
            h = box.hasBoundedHeight ? box.maxHeight : 320.0;
        final short = h < 275, dense = n > 5 && w > h;
        final av = math.min(
          (short ? h * .25 : h * .19).clamp(33.0, 88.0).toDouble(),
          dense ? w / n - 8 : w * .18,
        );
        final seatW = math.min(
          dense ? w / (dockLocal ? n - 1 : n) : w * .23,
          av * 1.85,
        );
        final seatH = av + (showStates ? 32 : 17);
        final topBand = dense || n == 2 || n == 4 ? seatH + 4 : 10.0;
        final boardW = w * (n == 2 || dense ? .80 : .60);
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _Felt(color))),
            ),
            Positioned(
              top: topBand,
              bottom: dockLocal ? 4 : seatH * .85,
              width: boardW,
              child: m?['thulla'] is Json ? ThullaBoard(
                state: m!['thulla'], cards: objects(m['table']), players: players, me: me,
              ) : _Board(
                key: ValueKey(room['deal']),
                cards: objects(m?['table']),
                phase: m == null
                    ? 'Waiting for players'
                    : m['over'] == true
                    ? 'Deal complete'
                    : m['phase'],
                info: m?['info'] ?? '',
                me: me,
                seats: n,
              ),
            ),
            for (var i = 0; i < n; i++)
              if (!(dockLocal && i == me))
                Builder(
                  builder: (context) {
                    final rel = (i - me + n) % n;
                    final angle = 2 * math.pi * rel / n;
                    final x = dense && (rel != 0 || dockLocal)
                        ? (w * (rel - .5) / (n - 1))
                              .clamp(seatW / 2, w - seatW / 2)
                              .toDouble()
                        : w / 2 - math.sin(angle) * (w / 2 - seatW / 2 - 7);
                    final y = dense && rel != 0
                        ? 1.0
                        : (h - seatH) / 2 +
                              math.cos(angle) * (h - seatH - 4) / 2;
                    final person = m == null ? members[i] : players[i],
                        open = person == null;
                    final label = open ? 'Open seat' : person['name'] as String;
                    final active =
                        m != null && m['over'] != true && m['turn'] == i;
                    final sit = open && onSit != null ? () => onSit!(i) : null;
                    final details = [
                      label,
                      if (me == i) 'You',
                      if (room['team'] == true)
                        i.isEven ? 'Gold team' : 'Plum team',
                      if (m != null) ...[
                        '${person?['count']} cards',
                        if (person?['playState'] != null) person?['playState'],
                        if (person?['status'] != '') person?['status'],
                        if (m['dealer'] == i) 'Dealer',
                        if (active) 'Current turn',
                        if (winners.contains(i)) 'Winner',
                      ],
                      if (sit != null) 'Sit here',
                    ].join(' · ');
                    return Positioned(
                      left: x - seatW / 2,
                      top: y,
                      width: seatW,
                      height: seatH,
                      child: Semantics(
                        label: details,
                        button: sit != null,
                        child: Tooltip(
                          message: details,
                          excludeFromSemantics: true,
                          child: InkWell(
                            onTap: sit == null ? null : withClick(sit),
                            child: ExcludeSemantics(
                              child: Column(
                                children: [
                                  SeatPortrait(
                                    index: i,
                                    size: av,
                                    open: open,
                                    deadline: active
                                        ? room['localDeadline']
                                        : null,
                                    durationMs: room['turnDurationMs'] ?? 20000,
                                    highlight: active || winners.contains(i),
                                    count: person?['count'] as int?,
                                    dealer: m?['dealer'] == i,
                                  ),
                                  Container(
                                    height: 16,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active ? tableGold : tableInk,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        person?['status'] == 'Safe' ? '✓ ${i == me ? 'You' : label} · Safe' : i == me
                                            ? 'You · ${label.split(' ').first}'
                                            : label,
                                        style: TextStyle(
                                          color: active
                                              ? tableInk
                                              : Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (showStates)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tableInk,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        person?['playState'] ?? '',
                                        style: TextStyle(
                                          color:
                                              person?['playState'] == 'Folded'
                                              ? const Color(0xffefbfae)
                                              : const Color(0xffabebcf),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
          ],
        );
      },
    );
  }
}

class SeatPortrait extends StatelessWidget {
  final int index;
  final double size;
  final bool open, highlight, dealer;
  final int? count, deadline;
  final int durationMs;
  const SeatPortrait({
    super.key,
    required this.index,
    required this.size,
    this.open = false,
    this.highlight = false,
    this.dealer = false,
    this.count,
    this.deadline,
    this.durationMs = 20000,
  });
  @override
  Widget build(BuildContext context) {
    final side = size - 8;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: open ? const Color(0xff45665f) : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: highlight ? tableGold : const Color(0xfffff1d4),
                  width: 2,
                ),
                boxShadow: const [
                  BoxShadow(offset: Offset(0, 2), color: Color(0x880b3035)),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: ClipOval(
                  child: open
                      ? const Icon(
                          Icons.event_seat_outlined,
                          size: 18,
                          color: Colors.white,
                        )
                      : Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Positioned(
                              left: -(index % 3) * side,
                              top: -(index ~/ 3) * side,
                              width: 3 * side,
                              height: 3 * side,
                              child: Image.asset(
                                'assets/arena/players.jpg',
                                fit: BoxFit.fill,
                                excludeFromSemantics: true,
                                filterQuality: FilterQuality.low,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          if (deadline != null)
            Positioned.fill(
              child: _TurnClock(deadline: deadline!, durationMs: durationMs),
            ),
          if (count != null && deadline == null)
            Positioned(
              right: -4,
              top: -1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: tableGold,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: tableInk,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          if (dealer)
            const Positioned(
              left: -3,
              bottom: 0,
              child: CircleAvatar(
                radius: 7,
                backgroundColor: Colors.white,
                child: Text(
                  'D',
                  style: TextStyle(
                    fontSize: 9,
                    color: tableInk,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TurnClock extends StatefulWidget {
  const _TurnClock({required this.deadline, required this.durationMs});
  final int deadline, durationMs;
  @override
  State<_TurnClock> createState() => _TurnClockState();
}

class _TurnClockState extends State<_TurnClock> {
  Timer? timer;
  int get remaining => (widget.deadline - DateTime.now().millisecondsSinceEpoch)
      .clamp(0, widget.durationMs)
      .toInt();

  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void didUpdateWidget(_TurnClock old) {
    super.didUpdateWidget(old);
    if (old.deadline != widget.deadline) start();
  }

  void start() {
    timer?.cancel();
    if (remaining == 0) return;
    timer = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (remaining == 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = remaining, seconds = (ms / 1000).ceil();
    final color = seconds <= 5 ? const Color(0xffff9869) : tableGold;
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(1.5),
              child: CircularProgressIndicator(
                value: ms / widget.durationMs,
                strokeWidth: 3.2,
                color: color,
                backgroundColor: const Color(0xff284450),
                semanticsLabel: 'Turn time remaining',
                semanticsValue: '$seconds seconds',
              ),
            ),
          ),
          Positioned(
            right: -5,
            bottom: -1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tableInk,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: color),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  '${seconds}s',
                  style: TextStyle(
                    color: color,
                    height: 1.1,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Board extends StatefulWidget {
  final List<Json> cards;
  final String phase, info;
  final int me, seats;
  const _Board({
    super.key,
    required this.cards,
    required this.phase,
    required this.info,
    required this.me,
    required this.seats,
  });
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  int page = 0;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final h = box.maxHeight, w = box.maxWidth;
      final cardWidth = ((h - 38) / 1.40).clamp(32.0, 91.0).toDouble();
      final multi = widget.cards.length * (cardWidth + 5) > w;
      final columns = math.max(
        1,
        ((w - (multi ? 68 : 0)) / (cardWidth + 5)).floor(),
      );
      final pages = math.max(1, (widget.cards.length / columns).ceil());
      final p = page.clamp(0, pages - 1);
      final shown = widget.cards.skip(p * columns).take(columns).toList();
      final phase = widget.phase.replaceAll('-', ' ').toUpperCase();
      Widget tag(String text, {Color color = _cream}) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: h < 160 ? 10 : 13,
          fontWeight: FontWeight.w800,
          letterSpacing: .7,
          color: color,
        ),
      );
      Widget arrow(bool next) => SizedBox(
        width: 32,
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: next ? 'Next table cards' : 'Previous table cards',
          onPressed: (next ? p < pages - 1 : p > 0)
              ? withClick(() => setState(() => page += next ? 1 : -1))
              : null,
          icon: Icon(
            next ? Icons.chevron_right : Icons.chevron_left,
            color: _cream,
          ),
        ),
      );
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: tag(phase)),
              if (widget.info.isNotEmpty)
                Flexible(child: tag('   ·   ${widget.info}')),
            ],
          ),
          const SizedBox(height: 3),
          if (widget.cards.isNotEmpty &&
              widget.seats <= 4 &&
              widget.cards.every((c) => c['seat'] is int))
            Expanded(
              child: _Trick(
                cards: widget.cards,
                me: widget.me,
                seats: widget.seats,
              ),
            )
          else
            Flexible(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (pages > 1) arrow(false),
                  if (shown.isEmpty)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: cardWidth * 1.05,
                        height: cardWidth * 1.12,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Transform.translate(
                                offset: Offset(i * 3.0, 0),
                                child: Transform.rotate(
                                  angle: (i - 1) * .15,
                                  child: CardBack(
                                    width: cardWidth * .68,
                                    height: cardWidth * .95,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  else
                    for (final (j, item) in shown.indexed)
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(
                              "${item['card']}-${item['label']}-$j",
                            ),
                            tween: Tween(begin: 0, end: 1),
                            duration: Duration(
                              milliseconds:
                                  MediaQuery.disableAnimationsOf(context)
                                  ? 0
                                  : 155,
                            ),
                            curve: Curves.easeOut,
                            builder: (context, t, child) {
                              final seat = item['seat'] as int?,
                                  a = seat == null
                                      ? math.pi
                                      : 2 *
                                            math.pi *
                                            (seat - widget.me) /
                                            widget.seats;
                              return Transform.translate(
                                offset:
                                    Offset(-math.sin(a), math.cos(a)) *
                                    22 *
                                    (1 - t),
                                child: child,
                              );
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: cardWidth,
                                    height: cardWidth * 1.32,
                                    child: FittedBox(
                                      child: PlayingCard(item['card']),
                                    ),
                                  ),
                                  Text(
                                    item['label'],
                                    style: const TextStyle(
                                      color: _cream,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  if (pages > 1) arrow(true),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Trick extends StatelessWidget {
  final List<Json> cards;
  final int me, seats;
  const _Trick({required this.cards, required this.me, required this.seats});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final cw = math.min(92.0, math.min(w * .18, h * .49));
      final ch = cw * 1.32;
      return Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (final item in cards)
            Builder(
              key: ValueKey("${item['seat']}-${item['card']}"),
              builder: (context) {
                final rel = ((item['seat'] as int) - me + seats) % seats;
                final a = 2 * math.pi * rel / seats,
                    dx = -math.sin(a),
                    dy = math.cos(a);
                final x =
                        w / 2 +
                        dx * cw * 1.78 +
                        (dx.abs() < .01 ? dy * cw * .55 : 0),
                    y = h / 2 + dy * math.min((h - ch) * .40, ch * .57);
                return Positioned(
                  left: x - cw / 2,
                  top: y - ch / 2,
                  width: cw,
                  height: ch,
                  child: Tooltip(
                    message: item['label'],
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(
                        milliseconds: MediaQuery.disableAnimationsOf(context)
                            ? 0
                            : 155,
                      ),
                      curve: Curves.easeOut,
                      builder: (context, t, child) => Transform.translate(
                        offset: Offset(dx, dy) * 24 * (1 - t),
                        child: Transform.rotate(angle: dx * .085, child: child),
                      ),
                      child: FittedBox(child: PlayingCard(item['card'])),
                    ),
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

class _Felt extends CustomPainter {
  final Color color;
  const _Felt(this.color);
  @override
  void paint(Canvas c, Size s) {
    final outer = Rect.fromLTWH(
      s.width * .075,
      s.height * .085,
      s.width * .85,
      s.height * .86,
    );
    RRect rail(double d) {
      final r = outer.deflate(d);
      return RRect.fromRectAndRadius(
        r,
        Radius.elliptical(r.width * .31, r.height * .48),
      );
    }

    final p = Paint();
    c.drawRRect(
      rail(0).shift(const Offset(0, 4)),
      p..color = const Color(0xff523d32),
    );
    c.drawRRect(rail(0), p..color = const Color(0xffbb8253));
    c.drawRRect(rail(3), p..color = const Color(0xff614836));
    c.drawRRect(rail(6), p..color = const Color(0xfff4c878));
    c.drawRRect(
      rail(7.5),
      p
        ..shader = RadialGradient(
          radius: .8,
          colors: [
            Color.lerp(color, Colors.white, .095)!,
            color,
            Color.lerp(color, tableInk, .34)!,
          ],
        ).createShader(outer),
    );
    p
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x85f7df9f);
    c.drawRRect(rail(15), p);
    // One perimeter pass, with no per-pixel grain drawing on a turn change.
    p
      ..style = PaintingStyle.fill
      ..color = const Color(0xfff1d192);
    for (final x in [.25, .38, .50, .62, .75]) {
      for (final y in [outer.top + 4, outer.bottom - 4]) {
        final cx = s.width * x;
        c.drawPath(
          Path()
            ..moveTo(cx - 3, y)
            ..lineTo(cx, y - 1.5)
            ..lineTo(cx + 3, y)
            ..lineTo(cx, y + 1.5)
            ..close(),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Felt old) => color != old.color;
}

class CardBack extends StatelessWidget {
  final double width, height;
  const CardBack({super.key, this.width = 42, this.height = 60});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(width * .09),
      decoration: BoxDecoration(
        color: const Color(0xff693c57),
        borderRadius: BorderRadius.circular(width * .1),
        border: Border.all(color: _cream, width: 1.3),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xffc99a97)),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Center(
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: width * .2,
              height: width * .2,
              decoration: BoxDecoration(border: Border.all(color: _gold)),
            ),
          ),
        ),
      ),
    ),
  );
}
