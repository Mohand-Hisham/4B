import 'package:fourb_domain/fourb_domain.dart';
import 'package:test/test.dart';

void main() {
  group('EgyptianMobile', () {
    test('reads the ways people write a number', () {
      for (final text in [
        '01012345678',
        '1012345678',
        '010 1234 5678',
        '010-1234-5678',
        '+201012345678',
        '+20 10 1234 5678',
        '00201012345678',
        '201012345678',
        '٠١٠١٢٣٤٥٦٧٨',
        '۰۱۰۱۲۳۴۵۶۷۸',
        ' 01012345678 ',
      ]) {
        expect(
          EgyptianMobile.tryParse(text)?.digits,
          '201012345678',
          reason: text,
        );
      }
    });

    test('accepts all four operators and nothing else', () {
      for (final prefix in ['010', '011', '012', '015']) {
        expect(EgyptianMobile.tryParse('${prefix}12345678'), isNotNull);
      }
      for (final text in [
        '', '01312345678', '0221234567', '0101234567', '010123456789', //
        '+16505550100', 'abc', '010123a5678', '+0101012345678', '٠١٠',
      ]) {
        expect(EgyptianMobile.tryParse(text), isNull, reason: text);
      }
    });

    test('shows the number for reading, and hides it from logs', () {
      final phone = EgyptianMobile.tryParse('01012345678')!;
      expect(phone.display, '+20 10 1234 5678');
      expect('$phone', isNot(contains('1234')));
      expect(phone, EgyptianMobile.tryParse('+201012345678'));
    });
  });

  test('a login code is six digits, in any script', () {
    expect(parseLoginCode('123456'), '123456');
    expect(parseLoginCode(' ١٢٣ ٤٥٦ '), '123456');
    for (final text in ['', '12345', '1234567', '12345a']) {
      expect(parseLoginCode(text), isNull, reason: text);
    }
  });

  group('Account', () {
    Account account({
      String? name = 'Mona',
      AccountStatus? rider,
      AccountStatus? driver,
      bool consent = false,
    }) => Account(
      displayName: name,
      riderStatus: rider,
      driverStatus: driver,
      consentRequired: consent,
      termsVersion: 't',
      privacyVersion: 'p',
    );

    test('decides what each app shows', () {
      const active = AccountStatus.active;
      const suspended = AccountStatus.suspended;
      final rider = account(rider: active);
      expect(rider.stageIn(AccountApp.rider), AccountStage.ready);
      expect(rider.stageIn(AccountApp.driver), AccountStage.registration);
      expect(
        account(rider: active, consent: true).stageIn(AccountApp.rider),
        AccountStage.registration,
      );
      expect(
        account(rider: suspended, consent: true).stageIn(AccountApp.rider),
        AccountStage.suspended,
      );
      // Already registered here, so a suspension elsewhere changes nothing...
      expect(
        account(rider: suspended, driver: active).stageIn(AccountApp.driver),
        AccountStage.ready,
      );
      expect(
        account(rider: suspended).stageIn(AccountApp.driver),
        AccountStage.suspended,
      );
      expect(
        account(name: null).stageIn(AccountApp.rider),
        AccountStage.registration,
      );
    });
  });

  test('a name needs 2 to 60 characters after tidying', () {
    expect(tidyDisplayName('  منى   علي '), 'منى علي');
    expect(tidyDisplayName('M'), isNull);
    expect(tidyDisplayName('m' * 61), isNull);
    expect(tidyDisplayName('Mona\u202Eevil'), isNull);
    for (final hidden in ['\u061C', '\u200B', '\u200D', '\u2060']) {
      expect(tidyDisplayName('Mo${hidden}na'), isNull);
    }
    // An invisible space becomes an ordinary one.
    expect(tidyDisplayName('Mo\uFEFFna'), 'Mo na');
    expect(tidyDisplayName('123'), isNull);
    expect(tidyDisplayName('...'), isNull);
  });
}
