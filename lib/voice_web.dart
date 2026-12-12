import 'dart:js_interop';

@JS('createTableVoice')
external _Call _create(JSString url, JSString token, JSFunction changed);

extension type _Call(JSObject _) implements JSObject {
  external void join();
  external void leave();
  external void mute();
  external void silence(JSNumber id);
  external void resume();
}

class VoiceDevice {
  final String url, token;
  final void Function(String) changed;
  _Call? _call;
  VoiceDevice(this.url, this.token, this.changed);
  void join() {
    try {
      _call ??= _create(
        url.toJS,
        token.toJS,
        ((JSString json) => changed(json.toDart)).toJS,
      );
      _call!.join();
    } catch (_) {
      changed(
        '{"phase":"off","error":"Voice could not load. Refresh the game and try again."}',
      );
    }
  }

  void leave() => _call?.leave();
  void mute() => _call?.mute();
  void silence(int id) => _call?.silence(id.toJS);
  void resume() => _call?.resume();
}
