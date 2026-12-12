import 'package:material_ui/material_ui.dart';

import 'game_sound_stub.dart'
    if (dart.library.js_interop) 'game_sound_web.dart'
    as audio;

final _enabled = ValueNotifier<bool>(audio.readEnabled());

VoidCallback withClick(VoidCallback action) => () {
  if (_enabled.value) audio.play('button');
  action();
};

void playCardSound() {
  if (_enabled.value) audio.play('card');
}

class SoundEffectsButton extends StatelessWidget {
  const SoundEffectsButton({super.key, this.color});
  final Color? color;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _enabled,
    builder: (context, enabled, _) {
      final label = enabled ? 'Mute sound effects' : 'Enable sound effects';
      return Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: IconButton(
          icon: Icon(
            enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            color: color,
            size: 21,
            semanticLabel: label,
          ),
          onPressed: () {
            _enabled.value = !enabled;
            audio.saveEnabled(!enabled);
            if (!enabled) audio.play('button');
          },
        ),
      );
    },
  );
}
