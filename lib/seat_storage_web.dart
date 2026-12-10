import 'package:web/web.dart' as web;

const _key = 'taashtoli.seat.v1';
String? readSeat() {
  try {
    return web.window.sessionStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

void writeSeat(String? value) {
  try {
    if (value == null) {
      web.window.sessionStorage.removeItem(_key);
    } else {
      web.window.sessionStorage.setItem(_key, value);
    }
  } catch (_) {}
}
