import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_sound.dart';

const paper = Color(0xfffaf8f3);
const ink = Color(0xff1c3037);
const muted = Color(0xff685f64);
const line = Color(0xffded8d1);
const plum = Color(0xff193f46);
const berry = Color(0xff21617a);
const saffron = Color(0xffffcf87);
const serif = 'DM Serif Text';

TextStyle display(double size, {Color color = ink, bool italic = false}) =>
    TextStyle(
      fontFamily: serif,
      fontSize: size,
      height: 1.08,
      color: color,
      letterSpacing: -size * .033,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    );

class LobbyButton extends StatelessWidget {
  const LobbyButton(
    this.label,
    this.icon,
    this.onPressed, {
    super.key,
    this.fill = plum,
    this.foreground = Colors.white,
    this.border = Colors.transparent,
    this.tight = false,
  });
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final Color fill, foreground, border;
  final bool tight;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: withClick(onPressed),
    icon: icon == null ? null : Icon(icon, size: tight ? 17 : 19),
    label: Text(label),
    style: TextButton.styleFrom(
      foregroundColor: foreground,
      backgroundColor: fill,
      minimumSize: Size(0, tight ? 44 : 48),
      padding: EdgeInsets.symmetric(horizontal: tight ? 14 : 19, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: border),
      ),
      textStyle: const TextStyle(
        fontFamily: 'DM Sans',
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: SizedBox(
          width: small ? 32 : 39,
          height: small ? 38 : 45,
          child: CustomPaint(painter: const BrandPainter()),
        ),
      ),
      SizedBox(width: small ? 7 : 9),
      Text('Taash Toli', style: display(small ? 26 : 32)),
    ],
  );
}

class BrandPainter extends CustomPainter {
  const BrandPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 46);
    void card(double x, double y, double angle, Color color) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final bounds = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-11, -15, 22, 30),
        const Radius.circular(3),
      );
      canvas.drawRRect(bounds, Paint()..color = color);
      canvas.drawRRect(
        bounds,
        Paint()
          ..color = paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      final diamond = Path()
        ..moveTo(0, -6)
        ..lineTo(4.5, 0)
        ..lineTo(0, 6)
        ..lineTo(-4.5, 0)
        ..close();
      canvas.drawPath(diamond, Paint()..color = paper);
      canvas.drawCircle(
        const Offset(-6.8, -10.8),
        1.15,
        Paint()..color = paper,
      );
      canvas.drawCircle(const Offset(6.8, 10.8), 1.15, Paint()..color = paper);
      canvas.restore();
    }

    card(15, 25, -.31, plum);
    card(25, 21, .17, const Color(0xffa64350));
  }

  @override
  bool shouldRepaint(BrandPainter oldDelegate) => false;
}

// A low-contrast block-print rosette sits behind the illustrated deck.
class TablePrint extends CustomPainter {
  const TablePrint();
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = const Color(0xff774858)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final wide = size.width > 650;
    final center = Offset(
      size.width * (wide ? .84 : .70),
      size.height * (wide ? .55 : .78),
    );
    final radius = wide ? size.height * .80 : size.width * .59;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (final scale in [.88, 1.0, 1.23]) {
      final r = radius * scale;
      final flower = Path();
      for (int step = 0; step <= 480; step++) {
        final a = step * math.pi / 240;
        final curve = r * (.89 + .10 * math.cos(12 * a));
        final x = curve * math.cos(a), y = curve * math.sin(a);
        if (step == 0) {
          flower.moveTo(x, y);
        } else {
          flower.lineTo(x, y);
        }
      }
      canvas.drawPath(flower..close(), stroke);
    }
    for (int i = 0; i < 24; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 12);
      final petal = Path()
        ..moveTo(radius * .59, 0)
        ..quadraticBezierTo(radius * .93, -radius * .10, radius * 1.12, 0)
        ..quadraticBezierTo(radius * .90, radius * .10, radius * .59, 0);
      canvas.drawPath(petal, stroke);
      canvas.restore();
    }
    canvas.restore();
    final inset = RRect.fromRectAndRadius(
      Rect.fromLTWH(9, 9, size.width - 18, size.height - 18),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      inset,
      Paint()
        ..color = const Color(0xff7e5b6f)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
  }

  @override
  bool shouldRepaint(TablePrint oldDelegate) => false;
}

class SuitFlourish extends CustomPainter {
  const SuitFlourish();
  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()..color = saffron;
    final coral = Paint()..color = const Color(0xffed9d9b);
    Path heart() => Path()
      ..moveTo(6, 12)
      ..cubicTo(4, 9, 0, 7, 0, 4)
      ..cubicTo(0, 1, 4, 0, 6, 3)
      ..cubicTo(8, 0, 12, 1, 12, 4)
      ..cubicTo(12, 7, 8, 10, 6, 12)
      ..close();
    Path stem(double x) => Path()
      ..moveTo(x, 7)
      ..lineTo(x - 2.6, 13)
      ..lineTo(x + 2.6, 13)
      ..close();
    canvas.save();
    canvas.translate(12, 13);
    canvas.rotate(math.pi);
    canvas.drawPath(heart(), gold);
    canvas.restore();
    canvas.drawPath(stem(6), gold);
    canvas.save();
    canvas.translate(18, 0);
    canvas.drawPath(heart(), coral);
    canvas.restore();
    for (final center in [
      const Offset(42, 4),
      const Offset(38.8, 7.6),
      const Offset(45.2, 7.6),
    ]) {
      canvas.drawCircle(center, 3.3, gold);
    }
    canvas.drawPath(stem(42), gold);
    canvas.drawPath(
      Path()
        ..moveTo(60, 1)
        ..lineTo(65, 7)
        ..lineTo(60, 13)
        ..lineTo(55, 7)
        ..close(),
      coral,
    );
    canvas.drawLine(
      const Offset(73, 7),
      const Offset(104, 7),
      Paint()
        ..color = const Color(0xffa27a80)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(SuitFlourish oldDelegate) => false;
}
