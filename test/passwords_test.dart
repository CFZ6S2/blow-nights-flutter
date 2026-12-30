import 'package:blow_nights/i18n/i18n.dart';
import 'package:blow_nights/services/passwords.dart';
import 'package:blow_nights/widgets/password_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  test('generated passwords mix cases and digits, avoid look-alikes and do not repeat', () {
    final all = List.generate(500, (_) => generatePassword());
    for (final p in all) {
      expect(p, matches(RegExp(r'^([a-zA-Z2-9]{4}-){3}[a-zA-Z2-9]{4}$')));
      expect(p, matches(RegExp('[a-z]')));
      expect(p, matches(RegExp('[A-Z]')));
      expect(p, matches(RegExp('[0-9]')));
      expect(p, isNot(matches(RegExp('[lIO]'))));
    }
    expect(all.toSet().length, 500);
  });

  test('password reset: an email without an account is not revealed', () {
    expect(passwordResetFailure('user-not-found'), PasswordResetResult.sent);
    expect(passwordResetFailure('invalid-email'), PasswordResetResult.needEmail);
    expect(passwordResetFailure('too-many-requests'), PasswordResetResult.error);
  });

  Future<(TextEditingController, TextEditingController)> pump(WidgetTester tester, {bool suggest = false}) async {
    final password = TextEditingController(), confirm = TextEditingController();
    addTearDown(password.dispose);
    addTearDown(confirm.dispose);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => I18n(),
      child: MaterialApp(
        home: Scaffold(
          body: PasswordField(controller: password, confirm: confirm, suggest: suggest, decoration: const InputDecoration()),
        ),
      ),
    ));
    return (password, confirm);
  }

  bool hidden(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).obscureText;

  testWidgets('the eye shows and hides the password; signing in suggests nothing', (tester) async {
    await pump(tester);
    expect(hidden(tester), isTrue);
    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();
    expect(hidden(tester), isFalse);
    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pump();
    expect(hidden(tester), isTrue);
    expect(find.text('Sugerir contraseña segura'), findsNothing);
  });

  testWidgets('the suggestion fills in both fields, is visible and can be copied until it is edited', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    final (password, confirm) = await pump(tester, suggest: true);
    await tester.tap(find.text('Sugerir contraseña segura'));
    await tester.pump();
    expect(password.text, hasLength(19));
    expect(confirm.text, password.text);
    expect(hidden(tester), isFalse);
    await tester.tap(find.text('Copiar'));
    await tester.pump();
    expect(clipboard, password.text);
    expect(find.text('Copiada'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'otra');
    await tester.pump();
    expect(find.text('Copiada'), findsNothing);
  });
}
