import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_warm_connection.dart';
import 'package:rwnaqk_frontend/core/network/startup_http2.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';

class _Socket extends Fake implements SecureSocket {
  bool destroyed = false;
  @override
  void destroy() => destroyed = true;
}

void main() {
  const timeout = Duration(seconds: 3);
  final origin = Uri.parse('https://example.test');

  group('authenticated startup priority', () {
    late ApiClient client;
    late List<String> requests;
    late int generation;
    setUp(() async {
      generation = 1;
      requests = [];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        requests.add(request.uri.path);
        request.response.headers.contentType = ContentType.json;
        request.response.write('{}');
        await request.response.close();
      });
      client = ApiClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        warmConnection: ApiWarmConnection.testing(
          origin,
          Future.value(_Socket()),
        ),
        getSessionGeneration: () => generation,
      );
      addTearDown(client.dispose);
      await client.get<dynamic>(AuthEndpoints.me);
    });

    test(
      'home precedes secondary reads even if they were scheduled first',
      () async {
        final reads = secondaryReads
            .map((path) => client.get<dynamic>(path))
            .toList();
        await client.get<dynamic>(homeBootstrapPath);
        await Future.wait(reads);
        expect(requests.take(2), [AuthEndpoints.me, homeBootstrapPath]);
        expect(requests.skip(2), unorderedEquals(secondaryReads));
      },
    );

    test(
      'cancellation and account changes do not dispatch deferred reads',
      () async {
        final token = CancelToken();
        final cancelled = client.get<dynamic>(
          secondaryReads.first,
          cancelToken: token,
        );
        token.cancel();
        await expectLater(
          cancelled,
          throwsA(
            isA<DioException>().having(
              (e) => e.type,
              'type',
              DioExceptionType.cancel,
            ),
          ),
        );
        final stale = client.get<dynamic>(secondaryReads.last);
        generation++;
        final rejected = expectLater(stale, throwsA(isA<DioException>()));
        await client.get<dynamic>(homeBootstrapPath);
        await rejected;
        expect(requests, [AuthEndpoints.me, homeBootstrapPath]);
      },
    );

    test(
      'deep links without a home request still release secondary reads',
      () async {
        await client
            .get<dynamic>(secondaryReads.first)
            .timeout(const Duration(seconds: 4));
        expect(requests, [AuthEndpoints.me, secondaryReads.first]);
      },
    );
  });

  test('pending connection transfers once to the same HTTPS origin', () async {
    final socket = _Socket();
    final pending = Completer<SecureSocket>();
    final warm = ApiWarmConnection.testing(origin, pending.future);
    final task = warm.take(origin.resolve(AuthEndpoints.me), timeout);
    pending.complete(socket);
    expect(await task, same(socket));
    expect(await warm.take(origin, timeout), isNull);
    warm.dispose();
    expect(socket.destroyed, isFalse);
  });

  test(
    'unused socket is destroyed even when startup fails before TLS',
    () async {
      final socket = _Socket();
      final warm = ApiWarmConnection.testing(origin, Future.value(socket));
      warm.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(socket.destroyed, isTrue);
    },
  );

  test(
    'a failed warmup leaves the standard connection factory in place',
    () async {
      final connecting = Completer<SecureSocket>();
      final warm = ApiWarmConnection.testing(origin, connecting.future);
      connecting.completeError(const SocketException('offline'));
      await Future<void>.delayed(Duration.zero);
      expect(await warm.take(origin, timeout), isNull);
    },
  );

  test('a different origin cannot consume the prepared socket', () async {
    final socket = _Socket();
    final warm = ApiWarmConnection.testing(origin, Future.value(socket));
    expect(await warm.take(Uri.parse('https://other.test'), timeout), isNull);
    expect(
      await warm.take(Uri.parse('https://example.test:8443'), timeout),
      isNull,
    );
    await Future<void>.delayed(Duration.zero);
    warm.dispose();
    expect(socket.destroyed, isTrue);
  });
  test(
    'me reuses the connection after a short idle gap and logs phases',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final ports = <int>[];
      server.listen((request) async {
        ports.add(request.connectionInfo!.remotePort);
        request.response.headers
          ..contentType = ContentType.json
          ..set('Server-Timing', 'api;dur=1, laravel;dur=2');
        request.response.write('{"customer":{"id":1}}');
        await request.response.close();
      });
      final client = ApiClient(baseUrl: 'http://127.0.0.1:${server.port}');
      addTearDown(() => client.dio.close(force: true));
      final original = debugPrint;
      addTearDown(() => debugPrint = original);
      final logs = <String>[];
      debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
      await client.get<dynamic>(AuthEndpoints.me);
      // Longer than Dio 5.7's default three-second idle timeout.
      await Future<void>.delayed(const Duration(milliseconds: 3500));
      await client.get<dynamic>(AuthEndpoints.me);
      expect(ports, hasLength(2));
      expect(ports.last, ports.first);
      final timings = logs.where((s) => s.startsWith('[HTTP Performance]'));
      expect(timings, hasLength(2));
      for (final line in timings) {
        expect(line, contains('prepareMs:'));
        expect(line, contains('toHeadersMs:'));
        expect(line, contains('readDecodeMs:'));
        expect(line, contains('apiMs: 1, laravelMs: 2'));
      }
    },
  );
}
