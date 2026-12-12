import 'dart:convert';

class VoiceDevice {
  final void Function(String) changed;
  VoiceDevice(String url, String token, this.changed);
  void join() => changed(
    jsonEncode({
      'phase': 'off',
      'error': 'Open the web game to use table voice.',
    }),
  );
  void leave() {}
  void mute() {}
  void silence(int id) {}
  void resume() {}
}
