import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http2/transport.dart' as h2;
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_warm_connection.dart';
import 'package:rwnaqk_frontend/core/network/startup_http2.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';

class _TestSocket extends StreamView<Uint8List> implements SecureSocket {
  _TestSocket(Stream<List<int>> incoming, this.outgoing, this.selectedProtocol)
    : super(incoming.map(Uint8List.fromList));
  final StreamSink<List<int>> outgoing;
  @override
  final String selectedProtocol;
  bool destroyed = false;
  @override
  void add(List<int> data) => outgoing.add(data);
  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      outgoing.addStream(stream);
  @override
  Future<void> close() => outgoing.close();
  @override
  Future<void> get done => outgoing.done;
  @override
  void destroy() => destroyed = true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final origin = Uri.parse('https://example.test');
  RequestOptions request(String path) => RequestOptions(
    baseUrl: origin.origin,
    path: path,
    receiveTimeout: const Duration(seconds: 3),
    headers: {'Authorization': 'Bearer test-only'},
  );

  for (final method in ['POST', 'PUT', 'PATCH', 'DELETE']) {
    test('$method sends UTF-8 JSON and idempotency key once over h2', () async {
      final up = StreamController<List<int>>();
      final down = StreamController<List<int>>();
      final socket = _TestSocket(down.stream, up.sink, 'h2');
      final server = h2.ServerTransportConnection.viaStreams(
        up.stream,
        down.sink,
      );
      final client = ApiClient(
        baseUrl: origin.origin,
        warmConnection: ApiWarmConnection.testing(origin, Future.value(socket)),
      );
      addTearDown(client.dispose);
      final payload = {'message': 'طلب تجريبي' * 150};
      var calls = 0;
      server.incomingStreams.listen((stream) async {
        calls++;
        final messages = await stream.incomingMessages.toList();
        final headers = {
          for (final h in (messages.first as h2.HeadersStreamMessage).headers)
            ascii.decode(h.name): ascii.decode(h.value),
        };
        final bytes = messages
            .whereType<h2.DataStreamMessage>()
            .expand((m) => m.bytes)
            .toList();
        expect(headers[':method'], method);
        expect(headers['x-idempotency-key'], 'nonce');
        expect(headers['content-length'], bytes.length.toString());
        expect(jsonDecode(utf8.decode(bytes)), payload);
        stream.sendHeaders([
          h2.Header.ascii(':status', '204'),
        ], endStream: true);
      });
      final result = await client.dio.request<dynamic>(
        '/api/v1/test',
        data: payload,
        options: Options(
          method: method,
          headers: {'X-Idempotency-Key': 'nonce'},
        ),
      );
      expect(result.statusCode, 204);
      expect(result.requestOptions.extra['_protocol'], 'h2');
      expect(calls, 1);
    });
  }
  test('stream reset never retries a submitted POST', () async {
    final up = StreamController<List<int>>();
    final down = StreamController<List<int>>();
    final socket = _TestSocket(down.stream, up.sink, 'h2');
    final server = h2.ServerTransportConnection.viaStreams(
      up.stream,
      down.sink,
    );
    final client = ApiClient(
      baseUrl: origin.origin,
      warmConnection: ApiWarmConnection.testing(origin, Future.value(socket)),
    );
    addTearDown(client.dispose);
    var calls = 0;
    server.incomingStreams.listen((stream) async {
      calls++;
      await stream.incomingMessages.drain<void>();
      stream.terminate();
    });
    await expectLater(
      client.dio.post<dynamic>('/api/v1/test', data: {'quantity': 1}),
      throwsA(
        isA<DioException>().having(
          (e) => e.requestOptions.extra['_protocol'],
          'protocol',
          'h2',
        ),
      ),
    );
    expect(calls, 1);
  });
  test(
    'HTTP/1.1 selection falls back before sending any application data',
    () async {
      final outgoing = StreamController<List<int>>();
      final socket = _TestSocket(
        const Stream.empty(),
        outgoing.sink,
        'http/1.1',
      );
      final transport = StartupHttp2(
        ApiWarmConnection.testing(origin, Future.value(socket)),
      );
      addTearDown(transport.close);
      expect(await transport.fetch(request(AuthEndpoints.me), null), isNull);
      expect(socket.destroyed, isTrue);
      outgoing.stream.listen((_) => fail('Unexpected HTTP data'));
      await outgoing.close();
    },
  );

  test(
    'concurrent streams use one connection and preserve gzip, ETag and 304',
    () async {
      final toServer = StreamController<List<int>>();
      final toClient = StreamController<List<int>>();
      final socket = _TestSocket(toClient.stream, toServer.sink, 'h2');
      final server = h2.ServerTransportConnection.viaStreams(
        toServer.stream,
        toClient.sink,
      );
      final transport = StartupHttp2(
        ApiWarmConnection.testing(origin, Future.value(socket)),
      );
      addTearDown(transport.close);
      final streamIds = <int>[];
      server.incomingStreams.listen((stream) async {
        streamIds.add(stream.id);
        final message =
            await stream.incomingMessages.first as h2.HeadersStreamMessage;
        final headers = {
          for (final h in message.headers)
            ascii.decode(h.name): ascii.decode(h.value),
        };
        expect(headers['authorization'], 'Bearer test-only');
        if (headers[':path'] == homeBootstrapPath) {
          stream.sendHeaders([
            h2.Header.ascii(':status', '304'),
            h2.Header.ascii('etag', '"v1"'),
          ], endStream: true);
        } else {
          stream.sendHeaders([
            h2.Header.ascii(':status', '200'),
            h2.Header.ascii('content-encoding', 'gzip'),
          ]);
          stream.sendData(
            gzip.encode(utf8.encode('{"ok":true}')),
            endStream: true,
          );
        }
      });
      final responses = await Future.wait([
        transport.fetch(request(AuthEndpoints.me), null),
        transport.fetch(request(homeBootstrapPath), null),
      ]);
      expect(streamIds.toSet(), hasLength(2));
      final first = responses.first!;
      expect(first.statusCode, 200);
      expect(await utf8.decoder.bind(first.stream).join(), '{"ok":true}');
      expect(responses.last!.statusCode, 304);
      expect(responses.last!.headers['etag'], ['"v1"']);
      await responses.last!.stream.drain<void>();
    },
  );
}
