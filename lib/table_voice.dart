import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'room_api.dart';
import 'voice_stub.dart' if (dart.library.js_interop) 'voice_web.dart';

class TableVoice extends ValueNotifier<Json> {
  late final VoiceDevice device;
  bool _disposed = false;
  TableVoice(Seat seat) : super({'phase': 'off'}) {
    device = VoiceDevice(
      RoomApi.endpoint('/${seat.code}/voice').toString(),
      seat.token,
      (s) {
        if (!_disposed) value = jsonDecode(s) as Json;
      },
    );
  }
  @override
  void dispose() {
    _disposed = true;
    device.leave();
    super.dispose();
  }
}

Widget _voiceButton(
  String label,
  IconData icon,
  VoidCallback action, {
  Color? color,
}) => Tooltip(
  message: label,
  excludeFromSemantics: true,
  child: IconButton(
    onPressed: action,
    icon: Icon(icon, color: color, semanticLabel: label),
  ),
);

class VoiceControls extends StatelessWidget {
  const VoiceControls(this.voice, {super.key});
  final TableVoice voice;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Json>(
    valueListenable: voice,
    builder: (context, state, _) {
      final joined = state['phase'] == 'joined';
      final muted = state['muted'] == true;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (joined)
            _voiceButton(
              muted ? 'Unmute microphone' : 'Mute microphone',
              muted ? Icons.mic_off : Icons.mic,
              voice.device.mute,
              color: muted ? Colors.white : const Color(0xffffcf67),
            ),
          _voiceButton(
            'Table voice',
            Icons.headset_mic_outlined,
            () => showDialog<void>(
              context: context,
              builder: (_) => _VoicePanel(voice),
            ),
            color: joined ? const Color(0xffffcf67) : Colors.white,
          ),
        ],
      );
    },
  );
}

class _VoicePanel extends StatelessWidget {
  const _VoicePanel(this.voice);
  final TableVoice voice;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Json>(
    valueListenable: voice,
    builder: (context, state, _) {
      final joined = state['phase'] == 'joined',
          joining = state['phase'] == 'joining';
      final people = objects(state['people']);
      return AlertDialog(
        scrollable: true,
        title: const Text('Table voice'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                joined
                    ? '${people.length} in voice'
                    : joining
                    ? 'Connecting your microphone…'
                    : 'Talk with players at this table. Join to turn on your microphone.',
              ),
              if ((state['error'] ?? '') != '')
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      state['error'],
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              for (final p in people)
                Builder(
                  builder: (_) {
                    final you = p['id'] == state['you'];
                    final silenced = (state['silenced'] as List).contains(
                      p['id'],
                    );
                    final micOff = you
                        ? state['muted'] == true
                        : p['muted'] == true;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        micOff ? Icons.mic_off : Icons.mic_outlined,
                      ),
                      title: Text("${p['name']}${you ? ' (you)' : ''}"),
                      subtitle: Text(
                        silenced
                            ? 'Muted for you'
                            : micOff
                            ? 'Mic muted'
                            : 'Mic on',
                      ),
                      trailing: you
                          ? null
                          : IconButton(
                              tooltip:
                                  "${silenced ? 'Hear' : 'Silence'} ${p['name']}",
                              icon: Icon(
                                silenced
                                    ? Icons.volume_off
                                    : Icons.volume_up_outlined,
                              ),
                              onPressed: () => voice.device.silence(p['id']),
                            ),
                    );
                  },
                ),
              if (state['suspended'] == true)
                TextButton(
                  onPressed: voice.device.resume,
                  child: const Text('Resume audio'),
                ),
              const SizedBox(height: 10),
              if (joined)
                FilledButton.icon(
                  onPressed: voice.device.mute,
                  icon: Icon(
                    state['muted'] == true ? Icons.mic : Icons.mic_off,
                  ),
                  label: Text(
                    state['muted'] == true ? 'Unmute mic' : 'Mute mic',
                  ),
                )
              else if (!joining)
                FilledButton.icon(
                  onPressed: voice.device.join,
                  icon: const Icon(Icons.mic),
                  label: const Text('Join voice'),
                ),
              if (joined || joining)
                TextButton(
                  onPressed: voice.device.leave,
                  child: Text(joining ? 'Cancel connection' : 'Leave voice'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to table'),
          ),
        ],
      );
    },
  );
}
