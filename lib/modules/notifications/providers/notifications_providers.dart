import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';

import '../data/models/app_notification_item.dart';
import '../data/repositories/notifications_repository.dart';
import '../data/repositories/notifications_repository_impl.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepositoryImpl(ref.watch(apiClientProvider)),
);

final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, NotificationsPage>(
      NotificationsNotifier.new,
    );

class NotificationsNotifier extends AsyncNotifier<NotificationsPage> {
  bool _loadingMore = false;
  int _revision = 0;
  @override
  Future<NotificationsPage> build() {
    final session = ref.watch(
      authSessionProvider.select(
        (s) => (s.isAuthenticated, s.customerId, s.sessionGeneration),
      ),
    );
    _revision++;
    _loadingMore = false;
    return session.$1
        ? ref.watch(notificationsRepositoryProvider).list()
        : Future.value(const NotificationsPage());
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (_loadingMore || current == null || current.page >= current.lastPage) {
      return;
    }
    final revision = _revision;
    _loadingMore = true;
    try {
      final next = await ref
          .read(notificationsRepositoryProvider)
          .list(page: current.page + 1);
      if (!ref.mounted || revision != _revision) return;
      final existing = current.items.map((e) => e.id).toSet();
      state = AsyncData(
        NotificationsPage(
          items: List.unmodifiable([
            ...current.items,
            ...next.items.where((e) => !existing.contains(e.id)),
          ]),
          page: next.page,
          lastPage: next.lastPage,
          unreadCount: next.unreadCount,
        ),
      );
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> markRead(int id) async {
    final revision = _revision;
    try {
      await ref.read(notificationsRepositoryProvider).markRead(id);
    } on NotFoundException {
      // The item expired between opening and marking it read. Reload the
      // authoritative list without marking a different session's item.
      if (ref.mounted && revision == _revision) ref.invalidateSelf();
      return;
    }
    if (ref.mounted && revision == _revision) await refresh();
  }

  Future<void> markAllRead() async {
    final revision = _revision;
    await ref.read(notificationsRepositoryProvider).markAllRead();
    if (ref.mounted && revision == _revision) await refresh();
  }
}
