import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// none: this phone can't advertise, or isn't Android. denied: permission missing. off: Bluetooth is off.
enum GateBluetooth { none, denied, off, on }

/// What the phone of someone with a TCS Gate ticket advertises during an event that counts who leaves: the venue's
/// phones pick it up, and TCS Gate frees the spot 30 minutes after they've gone (tcs-gate docs/SALIDAS_BLUETOOTH.md).
/// Nothing is sent until the person switches it on. The Android side is android/.../gate/GateBeaconService.kt.
class GateBeacon {
  final String tag;
  final int from, until;
  final String title;
  const GateBeacon._(this.tag, this.from, this.until, this.title);

  static const _hour = 3600 * 1000;

  /// From this long before the start it can be switched on: earlier it would only use battery.
  static const _before = 3 * _hour;

  /// Same as ticketTag in tcs-gate functions/lib/presence.js.
  static String tagOf(String gateTicketId, String gateSecretKey) =>
      Hmac(sha256, utf8.encode(gateSecretKey)).convert(utf8.encode('ble:$gateTicketId')).toString().substring(0, 16).toUpperCase();

  /// null when there is nothing to advertise: the event doesn't count departures, is over, or the ticket has no key.
  static GateBeacon? of({required String? gateTicketId, required String? gateSecretKey, required bool counts, int? startsAt, int? endsAt, String title = '', DateTime? now}) {
    final t = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (!counts || gateTicketId == null || gateTicketId.isEmpty || gateSecretKey == null || gateSecretKey.isEmpty || endsAt == null || endsAt <= t) return null;
    return GateBeacon._(tagOf(gateTicketId, gateSecretKey), (startsAt ?? t) - _before, endsAt, title);
  }

  bool get open => DateTime.now().millisecondsSinceEpoch >= from;

  static const _channel = MethodChannel('blownights/gate_beacon');

  static Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    if (kIsWeb) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } catch (_) {
      return null; // no such channel off Android
    }
  }

  static Future<GateBluetooth> state() async => GateBluetooth.values.asNameMap()[await _call<String>('state')] ?? GateBluetooth.none;
  static Future<bool> ask() async => await _call<bool>('ask') ?? false;
  static Future<void> turnOn() => _call<void>('turnOn');
  static Future<String?> current() => _call<String>('current');
  static Future<void> stop() => _call<void>('stop');

  /// [text] and [off]: the ongoing notification's line and its button.
  Future<bool> start({required String text, required String off}) async =>
      await _call<bool>('start', {'tag': tag, 'until': until, 'title': title, 'text': text, 'off': off}) ?? false;
}
