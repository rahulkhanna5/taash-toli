import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'seat_storage.dart';

typedef Json = Map<String, dynamic>;
List<Json> objects(dynamic value) => (value as List? ?? const []).cast<Json>();

class RoomError implements Exception {
  final String message;
  final int status;
  const RoomError(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

class Seat {
  final String code, token;
  const Seat(this.code, this.token);
  static Seat? restore() {
    try {
      final obj = jsonDecode(readSeat() ?? 'null');
      return obj == null ? null : Seat(obj['code'], obj['token']);
    } catch (_) {
      writeSeat(null);
      return null;
    }
  }

  void save() => writeSeat(jsonEncode({'code': code, 'token': token}));
  void forget() {
    if (restore()?.token == token) writeSeat(null);
  }
}

class TableConnection {
  final Seat seat;
  final Json room;
  const TableConnection(this.seat, this.room);
}

class RoomApi {
  static Uri endpoint(String suffix) {
    const override = String.fromEnvironment('TAASH_API_ORIGIN');
    final base = override.isEmpty ? Uri.base : Uri.parse(override);
    return base.resolve('/api/rooms' + suffix);
  }

  static Future<Json> _request(String suffix, {Json? body, Seat? seat}) async {
    final uri = endpoint(suffix);
    final headers = {
      'Content-Type': 'application/json',
      if (seat != null) 'Authorization': 'Bearer ' + seat.token,
    };
    try {
      final response =
          await (body == null
                  ? http.get(uri, headers: headers)
                  : http.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(const Duration(seconds: 10));
      final value = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      if (response.statusCode >= 400)
        throw RoomError(
          value['error'] ?? 'Please try again.',
          response.statusCode,
        );
      final snapshot = (value['room'] ?? value) as Json;
      final deadline = snapshot['turnDeadline'],
          serverNow = snapshot['serverNow'];
      if (deadline is int && serverNow is int) {
        snapshot['localDeadline'] =
            DateTime.now().millisecondsSinceEpoch + deadline - serverNow;
      }
      return value;
    } on RoomError {
      rethrow;
    } on TimeoutException {
      throw const RoomError(
        'The table took too long to reply. Please try again.',
      );
    } catch (_) {
      throw const RoomError(
        'Could not reach the game server. Check your connection and try again.',
      );
    }
  }

  static Future<TableConnection> _connect(String path, Json body) async {
    final data = await _request(path, body: body), room = data['room'] as Json;
    final seat = Seat(room['code'], data['token']);
    return TableConnection(seat, room);
  }

  static Future<TableConnection> create(String game, {bool solo = false}) =>
      _connect('', {'game': game, 'solo': solo});
  static Future<TableConnection> quickThulla() =>
      _connect('', {'game': 'pabi', 'mode': 'quick'});
  static Future<TableConnection> join(String code) =>
      _connect('/' + Uri.encodeComponent(code) + '/join', {});
  static Future<TableConnection> resume(Seat s) async =>
      TableConnection(s, await read(s));
  static Future<Json> read(Seat s) => _request('/' + s.code, seat: s);
  static Future<Json> watch(Seat s, int revision) =>
      _request('/' + s.code + '?after=' + revision.toString(), seat: s);
  static Future<Json> send(
    Seat s,
    String command,
    int revision, [
    Json extra = const {},
  ]) => _request(
    '/' + s.code + '/' + command,
    seat: s,
    body: {'revision': revision, ...extra},
  );
}
