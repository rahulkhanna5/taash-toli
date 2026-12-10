import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'design.dart';

class PlayingCard extends StatelessWidget {
  final String card;
  final VoidCallback? onTap;
  final bool dim, small;
  const PlayingCard(
    this.card, {
    super.key,
    this.onTap,
    this.dim = false,
    this.small = false,
  });
  static const suitNames = {
    'H': 'hearts',
    'D': 'diamonds',
    'C': 'clubs',
    'S': 'spades',
  };
  static String name(String c) => c.startsWith('X')
      ? 'Joker'
      : (c[0] == 'T' ? '10' : c[0]) + ' of ' + (suitNames[c[1]] ?? '');
  @override
  Widget build(BuildContext context) {
    final color = 'HD'.contains(card[1]) ? const Color(0xff9b3046) : ink;
    final w = small ? 43.0 : 55.0, h = small ? 62.0 : 79.0;
    final rank = card[0] == 'T'
        ? '10'
        : card[0] == 'X'
        ? '★'
        : card[0];
    return Semantics(
      label: name(card),
      button: onTap != null,
      enabled: onTap == null ? null : true,
      child: Opacity(
        opacity: dim ? 0.58 : 1,
        child: Material(
          color: const Color(0xfffffbef),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: BorderSide(
              color: onTap != null ? berry : line,
              width: onTap != null ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: SizedBox(
                width: w,
                height: h,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          rank,
                          style: display(small ? 20 : 26, color: color),
                        ),
                        if (card[0] != 'X')
                          SizedBox(
                            width: small ? 14 : 19,
                            height: small ? 14 : 19,
                            child: CustomPaint(painter: _Suit(card[1], color)),
                          ),
                        if (card[0] == 'X')
                          Text(
                            'Joker',
                            style: TextStyle(fontSize: 11, color: color),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Suit extends CustomPainter {
  final String suit;
  final Color color;
  _Suit(this.suit, this.color);
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 16, size.height / 16);
    final p = Paint()..color = color;
    final heart = Path()
      ..moveTo(8, 15)
      ..cubicTo(6, 12, 0, 8, 0, 5)
      ..cubicTo(0, 1, 5, -1, 8, 4)
      ..cubicTo(11, -1, 16, 1, 16, 5)
      ..cubicTo(16, 8, 10, 13, 8, 15)
      ..close();
    final stem = Path()
      ..moveTo(8, 7)
      ..lineTo(4.5, 15.5)
      ..lineTo(11.5, 15.5)
      ..close();
    switch (suit) {
      case 'H':
        c.drawPath(heart, p);
      case 'D':
        c.drawPath(
          Path()
            ..moveTo(8, 0)
            ..lineTo(14.5, 8)
            ..lineTo(8, 16)
            ..lineTo(1.5, 8)
            ..close(),
          p,
        );
      case 'C':
        for (final o in [
          const Offset(8, 4),
          const Offset(4, 9),
          const Offset(12, 9),
        ]) {
          c.drawCircle(o, 4, p);
        }
        c.drawPath(stem, p);
      case 'S':
        c.save();
        c.translate(16, 15);
        c.rotate(math.pi);
        c.drawPath(heart, p);
        c.restore();
        c.drawPath(stem, p);
    }
  }

  @override
  bool shouldRepaint(_Suit old) => old.suit != suit || old.color != color;
}
