import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
    final red = 'HD'.contains(card[1]);
    final color = red ? const Color(0xffc83c46) : const Color(0xff182932);
    final rank = card[0] == 'T'
        ? '10'
        : card[0] == 'X'
        ? '★'
        : card[0];
    final width = small ? 55.0 : 76.0, height = width * 1.33;
    final suit = CustomPaint(painter: _Suit(card[1], color));
    final royal = 'JQK'.contains(rank);
    return Semantics(
      label: name(card),
      button: onTap != null,
      child: Material(
        color: dim ? const Color(0xffb7c2bd) : const Color(0xfffffcf0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: onTap != null
                ? const Color(0xffffbf59)
                : const Color(0xffc8bda6),
            width: 1.2,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                children: [
                  Positioned(
                    top: 3,
                    left: 5,
                    child: Text(
                      rank,
                      style: TextStyle(
                        fontFamily: 'DM Sans',
                        fontSize: width * .39,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.8,
                        color: color,
                      ),
                    ),
                  ),
                  if (rank != '★')
                    Positioned(
                      top: width * .42,
                      left: 6,
                      width: width * .15,
                      height: width * .16,
                      child: suit,
                    ),
                  Positioned(
                    right: width * (royal ? .045 : .11),
                    bottom: height * (royal ? .06 : .1),
                    width: width * (royal ? .69 : .46),
                    height: height * (royal ? .60 : .36),
                    child: rank == '★'
                        ? Icon(
                            Icons.star_rounded,
                            size: width * .47,
                            color: color,
                          )
                        : royal
                        ? _CourtPicture(rank, dim)
                        : suit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CourtPicture extends StatelessWidget {
  const _CourtPicture(this.rank, this.dim);
  final String rank;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final side = math.min(bounds.maxWidth, bounds.maxHeight);
        return Align(
          alignment: Alignment.bottomRight,
          child: SizedBox.square(
            dimension: side,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(side * .09),
              child: Stack(
                children: [
                  Positioned(
                    left: -'JQK'.indexOf(rank) * side,
                    top: 0,
                    width: side * 3,
                    height: side,
                    child: Image.asset(
                      'assets/arena/courts.jpg',
                      excludeFromSemantics: true,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.low,
                      color: dim ? const Color(0xffb7c2bd) : null,
                      colorBlendMode: BlendMode.modulate,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
