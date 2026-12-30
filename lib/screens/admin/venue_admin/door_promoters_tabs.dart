import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/admin_ui.dart';
import '../../../widgets/common.dart';
import 'staff_invite_panel.dart';

const _panel = Color(0xFF11131F);
const _panelBorder = Color(0xFF23273F);
const _row = Color(0xFF1C1F38);
const _rowBorder = Color(0xFF3B3F68);
const _formBg = Color(0xFF07080D);
const _formBorder = Color(0xFF2B2F52);

InputDecoration _fieldDeco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: tw(14, color: Tw.inkDim),
      isDense: true,
      filled: true,
      fillColor: _row,
      contentPadding: const EdgeInsets.all(10),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.transparent)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Tw.party)),
    );

/// Port of components/venue-admin/DoorTab.tsx: quick bar staff invites + named accounts.
/// The door is TCS Gate's: no door links or door accounts here.
class DoorTab extends StatefulWidget {
  final String venueId;
  const DoorTab({super.key, required this.venueId});

  @override
  State<DoorTab> createState() => _DoorTabState();
}

class _DoorTabState extends State<DoorTab> {
  final _db = FirebaseFirestore.instance;
  List<Map<String, dynamic>> _employees = [];
  bool _loading = true;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  I18n get _i18n => context.read<I18n>();

  @override
  void initState() {
    super.initState();
    _fetchEmployees();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _fetchEmployees() async {
    setState(() => _loading = true);
    try {
      final s = await _db.collection('venues/${widget.venueId}/employees').get();
      if (mounted) setState(() => _employees = [for (final d in s.docs) {'id': d.id, ...d.data()}]);
    } catch (e) {
      debugPrint('$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add() async {
    if (_name.text.isEmpty || !_email.text.contains('@') || _password.text.length < 6) return;
    try {
      await callFn('createDoorEmployee', {'venueId': widget.venueId, 'email': _email.text, 'password': _password.text, 'name': _name.text});
      _name.clear();
      _email.clear();
      _password.clear();
      _fetchEmployees();
    } catch (_) {
      if (mounted) showToast(context, _i18n.t('door_tab.error_add'), error: true);
    }
  }

  Future<void> _toggle(String uid, bool active) async {
    try {
      await callFn(active ? 'revokeDoorEmployee' : 'reactivateDoorEmployee', {'venueId': widget.venueId, 'uid': uid});
      _fetchEmployees();
    } catch (_) {
      if (mounted) showToast(context, _i18n.t('door_tab.error_toggle'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StaffInvitePanel(venueId: widget.venueId, onChanged: _fetchEmployees),
        const SizedBox(height: 24),
        AdminCard(
          radius: 16,
          color: _panel,
          borderColor: _panelBorder,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('door_tab.employees_section_title', fallback: 'Cuentas Nominales de Puerta'), style: tw(20, weight: bold)),
            Text(
              context.t('door_tab.employees_section_desc',
                  fallback: 'Opcional: Crea cuentas con email y contraseña para tus empleados si prefieres auditoría nominal de accesos.'),
              style: tw(12, color: Tw.inkSoft),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _formBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _formBorder)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(controller: _name, style: tw(14), decoration: _fieldDeco(context.t('door_tab.name_placeholder'))),
                const SizedBox(height: 8),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  style: tw(14),
                  decoration: _fieldDeco(context.t('door_tab.email_placeholder')),
                ),
                const SizedBox(height: 8),
                TextField(controller: _password, obscureText: true, style: tw(14), decoration: _fieldDeco(context.t('door_tab.password_placeholder'))),
                const SizedBox(height: 8),
                AdminButton(label: context.t('door_tab.add'), expand: true, padding: const EdgeInsets.symmetric(vertical: 12), onTap: _add),
              ]),
            ),
            const SizedBox(height: 24),
            if (_loading)
              Text(context.t('door_tab.loading'), style: tw(12, color: Tw.inkDim))
            else ...[
              for (final emp in _employees)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: _row, borderRadius: BorderRadius.circular(12), border: Border.all(color: _rowBorder)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '${emp['name'] ?? ''} ', style: tw(14, weight: bold)),
                          TextSpan(
                              text: '(${emp['email'] ?? context.t('staff_invite.joined_by_invite', fallback: 'Alta por invitación')})',
                              style: tw(12, color: Tw.inkSoft)),
                        ])),
                        if (emp['scopes'] is List)
                          Text(
                            [
                              for (final sc in emp['scopes'] as List)
                                sc == 'door'
                                    ? context.t('staff_invite.scope_door', fallback: 'Puerta (entradas)')
                                    : context.t('staff_invite.scope_bar', fallback: 'Barra (consumiciones)'),
                            ].join(' · '),
                            style: tw(10, color: Tw.inkSoft),
                          ),
                        const SizedBox(height: 2),
                        Label(emp['active'] == true ? context.t('door_tab.active_status') : context.t('door_tab.revoked_status'),
                            color: emp['active'] == true ? Tw.live : Tw.red400, tracking: 0),
                      ]),
                    ),
                    AdminButton(
                      label: emp['active'] == true ? context.t('door_tab.revoke_access') : context.t('door_tab.reactivate'),
                      color: emp['active'] == true ? Tw.red400 : Tw.live,
                      outlined: true,
                      onTap: () => _toggle(emp['id'] as String, emp['active'] == true),
                    ),
                  ]),
                ),
              if (_employees.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(context.t('door_tab.empty', fallback: 'No hay empleados registrados.'), textAlign: TextAlign.center, style: tw(14, color: Tw.inkDim)),
                ),
            ],
          ]),
        ),
      ]);
}

/// Port of components/venue-admin/PromotersTab.tsx
class PromotersTab extends StatefulWidget {
  final String venueId;
  const PromotersTab({super.key, required this.venueId});

  @override
  State<PromotersTab> createState() => _PromotersTabState();
}

class _PromotersTabState extends State<PromotersTab> {
  List<Map<String, dynamic>> _promoters = [];
  bool _loading = true;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _commission = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _commission.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final s = await FirebaseFirestore.instance.collection('venues/${widget.venueId}/promoters').get();
      if (mounted) setState(() => _promoters = [for (final d in s.docs) {'id': d.id, ...d.data()}]);
    } catch (e) {
      debugPrint('$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add() async {
    final commission = num.tryParse(_commission.text);
    if (_name.text.isEmpty || !_email.text.contains('@') || commission == null || commission < 0 || commission > 100) return;
    try {
      await callFn('createVenuePromoter', {'venueId': widget.venueId, 'email': _email.text, 'name': _name.text, 'commission': commission});
      _name.clear();
      _email.clear();
      _commission.text = '10';
      _fetch();
    } catch (_) {
      if (mounted) showToast(context, context.read<I18n>().t('promoters_tab.error_add'), error: true);
    }
  }

  Future<void> _toggle(String uid, bool active) async {
    try {
      await callFn('toggleVenuePromoter', {'venueId': widget.venueId, 'uid': uid, 'active': !active});
      _fetch();
    } catch (_) {
      if (mounted) showToast(context, context.read<I18n>().t('promoters_tab.error_toggle'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => AdminCard(
        radius: 16,
        color: _panel,
        borderColor: _panelBorder,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t('promoters_tab.title'), style: tw(20, weight: bold)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _formBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _formBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _name, style: tw(14), decoration: _fieldDeco(context.t('promoters_tab.name_placeholder'))),
              const SizedBox(height: 8),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                style: tw(14),
                decoration: _fieldDeco(context.t('promoters_tab.email_placeholder')),
              ),
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(
                  width: 128,
                  child: TextField(
                    controller: _commission,
                    keyboardType: TextInputType.number,
                    style: tw(14),
                    decoration: _fieldDeco(context.t('promoters_tab.commission_placeholder')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AdminButton(
                    label: context.t('promoters_tab.invite'),
                    color: Tw.purple500,
                    expand: true,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    onTap: _add,
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 24),
          if (_loading)
            Text(context.t('promoters_tab.loading'), style: tw(14))
          else ...[
            for (final p in _promoters)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: _row, borderRadius: BorderRadius.circular(8), border: Border.all(color: _rowBorder)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: '${p['name'] ?? ''} ', style: tw(15, weight: bold)),
                        TextSpan(text: '(${p['email'] ?? ''})', style: tw(12, color: Tw.inkSoft)),
                      ])),
                      const SizedBox(height: 4),
                      Wrap(spacing: 16, children: [
                        Text('${context.t('promoters_tab.commission')}: ${p['commission']}%', style: tw(12, weight: black, color: Tw.live)),
                        Text('${context.t('promoters_tab.sales')}: ${(p['stats'] as Map?)?['sales'] ?? 0}', style: tw(12, color: Tw.inkSoft)),
                        Text('${context.t('promoters_tab.code')}: ${p['code'] ?? ''}', style: tw(12, weight: black, color: Tw.sun)),
                      ]),
                    ]),
                  ),
                  TextButton(
                    onPressed: () => _toggle(p['id'] as String, p['active'] == true),
                    child: Text(p['active'] == true ? context.t('promoters_tab.deactivate') : context.t('promoters_tab.activate'),
                        style: tw(12, weight: bold)),
                  ),
                ]),
              ),
            if (_promoters.isEmpty) Text(context.t('promoters_tab.empty'), style: tw(14, color: Tw.inkDim)),
          ],
        ]),
      );
}
