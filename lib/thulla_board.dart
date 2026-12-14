import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'playing_card.dart';
import 'room_api.dart';

/// The trick stays on the felt until the next lead. A cut gathers every card
/// toward the collecting seat, including on a rotated phone or after reconnect.
class ThullaBoard extends StatelessWidget {
  final Json state;
  final List<Json> cards, players;
  final int me;
  const ThullaBoard({
    super.key,
    required this.state,
    required this.cards,
    required this.players,
    required this.me,
  });

  String player(int seat) =>
      seat == me ? 'You' : players[seat]['name'] as String;
  Offset direction(int seat) {
    final angle = 2 * math.pi * (seat - me) / players.length;
    return Offset(-math.sin(angle), math.cos(angle));
  }

  @override
  Widget build(BuildContext context) {
    final last = state['last'] as Json?;
    final settled = last != null && state['led'] == null;
    final pickup = settled && last['kind'] == 'pickup';
    final draw = settled && last['kind'] == 'draw';
    final led = state['led'] as String?;
    final high = state['highSeat'] as int?;
    final number = settled ? last['number'] : state['number'];
    final title = pickup
        ? 'THULLA!'
        : draw
        ? 'FINAL DUEL'
        : 'TRICK $number';
    final subtitle = pickup
        ? '${player(last['to'])} +${last['count']} cards'
        : draw
        ? '${player(last['to'])} drew a card'
        : led != null
        ? '${PlayingCard.suitNames[led]!.toUpperCase()}${high == null ? '' : '  ·  High: ${player(high)}'}'
        : state['opening'] == true
        ? 'Ace of spades opens'
        : 'Next lead';
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight, w = box.maxWidth;
        if (h < 1 || w < 1) return const SizedBox.shrink();
        final bar = math.min(30.0, h * .25);
        final pad = math.min(5.0, h * .025);
        final area = h - bar - pad;
        final cw = math.min(
          94.0,
          math.min(area * .56, w / (players.length > 4 ? 5.2 : 4.1)),
        );
        final ch = cw * 1.33;
        return Column(
          children: [
            SizedBox(
              height: bar,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xff153c39),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: pickup
                            ? const Color(0xffffbc63)
                            : const Color(0xff83bfa0),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: Text(
                        '$title    ·    $subtitle',
                        style: TextStyle(
                          color: pickup || draw
                              ? const Color(0xffffd079)
                              : const Color(0xfff7f0d6),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: pad),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (cards.isEmpty)
                    Center(
                      child: SizedBox(
                        width: cw,
                        height: ch,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0x66fff1c9),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: FittedBox(
                              child: Text(
                                'A♠',
                                style: TextStyle(
                                  color: const Color(0xfff1e8c9),
                                  fontSize: cw * .40,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  for (final (index, card) in cards.indexed)
                    TweenAnimationBuilder<double>(
                      key: ValueKey((
                        number,
                        card['seat'],
                        card['card'],
                        pickup,
                      )),
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(
                        milliseconds: reduced
                            ? 0
                            : pickup
                            ? 960
                            : 180,
                      ),
                      curve: Curves.easeOut,
                      builder: (context, t, child) {
                        final dir = direction(card['seat'] as int);
                        final dx = math.min((w - cw) / 2, cw * 1.04);
                        final dy = math.max(0.0, (area - ch) / 2);
                        final stagger = dir.dx.abs() < .01
                            ? dir.dy * cw * .45
                            : 0.0;
                        final position = Offset(
                          dir.dx * dx + stagger,
                          dir.dy * dy,
                        );
                        final target = pickup
                            ? direction(last['to'] as int)
                            : dir;
                        final collect = pickup
                            ? ((t - .42) / .58).clamp(0.0, 1.0).toDouble()
                            : 0.0;
                        final end = Offset(
                          target.dx * dx + (index - cards.length / 2) * 2,
                          target.dy * dy,
                        );
                        final offset = pickup
                            ? Offset.lerp(position, end, collect)!
                            : position + dir * (1 - t) * 14;
                        return Transform.translate(
                          offset: offset,
                          child: Transform.rotate(
                            angle: dir.dx * .065 * (1 - collect),
                            child: child,
                          ),
                        );
                      },
                      child: Tooltip(
                        message:
                            '${player(card['seat'])} · ${PlayingCard.name(card['card'])}',
                        child: SizedBox(
                          width: cw,
                          height: ch,
                          child: DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              border: high == card['seat']
                                  ? Border.all(
                                      color: const Color(0xffffc64e),
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: FittedBox(child: PlayingCard(card['card'])),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
