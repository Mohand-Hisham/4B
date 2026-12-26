import 'dart:async';

import 'package:fourb_domain/fourb_domain.dart';

Account testAccount({
  String? name = 'Mona Ali',
  AccountStatus? rider = AccountStatus.active,
  AccountStatus? driver = AccountStatus.active,
  bool consentRequired = false,
}) => Account(
  displayName: name,
  riderStatus: rider,
  driverStatus: driver,
  consentRequired: consentRequired,
  termsVersion: 't1',
  privacyVersion: 'p1',
);

/// Behaves like the server for one person, whose code is 123456.
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({Account? account, this.isSignedIn = false})
    : account =
          account ??
          testAccount(
            name: null,
            rider: null,
            driver: null,
            consentRequired: true,
          );

  /// Someone who is signed in and registered in both apps.
  FakeAccountRepository.ready()
    : this(account: testAccount(), isSignedIn: true);

  Account account;

  /// Thrown by the next call, once.
  AccountFailure? nextFailure;

  /// While set, calls wait for it.
  Completer<void>? hold;
  final calls = <String>[];
  final _changes = StreamController<bool>.broadcast();

  @override
  bool isSignedIn;

  @override
  EgyptianMobile? get phone =>
      isSignedIn ? EgyptianMobile.tryParse('01012345678') : null;

  @override
  Stream<bool> get signedInChanges => _changes.stream;

  /// Ends the session, as a suspension or a sign-out elsewhere does.
  void endSession() {
    isSignedIn = false;
    _changes.add(false);
  }

  Future<void> _call(String name) async {
    calls.add(name);
    await hold?.future;
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) {
      if (failure == AccountFailure.sessionEnded) endSession();
      throw failure;
    }
  }

  @override
  Future<void> requestCode(EgyptianMobile phone) =>
      _call('requestCode ${phone.digits}');

  @override
  Future<void> confirmCode(EgyptianMobile phone, String code) async {
    await _call('confirmCode $code');
    if (code != '123456') throw AccountFailure.codeInvalid;
    isSignedIn = true;
    _changes.add(true);
  }

  @override
  Future<Account> loadAccount() async {
    await _call('loadAccount');
    return account;
  }

  @override
  Future<Account> saveAccount({
    required AccountApp app,
    required Account account,
    required String displayName,
    required String languageCode,
  }) async {
    await _call('saveAccount ${app.name} $displayName $languageCode');
    const active = AccountStatus.active;
    return this.account = testAccount(
      name: displayName,
      rider: app == AccountApp.rider ? active : this.account.riderStatus,
      driver: app == AccountApp.driver ? active : this.account.driverStatus,
    );
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    endSession();
  }
}
