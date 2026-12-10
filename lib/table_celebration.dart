import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Two paper poppers and three small firework bursts, clear of table controls.
class TableCelebration extends StatefulWidget {
  const TableCelebration({super.key});
  @override
  State<TableCelebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<TableCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();
  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(painter: _Poppers(motion), size: Size.infinite),
      ),
    ),
  );
}

class _Poppers extends CustomPainter {
  final Animation<double> motion;
  _Poppers(this.motion) : super(repaint: motion);
  static const colors = [
    Color(0xfff6c561),
    Color(0xffed859a),
    Color(0xff99cdb5),
    Color(0xffdfaaea),
    Color(0xfffaf1d7),
  ];
  @override
  void paint(Canvas c, Size size) {
    final t = motion.value;
    if (t >= 1) return;
    final rand = math.Random(63);
    final w = size.width, h = size.height;
    for (int side = 0; side < 2; side++) {
      for (int i = 0; i < 44; i++) {
        final delay = rand.nextDouble() * .14,
            dx = .12 + rand.nextDouble() * .47,
            dy = .5 + rand.nextDouble() * .85;
        final angle = rand.nextDouble() * math.pi,
            speed = rand.nextDouble() * 8 + 3;
        final u = (t - delay) / (.98 - delay);
        if (u < 0 || u >= 1) continue;
        final x = w * (side == 0 ? 0.045 + dx * u : .955 - dx * u),
            y = h * (.69 - dy * u + 1.06 * u * u);
        final opacity = math.min(1.0, (1 - u) * 3);
        final paint = Paint()
          ..color = colors[i % colors.length].withValues(alpha: opacity);
        c.save();
        c.translate(x, y);
        c.rotate(angle + u * speed);
        if (i % 5 == 0) {
          c.drawCircle(Offset.zero, 2.3, paint);
        } else {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: 3.5,
                height: i % 3 == 0 ? 12 : 6,
              ),
              const Radius.circular(1),
            ),
            paint,
          );
        }
        c.restore();
      }
    }
    for (int k = 0; k < 3; k++) {
      final u = (t - [.06, .24, .42][k]) / .43;
      if (u <= 0 || u >= 1) continue;
      final center = Offset(w * [.2, .79, .52][k], h * [.24, .28, .18][k]);
      final radius = math.min(w, h) * .13 * (1 - (1 - u) * (1 - u));
      for (int j = 0; j < 12; j++) {
        final a = j * math.pi / 6 + k;
        final d = Offset(math.cos(a), math.sin(a));
        final paint = Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2
          ..color = colors[(j + k) % 5].withValues(alpha: (1 - u) * .95);
        c.drawLine(
          center + d * (radius * (.56 + .43 * u)),
          center + d * radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Poppers old) => old.motion != motion;
}
