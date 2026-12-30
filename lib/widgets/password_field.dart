import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/i18n.dart';
import '../services/passwords.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Password field with the eye to show it and, when creating one, the secure password suggestion.
/// Port of the web's components/PasswordInput.tsx.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// A password being created (its confirmation field too), not one to sign in with.
  final bool isNew;

  /// Only where a password is created: offers a secure one, which fills in this field and [confirm].
  final bool suggest;
  final TextEditingController? confirm;

  const PasswordField({
    super.key,
    required this.controller,
    required this.decoration,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.isNew = false,
    this.suggest = false,
    this.confirm,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;
  String _suggested = '';
  bool _copied = false;

  void _suggest() {
    final password = generatePassword();
    setState(() {
      _suggested = password;
      _copied = false;
      _visible = true;
    });
    widget.controller.text = password;
    widget.confirm?.text = password;
    widget.onChanged?.call(password);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.controller.text));
    if (mounted) setState(() => _copied = true);
  }

  Widget _action(String label, Color color, VoidCallback onPressed) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
        child: Text(label, style: tw(12, weight: FontWeight.w600, color: color)),
      );

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: !_visible,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: [widget.isNew || widget.suggest ? AutofillHints.newPassword : AutofillHints.password],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: tw(14),
      decoration: widget.decoration.copyWith(
        suffixIcon: IconButton(
          onPressed: () => setState(() => _visible = !_visible),
          tooltip: _visible ? context.t('password_hide', fallback: 'Ocultar contraseña') : context.t('password_show', fallback: 'Mostrar contraseña'),
          icon: Icon(_visible ? Icons.visibility_off : Icons.visibility, size: 20, color: Tw.inkDim),
        ),
      ),
    );
    if (!widget.suggest) return field;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      field,
      ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final showsSuggestion = _suggested.isNotEmpty && widget.controller.text == _suggested;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 12, children: [
              _action(context.t('password_suggest', fallback: 'Sugerir contraseña segura'), Tw.sun, _suggest),
              if (showsSuggestion)
                _action(_copied ? context.t('password_copied', fallback: 'Copiada') : context.t('password_copy', fallback: 'Copiar'), Tw.inkSoft, _copy),
            ]),
            if (showsSuggestion)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  context.t('password_suggest_hint', fallback: 'Guárdala antes de continuar: la necesitarás para entrar.'),
                  style: tw(12, color: Tw.inkSoft),
                ),
              ),
          ]);
        },
      ),
    ]);
  }
}
