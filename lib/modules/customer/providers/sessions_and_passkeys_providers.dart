import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/user_session_model.dart';

/// موفر قائمة الجلسات النشطة للمستخدم
final activeSessionsProvider =
    AsyncNotifierProvider<ActiveSessionsNotifier, List<UserSessionModel>>(
  ActiveSessionsNotifier.new,
);

class ActiveSessionsNotifier extends AsyncNotifier<List<UserSessionModel>> {
  @override
  Future<List<UserSessionModel>> build() async {
    final repo = ref.watch(authRepositoryProvider);
    return repo.getSessions();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(authRepositoryProvider).getSessions());
  }

  Future<void> revokeSession(int id) async {
    await ref.read(authRepositoryProvider).revokeSession(id);
    await refresh();
  }

  Future<void> revokeOtherSessions() async {
    await ref.read(authRepositoryProvider).revokeOtherSessions();
    await refresh();
  }
}

