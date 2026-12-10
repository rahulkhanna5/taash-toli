import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import 'design.dart';
import 'games.dart';
import 'lobby_dialogs.dart';
import 'live_table.dart';
import 'room_api.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The web lobby contains buttons and forms that should be exposed immediately.
  SemanticsBinding.instance.ensureSemantics();
  runApp(const TaashToli());
}

class TaashToli extends StatelessWidget {
  const TaashToli({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Taash Toli · Game lobby',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'DM Sans',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: plum, surface: paper),
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: 'DM Sans',
        bodyColor: ink,
        displayColor: ink,
      ),
      dividerColor: line,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: line),
        ),
      ),
    ),
    home: const Lobby(),
  );
}

enum ShelfFilter { all, individual, teams }

class Lobby extends StatefulWidget {
  const Lobby({super.key});
  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends State<Lobby> {
  final shelf = GlobalKey();
  final search = TextEditingController();
  final scroll = ScrollController();
  ShelfFilter filter = ShelfFilter.all;
  String query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final seat = Seat.restore();
      final invite = Uri.base.queryParameters['room']?.trim().toUpperCase();
      if (seat != null && (invite == null || invite == seat.code)) {
        openTable(context, () => RoomApi.resume(seat), restoring: seat);
      } else if (invite != null && RegExp(r'^[A-Z]{6}$').hasMatch(invite)) {
        showJoinRoom(context, initial: invite);
      }
    });
  }

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void explore() {
    if (shelf.currentContext != null) {
      Scrollable.ensureVisible(
        shelf.currentContext!,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
      );
    }
  }

  void clearFilters() {
    search.clear();
    setState(() {
      query = '';
      filter = ShelfFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gutter = width < 600
        ? 16.0
        : width < 1000
        ? 28.0
        : 48.0;
    final shown = games
        .where(
          (g) =>
              g.matches(query) &&
              (filter == ShelfFilter.all ||
                  g.team == (filter == ShelfFilter.teams)),
        )
        .toList();
    Widget constrained(Widget child) => Center(
      child: SizedBox(
        width: 1376,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: child,
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: SelectionArea(
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: paper,
                    border: Border(bottom: BorderSide(color: line)),
                  ),
                  child: constrained(
                    _Navigation(
                      onHome: () => scroll.animateTo(
                        0,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                      ),
                    ),
                  ),
                ),
                constrained(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: width < 600 ? 18 : 26),
                      _Hero(onExplore: explore),
                      SizedBox(height: width < 600 ? 28 : 34),
                      LayoutBuilder(
                        key: shelf,
                        builder: (context, box) {
                          final narrow = box.maxWidth < 640;
                          final heading = Semantics(
                            header: true,
                            child: Text(
                              'Game library',
                              style: display(narrow ? 32 : 38),
                            ),
                          );
                          final field = TextField(
                            controller: search,
                            onChanged: (value) => setState(() => query = value),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Search games',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 20,
                                color: muted,
                              ),
                              hintStyle: const TextStyle(
                                fontSize: 14,
                                color: muted,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                              suffixIcon: query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        search.clear();
                                        setState(() => query = '');
                                      },
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                            ),
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (narrow) ...[
                                heading,
                                const SizedBox(height: 14),
                                field,
                              ] else
                                Row(
                                  children: [
                                    heading,
                                    const Spacer(),
                                    SizedBox(width: 235, child: field),
                                  ],
                                ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final f in ShelfFilter.values)
                                    _FilterPill(
                                      label: switch (f) {
                                        ShelfFilter.all => 'All games',
                                        ShelfFilter.individual => 'Individual',
                                        ShelfFilter.teams => 'Team games',
                                      },
                                      selected: filter == f,
                                      onTap: () => setState(() => filter = f),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Column(
                            children: [
                              Text('No games found', style: display(25)),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: clearFilters,
                                child: const Text('Clear search and filters'),
                              ),
                            ],
                          ),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, box) {
                            final cols = box.maxWidth >= 1040
                                ? 4
                                : box.maxWidth >= 750
                                ? 3
                                : box.maxWidth >= 314
                                ? 2
                                : 1;
                            final gap = box.maxWidth < 600 ? 12.0 : 18.0;
                            final tile =
                                (box.maxWidth - (cols - 1) * gap) / cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (final g in shown)
                                  SizedBox(
                                    width: tile,
                                    child: _GameTile(game: g),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 38),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Brand(small: true),
                            TextButton(
                              onPressed: () => showGuide(context),
                              child: const Text('How to play'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Navigation extends StatelessWidget {
  const _Navigation({required this.onHome});
  final VoidCallback onHome;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final desktop = box.maxWidth >= 670 * scale;
      final brand = InkWell(
        onTap: onHome,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Brand(small: !desktop),
        ),
      );
      final join = LobbyButton(
        'Join a room',
        Icons.meeting_room_outlined,
        () => showJoinRoom(context),
        tight: true,
        fill: Colors.transparent,
        foreground: ink,
        border: const Color(0xffcbbfc5),
      );
      if (!desktop) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [brand, join],
          ),
        );
      }
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Row(
          children: [
            brand,
            const Spacer(),
            TextButton.icon(
              onPressed: onHome,
              icon: const Icon(Icons.grid_view_rounded, size: 16),
              label: const Text('Game lobby'),
              style: TextButton.styleFrom(
                foregroundColor: plum,
                backgroundColor: const Color(0xffefe8eb),
                textStyle: const TextStyle(
                  fontFamily: 'DM Sans',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () => showGuide(context),
              style: TextButton.styleFrom(foregroundColor: muted),
              child: const Text('How to play'),
            ),
            const SizedBox(width: 22),
            Container(width: 1, height: 23, color: line),
            const SizedBox(width: 22),
            join,
          ],
        ),
      );
    },
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onExplore});
  final VoidCallback onExplore;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 730;
      final compact = box.maxWidth < 400;
      final titleSize = !wide
          ? (compact ? 45.0 : 52.0)
          : box.maxWidth >= 1100
          ? 64.0
          : 53.0;
      final words = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ExcludeSemantics(
            child: SizedBox(
              width: 104,
              height: 14,
              child: CustomPaint(painter: SuitFlourish()),
            ),
          ),
          SizedBox(height: wide ? 15 : 10),
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Chalo, taash ',
                    style: display(titleSize, color: paper),
                  ),
                  TextSpan(
                    text: 'khelein.',
                    style: display(titleSize, color: saffron, italic: true),
                  ),
                ],
              ),
              style: const TextStyle(height: 1.03),
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 410),
            child: const Text(
              'Your favourite Indian card games. Play solo or bring your toli to the table.',
              style: TextStyle(
                color: Color(0xfff3e7ed),
                fontSize: 17,
                height: 1.45,
              ),
            ),
          ),
          SizedBox(height: wide ? 24 : 18),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              LobbyButton(
                'Explore games',
                compact ? null : Icons.style_outlined,
                onExplore,
                fill: saffron,
                foreground: ink,
                tight: !wide,
              ),
              LobbyButton(
                'Create a room',
                compact ? null : Icons.group_add_outlined,
                () => showRoomSetup(context),
                fill: const Color(0xff51324a),
                foreground: paper,
                border: const Color(0xff947387),
                tight: !wide,
              ),
            ],
          ),
        ],
      );
      final art = Image.asset(
        'assets/card-fan.webp',
        excludeFromSemantics: true,
        fit: BoxFit.contain,
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: plum,
          borderRadius: BorderRadius.circular(18),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: CustomPaint(
            painter: const TablePrint(),
            child: wide
                ? Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Positioned(
                        top: 14,
                        bottom: 14,
                        right: box.maxWidth * .018,
                        width: box.maxWidth * .445,
                        child: art,
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          box.maxWidth * .045,
                          35,
                          box.maxWidth * .465,
                          35,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 230),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: words,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 23, 24, 0),
                        child: words,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          height: compact ? 152 : 177,
                          width: box.maxWidth * .80,
                          child: art,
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        backgroundColor: selected ? plum : paper,
        foregroundColor: selected ? paper : muted,
        shape: StadiumBorder(side: BorderSide(color: selected ? plum : line)),
        textStyle: const TextStyle(
          fontFamily: 'DM Sans',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Text(label),
    ),
  );
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game});
  final CardGame game;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final small = box.maxWidth < 205;
      return Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: line),
          borderRadius: BorderRadius.circular(13),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showGame(context, game),
          mouseCursor: SystemMouseCursors.click,
          child: Semantics(
            button: true,
            label: 'View ${game.name}, ${game.players} players',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 2.02,
                  child: Image.asset(
                    game.cover,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    small ? 10 : 16,
                    small ? 10 : 13,
                    small ? 9 : 14,
                    small ? 12 : 15,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(game.name, style: display(small ? 20 : 25)),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.people_outline,
                                  size: small ? 14 : 16,
                                  color: muted,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    '${game.players} players',
                                    style: TextStyle(
                                      fontSize: small ? 13 : 14,
                                      color: muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!small)
                        Container(
                          width: 31,
                          height: 31,
                          decoration: const BoxDecoration(
                            color: Color(0xfff4eeef),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: berry,
                            size: 20,
                          ),
                        ),
                    ],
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
