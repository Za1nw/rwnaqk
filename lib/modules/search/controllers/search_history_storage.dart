import 'package:shared_preferences/shared_preferences.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';

/// واجهة تخزين سجل البحث محلياً على جهاز المستخدم.
abstract class ISearchHistoryStorage {
  Future<List<String>> load();
  Future<void> save(List<String> items);
  Future<void> clear();
}

/// تطبيق التخزين المحلي لسجل البحث عبر [SharedPreferences].
class SharedPrefsSearchHistoryStorage implements ISearchHistoryStorage {
  const SharedPrefsSearchHistoryStorage();

  @override
  Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(LocalStorageKeys.searchHistory);
      if (list == null) return const [];
      return list
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> save(List<String> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cleaned = items
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
      await prefs.setStringList(LocalStorageKeys.searchHistory, cleaned);
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(LocalStorageKeys.searchHistory);
    } catch (_) {}
  }
}
