import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/i18n.dart';
import '../services/gate_beacon.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Under a TCS Gate ticket whose event counts who leaves: says what is sent and what happens 30 minutes after leaving,
/// and switches it on. It never starts by itself. It stays on when this closes: the notification, this button or the
/// end of the event stop it.
class GateBeaconCard extends StatefulWidget {
  final GateBeacon beacon;
  const GateBeaconCard({super.key, required this.beacon});

  @override
  State<GateBeaconCard> createState() => _GateBeaconCardState();
}

class _GateBeaconCardState extends State<GateBeaconCard> {
  GateBluetooth? _state;
  bool _on = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _look();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _look());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    final s = await GateBeacon.state();
    final on = await GateBeacon.current() == widget.beacon.tag;
    if (mounted) {
      setState(() {
        _state = s;
        _on = on && s == GateBluetooth.on;
      });
    }
  }

  Future<void> _start() async {
    final text = context.t('gate_beacon.notification');
    final off = context.t('gate_beacon.off');
    if (_state == GateBluetooth.denied && !await GateBeacon.ask()) {
      // Refused for good: Android no longer asks, only the app's settings can change it.
      await const MethodChannel('blownights/system').invokeMethod<void>('openAppSettings').catchError((Object _) {});
      return;
    }
    await widget.beacon.start(text: text, off: off); // with Bluetooth off, it begins when it's switched on
    if (await GateBeacon.state() == GateBluetooth.off) await GateBeacon.turnOn();
    await _look();
  }

  Future<void> _stop() async {
    await GateBeacon.stop();
    await _look();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return const SizedBox.shrink();
    final small = tw(12, color: Tw.inkSoft);
    if (state == GateBluetooth.none) return Text(context.t('gate_beacon.none'), textAlign: TextAlign.center, style: small);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (_on ? Tw.live : Tw.party).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (_on ? Tw.live : Tw.party).withValues(alpha: 0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(_on ? Icons.bluetooth_audio : Icons.bluetooth, size: 18, color: _on ? Tw.live : Tw.sun),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t(_on ? 'gate_beacon.title_on' : 'gate_beacon.title_off'), style: tw(14, weight: bold))),
        ]),
        const SizedBox(height: 8),
        Text(context.t('gate_beacon.body'), style: small),
        const SizedBox(height: 12),
        if (_on)
          TextButton(onPressed: _stop, child: Text(context.t('gate_beacon.off')))
        else if (widget.beacon.open)
          FilledButton(onPressed: _start, child: Text(context.t('gate_beacon.on')))
        else
          Text(context.t('gate_beacon.later'), textAlign: TextAlign.center, style: small),
      ]),
    );
  }
}
