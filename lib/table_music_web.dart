import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

class TableMusic extends ChangeNotifier {
  static const _key = 'taashtoli.table.music';
  final _audio = web.HTMLAudioElement();
  late final JSFunction _visibility;
  bool _enabled = true, _closed = false;
  int _attempt = 0;
  bool playing = false;
  bool get supported => true;

  TableMusic() {
    try {
      _enabled = web.window.localStorage.getItem(_key) != 'off';
    } catch (_) {}
    _audio.preload = 'none';
    _audio.src = Uri.base.resolve('table-music.m4a').toString();
    _audio.loop = true;
    _audio.volume = .24;
    _visibility = ((web.Event event) {
      _sync();
    }).toJS;
    web.document.addEventListener('visibilitychange', _visibility);
  }
  void start() => unawaited(_sync());
  void stop() {
    _enabled = false;
    unawaited(_sync());
  }

  void toggle() {
    _enabled = !playing;
    try {
      web.window.localStorage.setItem(_key, _enabled ? 'on' : 'off');
    } catch (_) {}
    unawaited(_sync());
  }

  Future<void> _sync() async {
    final request = ++_attempt;
    var audible = false;
    if (_enabled && !web.document.hidden && !_closed) {
      try {
        await _audio.play().toDart;
        audible = true;
      } catch (_) {
        // Browsers may require a fresh tap after restoring a saved seat.
      }
    } else {
      _audio.pause();
    }
    if (!_closed && request == _attempt && playing != audible) {
      playing = audible;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _attempt++;
    web.document.removeEventListener('visibilitychange', _visibility);
    _audio.pause();
    _audio.removeAttribute('src');
    _audio.load();
    super.dispose();
  }
}
