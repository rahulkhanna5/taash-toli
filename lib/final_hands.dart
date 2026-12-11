import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'playing_card.dart';
import 'room_api.dart';

/// The room publishes these hands only once it has settled the deal.
class FinalHands extends StatelessWidget {
  const FinalHands({super.key, required this.room});
  final Json room;

  @override
  Widget build(BuildContext context) {
    final m = room['match'] as Json;
    final players = objects(m['players']);
    final hands = (m['finalHands'] as List).cast<List>();
    final winners = (m['result']?['winners'] as List?) ?? const [];
    final community = room['game'] == 'poker' ? objects(m['table']) : <Json>[];
    final compactHand = hands.every((hand) => hand.length <= 3);
    final order = [
      for (final seat in winners.cast<int>()) seat,
      for (int i = 0; i < hands.length; ++i)
        if (!winners.contains(i)) i,
    ];
    const gold = Color(0xffffcf67), ivory = Color(0xfffff9e9);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(1080.0, box.maxWidth - 24);
        final columns = (width / (compactHand ? 152 : 320))
            .floor()
            .clamp(1, math.max(1, hands.length))
            .toInt();
        final cell = (width - 8 * (columns - 1)) / columns;
        final rows = (hands.length / columns).ceil();
        final available = box.maxHeight - (community.isEmpty ? 46 : 96);
        final cardWidth = compactHand
            ? math.min(
                (cell - 28) / 3,
                ((available / rows - 32) / 1.33).clamp(31.0, 74.0),
              )
            : (cell / 9).clamp(32.0, 50.0).toDouble();

        Widget card(String code, double size) => Semantics(
          image: true,
          label: PlayingCard.name(code),
          excludeSemantics: true,
          child: SizedBox(
            width: size,
            height: size * 1.33,
            child: FittedBox(child: PlayingCard(code)),
          ),
        );
        return Container(
          color: const Color(0xb91a3438),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Center(
              child: SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        m['handCaption'] ?? 'Final hands',
                        style: const TextStyle(
                          color: ivory,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (community.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Wrap(
                          spacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Community cards   ',
                              style: TextStyle(
                                color: ivory,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            for (final c in community) card(c['card'], 30),
                          ],
                        ),
                      ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final i in order)
                          Semantics(
                            container: true,
                            explicitChildNodes: true,
                            label: "${players[i]['name']}’s hand",
                            child: Container(
                              width: cell,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xf21b3942),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: winners.contains(i)
                                      ? gold
                                      : const Color(0xff668487),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (winners.contains(i))
                                        const Padding(
                                          padding: EdgeInsets.only(right: 3),
                                          child: Icon(
                                            Icons.emoji_events_rounded,
                                            size: 15,
                                            color: gold,
                                          ),
                                        ),
                                      Expanded(
                                        child: Text(
                                          '${players[i]['name']}${i == room['seat'] ? ' (you)' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: ivory,
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (winners.contains(i) ||
                                          players[i]['playState'] == 'Folded')
                                        Text(
                                          winners.contains(i)
                                              ? 'Winner'
                                              : 'Folded',
                                          style: TextStyle(
                                            color: winners.contains(i)
                                                ? gold
                                                : const Color(0xffefcfc3),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Wrap(
                                    spacing: 2,
                                    runSpacing: 2,
                                    children: [
                                      for (final c in hands[i].cast<String>())
                                        card(c, cardWidth),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
