import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../i18n/i18n.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Port of app/staff/page.tsx: where the venue staff accounts from before TCS Gate land. Tickets and drinks are read
/// by TCS Gate, so there is nothing to scan here.
class StaffMovedScreen extends StatelessWidget {
  const StaffMovedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.local_bar, size: 48, color: Tw.sun),
                const SizedBox(height: 16),
                Text(context.t('bar_moved_title', fallback: 'La barra ahora es TCS Gate'), textAlign: TextAlign.center, style: tw(24, weight: black)),
                const SizedBox(height: 8),
                Text(
                  context.t('bar_moved_text', fallback: 'Blow Nights ya no lee copas. Pide al local el enlace de barra de TCS Gate.'),
                  textAlign: TextAlign.center,
                  style: tw(14, color: Tw.inkSoft),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.read<AuthProvider>().logout(),
                  child: Text(context.t('staff_home.logout', fallback: 'Cerrar sesión'), style: tw(13, weight: bold, color: Tw.inkSoft)),
                ),
              ]),
            ),
          ),
        ),
      );
}
