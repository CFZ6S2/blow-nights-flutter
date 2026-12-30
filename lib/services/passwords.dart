import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';

// Same rules as the web's lib/password.ts: no look-alike characters (0/O, 1/l/I), so it can also be typed by hand.
const _alphabet = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// 16 random characters in four groups (xxxx-xxxx-xxxx-xxxx) with lower case, upper case and digits.
String generatePassword() {
  final random = Random.secure();
  String chars;
  do {
    chars = List.generate(16, (_) => _alphabet[random.nextInt(_alphabet.length)]).join();
  } while (!chars.contains(RegExp('[a-z]')) || !chars.contains(RegExp('[A-Z]')) || !chars.contains(RegExp('[0-9]')));
  return [for (var i = 0; i < 16; i += 4) chars.substring(i, i + 4)].join('-');
}

enum PasswordResetResult { sent, needEmail, error }

/// An address without an account counts as sent, so the form never reveals who has one.
PasswordResetResult passwordResetFailure(String code) => switch (code) {
      'user-not-found' => PasswordResetResult.sent,
      'invalid-email' || 'missing-email' => PasswordResetResult.needEmail,
      _ => PasswordResetResult.error,
    };

/// Emails a link to set a new password. Port of the web's lib/passwordReset.ts.
Future<PasswordResetResult> requestPasswordReset(String email, String language) async {
  if (email.trim().isEmpty) return PasswordResetResult.needEmail;
  try {
    await FirebaseAuth.instance.setLanguageCode(language);
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
    return PasswordResetResult.sent;
  } on FirebaseAuthException catch (e) {
    return passwordResetFailure(e.code);
  } catch (_) {
    return PasswordResetResult.error;
  }
}
