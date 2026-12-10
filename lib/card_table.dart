import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'playing_card.dart';
import 'room_api.dart';

const _cream = Color(0xfffff3d6);
const _gold = Color(0xfff1c77f);

/// The viewer always sits at six o'clock. Other seats keep their server order,
/// so partners remain opposite each other on every player's screen.
class CardTable extends StatelessWidget {
  final Json room;
  final ValueChanged<int>? onSit;
  const CardTable(this.room, {super.key, this.onSit});

  @override
  Widget build(BuildContext context) {
    final match = room['match'] as Json?;
    final me = room['seat'] as int;
    final players = objects(match?['players']);
    final members = {
      for (final member in objects(room['members'])) member['seat']: member,
    };
    final count = match == null ? room['capacity'] as int : players.length;
    final publicCards = objects(match?['table']);
    final winners = (match?['result']?['winners'] as List?) ?? const [];
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final narrow = w < 600;
        final h = narrow
            ? (count > 6 ? 425.0 : 322.0)
            : (count > 6 ? 370.0 : 312.0);
        final seatWidth = narrow ? (count > 6 ? 72.0 : 80.0) : 105.0;
        const seatHeight = 68.0;
        final rx = (w - seatWidth) / 2 - (narrow ? 3 : 20);
        final ry = (h - seatHeight) / 2 - 6;
        final middleWidth = math.min(w * (count == 2 ? .78 : .53), 460.0);
        return SizedBox(
          height: h,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _Felt(narrow)),
                ),
              ),
              SizedBox(
                width: middleWidth,
                child: _Board(
                  key: ValueKey(room['deal']),
                  cards: publicCards,
                  me: me,
                  seatCount: count,
                  phase: match == null
                      ? 'Waiting for players'
                      : match['over'] == true
                      ? 'Deal complete'
                      : match['phase'],
                  info: match?['info'] ?? '',
                  narrow: narrow,
                ),
              ),
              for (int i = 0; i < count; i++)
                Builder(
                  builder: (context) {
                    final theta = 2 * math.pi * (i - me) / count;
                    final player = match == null ? members[i] : players[i];
                    final open = player == null;
                    final name = open ? 'Open seat' : player['name'] as String;
                    final active =
                        match != null &&
                        match['over'] != true &&
                        match['turn'] == i;
                    final team = room['team'] == true
                        ? (i.isEven ? 'Gold' : 'Plum')
                        : '';
                    final details = [
                      name,
                      if (i == me) 'You',
                      if (team.isNotEmpty) '$team team',
                      if (match != null) ...[
                        '${player?['count']} cards',
                        if (player?['status'] != '') player?['status'],
                        if (match['dealer'] == i) 'Dealer',
                        if (active) 'Current turn',
                        if (winners.contains(i)) 'Winner',
                      ],
                      if (open && onSit != null) 'Sit here',
                    ].join(' · ');
                    final sit = open && onSit != null ? () => onSit!(i) : null;
                    return Positioned(
                      left: w / 2 - rx * math.sin(theta) - seatWidth / 2,
                      top: h / 2 + ry * math.cos(theta) - seatHeight / 2,
                      width: seatWidth,
                      height: seatHeight,
                      child: Semantics(
                        label: details,
                        button: sit != null,
                        child: Tooltip(
                          message: details,
                          excludeFromSemantics: true,
                          child: InkWell(
                            onTap: sit,
                            borderRadius: BorderRadius.circular(16),
                            child: ExcludeSemantics(
                              child: _Seat(
                                name: name,
                                index: i,
                                me: i == me,
                                open: open,
                                active: active,
                                dealer: match?['dealer'] == i,
                                winner: winners.contains(i),
                                count: player?['count'] as int? ?? 0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Seat extends StatelessWidget {
  final String name;
  final int index, count;
  final bool me, open, active, dealer, winner;
  const _Seat({
    required this.name,
    required this.index,
    required this.me,
    required this.open,
    required this.active,
    required this.dealer,
    required this.winner,
    required this.count,
  });
  static const colors = [
    Color(0xfff2c984),
    Color(0xffa8d0d4),
    Color(0xffe3ac90),
    Color(0xffd9b0d3),
    Color(0xffadc997),
    Color(0xffe7cea9),
    Color(0xffacc4e1),
    Color(0xffe3b6c3),
    Color(0xffc6c5ab),
  ];
  @override
  Widget build(BuildContext context) {
    final tint = open ? const Color(0xff778477) : colors[index % colors.length];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 70,
          height: 41,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!open && count > 0)
                for (int j = 0; j < math.min(3, count); j++)
                  Positioned(
                    left: 30 + j * 5,
                    top: 7 - j * 1.5,
                    child: Transform.rotate(
                      angle: .1 + j * .13,
                      child: const CardBack(width: 18, height: 26),
                    ),
                  ),
              Positioned(
                left: count > 0 ? 10 : 18,
                top: 2,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tint,
                    border: Border.all(
                      width: active || winner ? 3 : 1.5,
                      color: active || winner ? _gold : const Color(0xfff4e7ce),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .35),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: open
                      ? const Icon(
                          Icons.event_seat_outlined,
                          size: 16,
                          color: Colors.white,
                        )
                      : winner
                      ? const Icon(
                          Icons.emoji_events_rounded,
                          size: 17,
                          color: plum,
                        )
                      : Text(
                          name.substring(0, 1),
                          style: display(21, color: plum),
                        ),
                ),
              ),
              if (count > 0)
                Positioned(
                  right: 3,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xff263b36),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 10,
                        color: _cream,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (dealer)
                Positioned(
                  right: 5,
                  bottom: 0,
                  child: Container(
                    width: 15,
                    height: 15,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: _cream,
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      'D',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: active ? _gold : const Color(0xff262330),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? _gold : const Color(0xff77695f)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              me ? 'You · ${name.split(' ').first}' : name,
              maxLines: 1,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: active ? ink : _cream,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Board extends StatefulWidget {
  final List<Json> cards;
  final String phase, info;
  final bool narrow;
  final int me, seatCount;
  const _Board({
    super.key,
    required this.cards,
    required this.me,
    required this.seatCount,
    required this.phase,
    required this.info,
    required this.narrow,
  });
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  int page = 0;
  Offset _entry(Json item) {
    final seat = item['seat'] as int?;
    if (seat == null) return const Offset(-12, -22);
    final angle = 2 * math.pi * (seat - widget.me) / widget.seatCount;
    return Offset(-math.sin(angle) * 49, math.cos(angle) * 49);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cardWidth = widget.narrow ? 31.0 : 42.0;
        final columns = math.max(1, (box.maxWidth / (cardWidth + 5)).floor());
        final pages = math.max(1, (widget.cards.length / columns).ceil());
        final p = math.min(page, pages - 1);
        final cards = widget.cards.skip(p * columns).take(columns);
        final phase = widget.phase.replaceAll('-', ' ');
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              phase.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1.6,
                color: _cream,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (cards.isEmpty)
              SizedBox(
                height: 54,
                width: 81,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (int i = 0; i < 3; i++)
                      Positioned(
                        top: 4,
                        left: 18.0 + i * 7,
                        child: Transform.rotate(
                          angle: (i - 1) * .19,
                          child: const CardBack(width: 32, height: 45),
                        ),
                      ),
                  ],
                ),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final item in cards)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey("${item['card']}/${item['label']}"),
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(
                          milliseconds: MediaQuery.disableAnimationsOf(context)
                              ? 0
                              : 260,
                        ),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) => Transform.translate(
                          offset: _entry(item) * (1 - t),
                          child: Opacity(opacity: t, child: child),
                        ),
                        child: SizedBox(
                          width: cardWidth,
                          child: Column(
                            children: [
                              FittedBox(
                                child: PlayingCard(item['card'], small: true),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  item['label'],
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: _cream,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            if (pages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous table cards',
                    onPressed: p > 0
                        ? () => setState(() => page = p - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left, color: _cream),
                    constraints: const BoxConstraints.tightFor(
                      width: 42,
                      height: 40,
                    ),
                  ),
                  Text(
                    '${p + 1}/$pages',
                    style: const TextStyle(color: _cream, fontSize: 12),
                  ),
                  IconButton(
                    tooltip: 'Next table cards',
                    onPressed: p + 1 < pages
                        ? () => setState(() => page = p + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right, color: _cream),
                    constraints: const BoxConstraints.tightFor(
                      width: 42,
                      height: 40,
                    ),
                  ),
                ],
              ),
            if (widget.info.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  widget.info,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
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

class _Felt extends CustomPainter {
  final bool narrow;
  const _Felt(this.narrow);
  @override
  void paint(Canvas c, Size size) {
    final rect = Offset.zero & size;
    final base = RRect.fromRectAndRadius(rect, const Radius.circular(22));
    c.drawRRect(base, Paint()..color = const Color(0xff302833));
    c.save();
    c.clipRRect(base);
    final lattice = Paint()
      ..color = const Color(0xff443944)
      ..strokeWidth = .8;
    for (double i = -size.height; i < size.width + size.height; i += 28) {
      c.drawLine(Offset(i, 0), Offset(i + size.height, size.height), lattice);
      c.drawLine(Offset(i, 0), Offset(i - size.height, size.height), lattice);
    }
    final outer = rect.deflate(narrow ? 16 : 22);
    RRect rail(double inset) => RRect.fromRectAndRadius(
      outer.deflate(inset),
      Radius.elliptical(
        math.min(outer.width * .43, outer.height * .62),
        math.min(outer.height * .5, outer.width * .46),
      ),
    );
    c.drawShadow(Path()..addRRect(rail(0)), Colors.black, 7, false);
    c.drawRRect(
      rail(0),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xffbd9463),
            Color(0xff694b3c),
            Color(0xff957044),
            Color(0xff564034),
          ],
        ).createShader(outer),
    );
    c.drawRRect(rail(3), Paint()..color = const Color(0xff4c3540));
    c.drawRRect(rail(7), Paint()..color = const Color(0xffb89c6b));
    c.drawRRect(
      rail(8.5),
      Paint()
        ..shader = const RadialGradient(
          radius: .89,
          colors: [Color(0xff307768), Color(0xff20594e), Color(0xff153e39)],
        ).createShader(outer),
    );
    c.save();
    c.clipRRect(rail(9));
    final grain = math.Random(11);
    final speck = Paint()..color = const Color(0x13d9ecca);
    for (int i = 0; i < (size.width * size.height / 100).round(); i++) {
      final pos = Offset(
        grain.nextDouble() * size.width,
        grain.nextDouble() * size.height,
      );
      c.drawLine(pos, pos + const Offset(.7, .2), speck);
    }
    c.restore();
    final feltPath = Path()..addRRect(rail(17));
    final stitch = Paint()
      ..color = const Color(0xff83a594)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    for (final m in feltPath.computeMetrics()) {
      for (double k = 0; k < m.length; k += 8) {
        c.drawPath(m.extractPath(k, math.min(k + 3, m.length)), stitch);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Felt old) => narrow != old.narrow;
}
