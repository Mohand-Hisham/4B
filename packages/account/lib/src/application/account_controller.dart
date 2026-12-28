import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';

/// Each app provides both of these in `main`.
final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => throw UnimplementedError('Override accountRepositoryProvider'),
);
final accountAppProvider = Provider<AccountApp>(
  (ref) => throw UnimplementedError('Override accountAppProvider'),
);

/// The signed-in person's account, or null when nobody is signed in.
final accountControllerProvider =
    AsyncNotifierProvider<AccountController, Account?>(
      AccountController.new,
      // The person decides when to try again.
      retry: (_, _) => null,
    );

class AccountController extends AsyncNotifier<Account?> {
  AccountRepository get _repository => ref.read(accountRepositoryProvider);

  @override
  Future<Account?> build() async {
    final repository = ref.watch(accountRepositoryProvider);
    // Whether this build, or one it already asked for, covers the current session.
    var covered = repository.isSignedIn;
    final subscription = repository.signedInChanges.listen((signedIn) {
      if (!signedIn) {
        covered = false;
        state = const AsyncData(null);
      } else if (!covered) {
        covered = true;
        ref.invalidateSelf();
      }
    });
    ref.onDispose(subscription.cancel);
    if (!covered) return null;
    try {
      final account = await repository.loadAccount();
      // The session may have ended while this was loading.
      return repository.isSignedIn ? account : null;
    } on AccountFailure catch (failure) {
      if (failure == AccountFailure.sessionEnded) return null;
      rethrow;
    }
  }

  /// Loads again in the background. A failure keeps what is on screen.
  Future<void> refresh() async {
    if (state.value == null) return;
    try {
      final account = await _repository.loadAccount();
      // The session may have ended while this was loading.
      if (ref.mounted && _repository.isSignedIn) state = AsyncData(account);
    } on AccountFailure {
      return;
    }
  }

  /// Throws an [AccountFailure] for the form to show.
  Future<void> register({
    required Account account,
    required String displayName,
    required String languageCode,
  }) async {
    final saved = await _repository.saveAccount(
      app: ref.read(accountAppProvider),
      account: account,
      displayName: displayName,
      languageCode: languageCode,
    );
    if (ref.mounted && _repository.isSignedIn) state = AsyncData(saved);
  }

  Future<void> signOut() => _repository.signOut();
}
