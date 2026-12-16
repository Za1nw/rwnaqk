import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_warm_connection.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';

class _Socket extends Fake implements SecureSocket {
  bool destroyed = false;
  @override
  void destroy() => destroyed = true;
}

class _Client extends Fake implements HttpClient {
  @override
  Future<ConnectionTask<Socket>> Function(Uri, String?, int?)?
  connectionFactory;
}

void main() {
  final origin = Uri.parse('https://example.test');

  test('pending connection transfers once to the same HTTPS origin', () async {
    final socket = _Socket();
    final pending = Completer<SecureSocket>();
    final warm = ApiWarmConnection.testing(origin, pending.future);
    final client = _Client();
    warm.attach(client);
    final task = client.connectionFactory!(
      origin.resolve(AuthEndpoints.me),
      null,
      null,
    );
    pending.complete(socket);
    expect(await (await task).socket, same(socket));
    warm.attach(client);
    expect(client.connectionFactory, isNull);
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
      final client = _Client();
      warm.attach(client);
      expect(client.connectionFactory, isNull);
    },
  );

  test('a different origin cannot consume the prepared socket', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((socket) => socket.destroy());
    final socket = _Socket();
    final warm = ApiWarmConnection.testing(origin, Future.value(socket));
    final client = _Client();
    warm.attach(client);
    final task = await client.connectionFactory!(
      Uri.parse('http://127.0.0.1:${server.port}'),
      null,
      null,
    );
    final other = await task.socket;
    expect(other, isNot(same(socket)));
    other.destroy();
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
