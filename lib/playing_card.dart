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
                child: Stack(
                  children: [
                    Positioned(
                      top: 3,
                      left: 5,
                      child: Text(
                        rank,
                        style: display(small ? 14 : 17, color: color),
                      ),
                    ),
                    Center(
                      child: card[0] == 'X'
                          ? Text('★', style: display(24, color: color))
                          : SizedBox(
                              width: w * .56,
                              height: h * .66,
                              child: CustomPaint(
                                painter: _Face(rank, card[1], color),
                              ),
                            ),
                    ),
                    Positioned(
                      bottom: 3,
                      right: 5,
                      child: RotatedBox(
                        quarterTurns: 2,
                        child: Text(
                          rank,
                          style: display(small ? 14 : 17, color: color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Face extends CustomPainter {
  final String rank, suit;
  final Color color;
  const _Face(this.rank, this.suit, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    void pip(double x, double y, double width) {
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      if (y > .52) canvas.rotate(math.pi);
      canvas.translate(-width / 2, -width / 2);
      _Suit(suit, color).paint(canvas, Size.square(width));
      canvas.restore();
    }

    final n = int.tryParse(rank);
    if (n == null) {
      if (rank == 'A') {
        pip(.5, .5, size.width * .82);
        return;
      }
      final gold = Paint()
        ..color = const Color(0xffb88c50)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      final frame = Path()
        ..moveTo(size.width * .5, 0)
        ..lineTo(size.width, size.height * .22)
        ..lineTo(size.width, size.height * .78)
        ..lineTo(size.width * .5, size.height)
        ..lineTo(0, size.height * .78)
        ..lineTo(0, size.height * .22)
        ..close();
      canvas.drawPath(frame, Paint()..color = const Color(0xfff3e4cf));
      canvas.drawPath(frame, gold);
      final crown = Path()
        ..moveTo(size.width * .18, size.height * .27)
        ..lineTo(size.width * .32, size.height * .33)
        ..lineTo(size.width * .5, size.height * .15)
        ..lineTo(size.width * .68, size.height * .33)
        ..lineTo(size.width * .82, size.height * .27)
        ..lineTo(size.width * .74, size.height * .44)
        ..lineTo(size.width * .26, size.height * .44)
        ..close();
      canvas.drawPath(crown, Paint()..color = const Color(0xffb88c50));
      pip(.5, .64, size.width * .52);
      return;
    }
    final pipWidth = size.width * (n < 4 ? 0.43 : .34);
    if (n < 4) {
      pip(.5, .17, pipWidth);
      pip(.5, .83, pipWidth);
      if (n == 3) pip(.5, .5, pipWidth);
      return;
    }
    final rows = n >= 9
        ? [.1, .37, .63, .9]
        : n >= 6
        ? [.13, .5, .87]
        : [.16, .84];
    for (final y in rows) {
      pip(.23, y, pipWidth);
      pip(.77, y, pipWidth);
    }
    if (n == 5 || n == 9) pip(.5, .5, pipWidth);
    if (n == 7 || n == 8 || n == 10) pip(.5, n == 10 ? 0.245 : .31, pipWidth);
    if (n == 8 || n == 10) pip(.5, n == 10 ? 0.755 : .69, pipWidth);
  }

  @override
  bool shouldRepaint(_Face old) =>
      old.rank != rank || old.suit != suit || old.color != color;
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
