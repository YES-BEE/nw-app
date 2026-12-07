import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/domain/credential_policy.dart';

import '../../support/auth_fakes.dart';

void main() {
  test(
    'PIN factories apply four ASCII digits to login, current and new credentials',
    () {
      final policy = CredentialPolicy.fromJson(testCredentialPolicy());
      expect(policy.newCredential.accepts('0012'), isTrue);
      for (final value in [
        '123',
        '12345',
        'abcd',
        '\u0661\u0662\u0663\u0664',
        ' 1234 ',
      ]) {
        expect(policy.newCredential.accepts(value), isFalse);
        expect(policy.existingCredential.accepts(value), isFalse);
      }
      expect(policy.existingCredential.accepts(' Old password '), isFalse);
      expect(policy.existingCredential.accepts('0012'), isTrue);
      expect(policy.existingCredential.accepts('   '), isFalse);
    },
  );

  test('password bounds count Unicode code points without normalization', () {
    final policy = CredentialPolicy.fromJson(
      testCredentialPolicy(mode: 'PASSWORD', min: 3, max: 5),
    );
    expect(policy.newCredential.accepts('\u{1f600}\u{1f600}'), isFalse);
    expect(policy.newCredential.accepts(' \u{1f600} '), isTrue);
    expect(policy.newCredential.accepts('abcdef'), isFalse);
    expect(policy.newCredential.accepts('     '), isFalse);
  });

  test(
    'malformed or unsupported policies are rejected without a PIN fallback',
    () {
      final base = testCredentialPolicy();
      for (final key in base.keys) {
        final missing = {...base}..remove(key);
        expect(
          () => CredentialPolicy.fromJson(missing),
          throwsA(isA<ApiFailure>()),
        );
      }
      for (final overrides in <Map<String, Object?>>[
        {'mode': 'UNKNOWN'},
        {'minLength': '4'},
        {'maxLength': 1025},
        {'digitsOnly': false},
        {'minLength': 5},
        {'policyVersion': ''},
        {'preserveWhitespace': false},
        {'lengthUnit': 'UTF16'},
        {
          'existingCredential': {
            'minLength': 1,
            'maxLength': 1024,
            'digitsOnly': false,
          },
        },
      ]) {
        expect(
          () => CredentialPolicy.fromJson({...base, ...overrides}),
          throwsA(isA<ApiFailure>()),
        );
      }
    },
  );
}
