import 'dart:convert';
import 'dart:io';

import 'package:blow_nights/services/gate_beacon.dart';
import 'package:flutter_test/flutter_test.dart';

/// Event that counts who leaves (tcs-gate docs/SALIDAS_BLUETOOTH.md): the code must be the one TCS Gate expects.
void main() {
  final now = DateTime.utc(2030, 1, 1, 20);
  final ms = now.millisecondsSinceEpoch;
  GateBeacon? make({String? id = 'pt_1', String? key = 'clave-de-prueba', bool counts = true, int? ends}) =>
      GateBeacon.of(gateTicketId: id, gateSecretKey: key, counts: counts, startsAt: ms, endsAt: ends ?? ms + 1000, title: 'Gala', now: now);

  test("the code is TCS Gate's ticketTag (value from its own code)", () {
    expect(GateBeacon.tagOf('pt_1', 'clave-de-prueba'), '6B86A41E464EE453');
  });

  test('only for an event that counts departures, until it ends and with the ticket key', () {
    expect(make()?.until, ms + 1000);
    expect(make(counts: false), isNull);
    expect(make(ends: ms), isNull);
    expect(make(key: null), isNull);
    expect(make(id: ''), isNull);
  });

  test('can be switched on from 3 hours before', () {
    expect(make()?.from, ms - 3 * 3600 * 1000);
  });

  test('the service advertises what the TCS Gate app scans for', () {
    final kt = File('android/app/src/main/kotlin/com/blownights/finder/gate/GateBeaconService.kt').readAsStringSync();
    expect(kt, contains('PREFIX = 0x5443534741544501L'));
  });

  test('every language has every text', () {
    final langs = Directory('assets/i18n_app').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
    Map<String, dynamic> texts(File f) => (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)['gate_beacon'] as Map<String, dynamic>;
    final keys = texts(langs.firstWhere((f) => f.path.endsWith('es.json'))).keys.toSet();
    for (final f in langs) {
      expect(texts(f).keys.toSet(), keys, reason: f.path);
    }
  });
}
