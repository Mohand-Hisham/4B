import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'approval_seen';

/// The approval this phone already congratulated the driver on.
final approvalSeenProvider = AsyncNotifierProvider<ApprovalSeen, String?>(
  ApprovalSeen.new,
);

class ApprovalSeen extends AsyncNotifier<String?> {
  @override
  Future<String?> build() => SharedPreferencesAsync().getString(_key);

  Future<void> remember(String approvedAt) async {
    state = AsyncData(approvedAt);
    await SharedPreferencesAsync().setString(_key, approvedAt);
  }
}
