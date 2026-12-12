import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _key = 'taashtoli.sound.effects';
final _voices = <String, List<web.HTMLAudioElement>>{};

bool readEnabled() {
  try {
    return web.window.localStorage.getItem(_key) != 'off';
  } catch (_) {
    return true;
  }
}

void saveEnabled(bool enabled) {
  try {
    web.window.localStorage.setItem(_key, enabled ? 'on' : 'off');
  } catch (_) {}
  if (!enabled) {
    for (final pool in _voices.values) {
      for (final voice in pool) {
        voice.pause();
      }
    }
  }
}

void play(String cue) {
  if (web.document.hidden) return;
  // Start directly inside the player's gesture so mobile browsers permit audio.
  try {
    final pool = _voices.putIfAbsent(cue, () => []);
    var voice = pool.where((a) => a.paused || a.ended).firstOrNull;
    if (voice == null && pool.length < 3) {
      voice = web.HTMLAudioElement()
        ..src = Uri.base.resolve('sounds/$cue.wav').toString();
      pool.add(voice);
    }
    voice ??= pool.first;
    voice.currentTime = 0;
    unawaited(voice.play().toDart.then<void>((_) {}, onError: (Object _) {}));
  } catch (_) {
    // A disabled audio device must never interrupt a move.
  }
}
