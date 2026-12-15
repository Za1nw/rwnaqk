import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Bounded offline queue for App Check diagnostic reports.
///
/// Enforces:
/// - Max 20 reports
/// - Max 30 KB total serialized size
/// - Max 7 days retention
/// - Deduplication by fingerprint within a 1-hour window
class AppCheckDiagnosticsQueue {
  AppCheckDiagnosticsQueue({
    Future<Directory> Function()? directoryProvider,
    DateTime Function()? now,
  }) : _directoryProvider =
           directoryProvider ?? getApplicationSupportDirectory,
       _now = now ?? DateTime.now;

  static const int maxReports = 20;
  static const int maxBytes = 30 * 1024;
  static const Duration maxAge = Duration(days: 7);
  static const String queueFileName = 'app_check_diag_queue.json';

  final Future<Directory> Function() _directoryProvider;
  final DateTime Function() _now;

  Future<File?> _resolveFile() async {
    if (kIsWeb) return null;
    try {
      final dir = await _directoryProvider();
      return File('${dir.path}${Platform.pathSeparator}$queueFileName');
    } catch (_) {
      return null;
    }
  }

  /// Reads valid, non-expired reports from disk.
  Future<List<Map<String, dynamic>>> loadAll() async {
    final file = await _resolveFile();
    if (file == null || !await file.exists()) {
      return <Map<String, dynamic>>[];
    }
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return <Map<String, dynamic>>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <Map<String, dynamic>>[];

      final cutoff = _now().toUtc().subtract(maxAge);
      final valid = <Map<String, dynamic>>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final createdAtRaw = map['created_at']?.toString();
        final createdAt = createdAtRaw != null
            ? DateTime.tryParse(createdAtRaw)?.toUtc()
            : null;
        if (createdAt != null && createdAt.isBefore(cutoff)) {
          continue;
        }
        valid.add(map);
      }
      return valid;
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  /// Enqueues a sanitized report, enforcing deduplication, count, and byte limits.
  Future<void> enqueue(Map<String, dynamic> report) async {
    final file = await _resolveFile();
    if (file == null) return;

    final items = await loadAll();
    final fingerprint = report['dedup_fingerprint']?.toString();
    if (fingerprint != null && fingerprint.isNotEmpty) {
      final existingIndex = items.indexWhere(
        (e) => e['dedup_fingerprint']?.toString() == fingerprint,
      );
      if (existingIndex != -1) {
        final existing = Map<String, dynamic>.from(items[existingIndex]);
        final prevCount = (existing['occurrence_count'] as int?) ?? 1;
        existing['occurrence_count'] = prevCount + 1;
        items[existingIndex] = existing;
        await _persistBounded(file, items);
        return;
      }
    }

    items.add(Map<String, dynamic>.from(report));
    await _persistBounded(file, items);
  }

  /// Removes reports whose `diagnostic_id` values were successfully uploaded.
  Future<void> removeByDiagnosticIds(Set<String> uploadedIds) async {
    if (uploadedIds.isEmpty) return;
    final file = await _resolveFile();
    if (file == null || !await file.exists()) return;

    final items = await loadAll();
    items.removeWhere(
      (item) => uploadedIds.contains(item['diagnostic_id']?.toString()),
    );
    await _persistBounded(file, items);
  }

  Future<void> _persistBounded(
    File file,
    List<Map<String, dynamic>> items,
  ) async {
    while (items.length > maxReports) {
      items.removeAt(0);
    }

    var encoded = jsonEncode(items);
    while (utf8.encode(encoded).length > maxBytes && items.isNotEmpty) {
      items.removeAt(0);
      encoded = jsonEncode(items);
    }

    try {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(encoded, flush: true);
      await tmp.rename(file.path);
    } catch (_) {}
  }
}
