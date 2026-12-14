import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game_sound.dart';

import 'design.dart';
import 'play_arena.dart';
import 'table_celebration.dart';
import 'table_music.dart';
import 'table_voice.dart';
import 'room_api.dart';

void openTable(
  BuildContext context,
  Future<TableConnection> Function() connect, {
  Seat? restoring,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LiveTable(connect: connect, restoring: restoring),
    ),
  );
}

class LiveTable extends StatefulWidget {
  final Future<TableConnection> Function() connect;
  final Seat? restoring;
  const LiveTable({super.key, required this.connect, this.restoring});
  @override
  State<LiveTable> createState() => _LiveTableState();
}

class _LiveTableState extends State<LiveTable> {
  Seat? seat;
  TableVoice? voice;
  Json? room;
  late final TableMusic music = TableMusic()..addListener(_musicChanged);
  int? celebratingDeal, pendingMoveRevision;
  void _musicChanged() {
    if (mounted) setState(() {});
  }

  bool busy = false, canLeave = false, asking = false;
  String? error;
  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    voice?.dispose();
    music.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.connect();
      if (!mounted) {
        return;
      }
      result.seat.save();
      seat = result.seat;
      room = result.room;
      voice?.dispose();
      voice = result.room['voiceAvailable'] == true ? TableVoice(result.seat) : null;
      music.start();
      unawaited(_listen(result.seat));
    } on RoomError catch (e) {
      if (e.status == 403 || e.status == 404) widget.restoring?.forget();
      error = e.message;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _accept(Json value) {
    if (!mounted || room == null || value['revision'] < room!['revision'])
      return;
    if (value['revision'] != room!['revision'] || error != null)
      setState(() {
        final match = value['match'];
        if (match?['over'] == true &&
            room?['match']?['over'] != true &&
            (match['result']?['winners'] as List?)?.contains(value['seat']) ==
                true) {
          celebratingDeal = value['deal'];
        } else if (match?['over'] != true) {
          celebratingDeal = null;
        }
        room = value;
        error = null;
      });
  }

  void _problem(RoomError e) {
    if (!mounted) return;
    if (e.status == 403 || e.status == 404) {
      music.stop();
      voice?.device.leave();
      seat?.forget();
      setState(() {
        room = null;
        seat = null;
        error = e.message;
      });
    } else if (e.message != error)
      setState(() => error = e.message);
  }

  Future<void> _listen(Seat current) async {
    while (mounted && seat == current && room != null && !canLeave) {
      final revision = room!['revision'] as int;
      try {
        final elapsed = Stopwatch()..start();
        final next = await RoomApi.watch(current, revision);
        if (!mounted || seat != current || canLeave) return;
        _accept(next);
        // Older servers return immediately. Keep their fallback polling paced.
        if (next['revision'] == revision && elapsed.elapsedMilliseconds < 300)
          await Future<void>.delayed(const Duration(milliseconds: 320));
      } on RoomError catch (e) {
        if (!mounted || seat != current || canLeave) return;
        _problem(e);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  Future<void> _send(String command, [Json data = const {}]) async {
    if (busy || room == null || seat == null) return;
    final revision = room!['revision'] as int;
    final isMove = command == 'move';
    if (isMove) {
      // The room stream may confirm a move before its POST has returned.
      if (pendingMoveRevision == revision) return;
      pendingMoveRevision = revision;
    } else {
      busy = true;
    }
    try {
      _accept(await RoomApi.send(seat!, command, revision, data));
    } on RoomError catch (e) {
      if (e.status != 409 || room?['revision'] == revision) _problem(e);
    } finally {
      if (isMove) {
        if (pendingMoveRevision == revision) pendingMoveRevision = null;
      } else {
        busy = false;
        if (mounted) setState(() {});
      }
    }
  }

  Future<void> _exit() async {
    if (asking || busy) return;
    final s = seat, r = room;
    if (s != null && r != null && r['match']?['over'] != true) {
      asking = true;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Leave the table?'),
          content: Text(
            r['quick'] == true && r['match'] == null ? 'Your spot in the quick match queue will open up.' : r['solo'] == true ? 'This solo deal will end.' : 'A computer player will cover your seat if the deal is in progress.',
          ),
          actions: [
            TextButton(
              onPressed: withClick(() => Navigator.pop(c, false)),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: withClick(() => Navigator.pop(c, true)),
              child: const Text('Leave table'),
            ),
          ],
        ),
      );
      asking = false;
      if (ok != true || !mounted) return;
    }
    if (s != null && r != null) {
      voice?.device.leave();
      setState(() => busy = true);
      try {
        await RoomApi.send(s, 'leave', r['revision']);
      } on RoomError catch (e) {
        if (e.status != 404 && e.status != 403) {
          if (mounted)
            setState(() {
              error = e.message;
              busy = false;
            });
          return;
        }
      }
      s.forget();
    }
    if (!mounted) return;
    music.stop();
    setState(() => canLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Copied')));
    } catch (_) {
      if (mounted)
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Room invitation'),
            content: SelectableText(value),
            actions: [
              TextButton(
                onPressed: withClick(() => Navigator.pop(c)),
                child: const Text('Close'),
              ),
            ],
          ),
        );
    }
  }

  void _rules() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(room!['title'] + ' rules', style: display(26)),
      content: Text(room!['rules'], style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(
          onPressed: withClick(() => Navigator.pop(c)),
          child: const Text('Back to table'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final r = room;
    return PopScope(
      canPop: canLeave || r == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: r == null ? paper : const Color(0xff142f3c),
        body: SafeArea(
          child: r == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (busy) ...[
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        const Text('Opening your table…'),
                      ] else ...[
                        Text(error ?? 'Table closed'),
                        TextButton(
                          onPressed: withClick(_connect),
                          child: const Text('Try again'),
                        ),
                        TextButton(
                          onPressed: withClick(_exit),
                          child: const Text('Back to lobby'),
                        ),
                      ],
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    final sideways =
                        box.maxWidth < box.maxHeight && box.maxWidth < 700;
                    return RotatedBox(
                      quarterTurns: sideways ? 1 : 0,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PlayArena(
                            room: r,
                            voice: voice,
                            sideways: sideways,
                            busy: busy,
                            error: error,
                            musicOn: music.playing,
                            hasMusic: music.supported,
                            leave: _exit,
                            rules: _rules,
                            toggleMusic: music.toggle,
                            copy: _copy,
                            move: (id) => _send('move', {'action': id}),
                            sit: (i) => _send('sit', {'seat': i}),
                            start: () => _send('start'),
                            again: () => _send('again'),
                          ),
                          if (celebratingDeal != null &&
                              celebratingDeal == r['deal'] &&
                              !MediaQuery.disableAnimationsOf(context))
                            TableCelebration(key: ValueKey(celebratingDeal)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
