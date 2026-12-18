import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// A single verified TLS connection. No HTTP headers or account data are sent.
final class ApiWarmConnection {
  ApiWarmConnection._(this.origin, Future<ConnectionTask<SecureSocket>> task) {
    _pending = task;
    _expiry = Timer(const Duration(seconds: 5), dispose);
    unawaited(_observe(task));
  }

  Future<void> _observe(Future<ConnectionTask<SecureSocket>> pending) async {
    try {
      final task = await pending;
      if (!_claimed) {
        _connecting = task;
        if (_disposed) task.cancel();
      }
      final value = await task.socket;
      if (!_claimed) {
        _connecting = null;
        if (_disposed) {
          value.destroy();
          return;
        }
        _ready = value;
      }
      if (kDebugMode) {
        debugPrint('[API TLS] readyMs: ${_clock.elapsedMilliseconds}');
      }
    } catch (error) {
      // After handoff Dio observes the same error through the original task.
      if (kDebugMode && !_disposed) {
        debugPrint('[API TLS] warm-up failed: ${error.runtimeType}');
      }
      _connecting = null;
      dispose();
    }
  }

  final Uri origin;
  final _clock = Stopwatch()..start();
  Future<ConnectionTask<SecureSocket>>? _pending;
  ConnectionTask<SecureSocket>? _connecting;
  late final Timer _expiry;
  SecureSocket? _ready;
  bool _disposed = false;
  bool _claimed = false;

  static ApiWarmConnection? start(Uri uri) {
    if (!uri.isScheme('https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        HttpOverrides.current != null ||
        HttpClient.findProxyFromEnvironment(uri) != 'DIRECT') {
      return null;
    }
    return ApiWarmConnection._(
      uri,
      SecureSocket.startConnect(
        uri.host,
        uri.port,
        supportedProtocols: const ['h2', 'http/1.1'],
      ),
    );
  }

  @visibleForTesting
  factory ApiWarmConnection.testing(Uri uri, Future<SecureSocket> socket) =>
      ApiWarmConnection._(
        uri,
        Future.value(ConnectionTask.fromSocket(socket, () {})),
      );

  Future<SecureSocket?> take(Uri uri, Duration timeout) async {
    if (_disposed ||
        _claimed ||
        !uri.isScheme('https') ||
        uri.origin != origin.origin) {
      return null;
    }
    _claimed = true;
    _expiry.cancel();
    if (kDebugMode) {
      debugPrint(
        '[API TLS] claimedMs: ${_clock.elapsedMilliseconds}, ready: ${_ready != null}',
      );
    }
    final pending = _pending!;
    _pending = null;
    _ready = null;
    _connecting = null;
    final task = await pending;
    return task.socket.timeout(
      timeout,
      onTimeout: () {
        task.cancel();
        throw TimeoutException('API TLS handshake timed out', timeout);
      },
    );
  }

  void dispose() {
    if (_disposed) return;
    _expiry.cancel();
    _disposed = true;
    _pending = null;
    _connecting?.cancel();
    _connecting = null;
    if (!_claimed) _ready?.destroy();
    _ready = null;
  }
}
