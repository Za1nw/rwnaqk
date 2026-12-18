import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:http2/transport.dart' as h2;
import 'package:rwnaqk_frontend/modules/customer/data/customer_endpoints.dart';
import 'package:rwnaqk_frontend/modules/notifications/data/notification_endpoints.dart';
import 'package:rwnaqk_frontend/modules/wishlist/data/wishlist_endpoints.dart';

import 'api_warm_connection.dart';

const homeBootstrapPath = '/api/v1/home/bootstrap';
const secondaryReads = {
  CustomerEndpoints.addresses,
  NotificationEndpoints.notifications,
  WishlistEndpoints.ids,
};

/// Multiplex ordinary API reads and bounded JSON bodies on one verified origin.
/// Multipart, streaming and large requests retain Dio's IO upload behaviour.
class StartupHttp2 {
  StartupHttp2(this.warm);
  final ApiWarmConnection warm;
  Future<h2.ClientTransportConnection?>? _opening;
  h2.ClientTransportConnection? _connection;
  Timer? _idle;
  bool _closed = false;
  bool _first = true;

  Future<h2.ClientTransportConnection?> _open(RequestOptions options) async {
    final attempt = _first ? warm : ApiWarmConnection.start(warm.origin);
    _first = false;
    final socket = await attempt?.take(
      options.uri,
      options.connectTimeout ?? const Duration(seconds: 15),
    );
    if (socket == null) return null;
    if (_closed || socket.selectedProtocol != 'h2') {
      socket.destroy();
      return null;
    }
    final connection = _connection = h2.ClientTransportConnection.viaSocket(
      socket,
    );
    connection.onActiveStateChanged = (active) {
      _idle?.cancel();
      if (!active && !_closed) {
        _idle = Timer(const Duration(seconds: 30), _retire);
      }
    };
    _idle = Timer(const Duration(seconds: 30), _retire);
    return connection;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    warm.dispose();
    _retire();
  }

  void _retire() {
    _idle?.cancel();
    final connection = _connection;
    _connection = null;
    _opening = null;
    if (connection != null) unawaited(_terminate(connection));
  }

  Future<void> _terminate(h2.ClientTransportConnection connection) async {
    try {
      await connection.terminate();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[API HTTP/2] close failed: ${error.runtimeType}');
      }
    }
  }

  Future<ResponseBody?> fetch(
    RequestOptions options,
    Future<void>? cancel, {
    Stream<Uint8List>? body,
  }) async {
    try {
      return await _fetch(options, cancel, body);
    } on h2.TransportException catch (error, stack) {
      if (options.cancelToken?.isCancelled == true) {
        throw options.cancelToken!.cancelError!;
      }
      // Never replay a dispatched request or turn a transport error into logout.
      Error.throwWithStackTrace(
        DioException.connectionError(
          requestOptions: options,
          reason: 'HTTP/2 stream interrupted',
          error: error,
        ),
        stack,
      );
    }
  }

  Future<ResponseBody?> _fetch(
    RequestOptions options,
    Future<void>? cancel,
    Stream<Uint8List>? body,
  ) async {
    final uri = options.uri;
    if (_closed ||
        !const {
          'GET',
          'PUT',
          'POST',
          'PATCH',
          'DELETE',
        }.contains(options.method) ||
        options.data is FormData ||
        options.data is Stream ||
        (options.data != null && body == null) ||
        !uri.isScheme('https') ||
        uri.origin != warm.origin.origin ||
        uri.userInfo.isNotEmpty ||
        !uri.path.startsWith('/api/')) {
      return null;
    }
    if (body != null) {
      final length = int.tryParse(
        '${options.headers[Headers.contentLengthHeader]}',
      );
      if (length == null ||
          length < 0 ||
          length > 65535 ||
          options.contentType?.split(';').first.trim().toLowerCase() !=
              Headers.jsonContentType) {
        return null;
      }
    }
    if (_connection?.isOpen == false) {
      _idle?.cancel();
      _opening = null;
      _connection = null;
    }
    h2.ClientTransportConnection? connection;
    try {
      connection = await (_opening ??= _open(options));
    } catch (error) {
      // No HTTP request has been sent yet. Let the standard adapter establish
      // a verified connection and report any transport error through Dio.
      if (kDebugMode) {
        debugPrint('[API HTTP/2] connect failed: ${error.runtimeType}');
      }
      _opening = null;
      return null;
    }
    if (_closed || connection == null || !connection.isOpen) return null;
    if (options.cancelToken?.isCancelled == true) {
      throw options.cancelToken!.cancelError!;
    }
    final headers = [
      h2.Header.ascii(':method', options.method),
      h2.Header.ascii(':scheme', 'https'),
      h2.Header.ascii(':authority', uri.authority),
      h2.Header.ascii(
        ':path',
        uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path,
      ),
      h2.Header.ascii('accept-encoding', 'gzip'),
    ];
    for (final entry in options.headers.entries) {
      final key = entry.key.toLowerCase();
      if (const {
        'connection',
        'host',
        'content-length',
        'accept-encoding',
        'transfer-encoding',
        'upgrade',
        'keep-alive',
      }.contains(key)) {
        continue;
      }
      final value = entry.value;
      if (value == null) continue;
      final text = value is Iterable ? value.join(', ') : value.toString();
      if (text.contains(RegExp(r'[\r\n\x00]'))) {
        throw const FormatException('Invalid API header');
      }
      headers.add(
        h2.Header(ascii.encode(key), utf8.encode(text), neverIndexed: true),
      );
    }
    // Consume Dio's encoded bytes only after the fallback decision. From here
    // onward an error must propagate without replaying a write.
    Uint8List? payload;
    if (body != null) {
      final buffer = BytesBuilder(copy: false);
      final send = body.forEach(buffer.add);
      final limit = options.sendTimeout;
      if (limit != null && limit > Duration.zero) {
        await send.timeout(
          limit,
          onTimeout: () => throw DioException.sendTimeout(
            timeout: limit,
            requestOptions: options,
          ),
        );
      } else {
        await send;
      }
      payload = buffer.takeBytes();
      if (options.cancelToken?.isCancelled == true) {
        throw options.cancelToken!.cancelError!;
      }
      headers.add(h2.Header.ascii('content-length', '${payload.length}'));
    }
    final stream = connection.makeRequest(headers, endStream: payload == null);
    if (payload != null) stream.sendData(payload, endStream: true);
    options.extra['_protocol'] = 'h2';
    final weak = WeakReference(stream);
    if (cancel != null) {
      unawaited(cancel.then((_) => weak.target?.terminate()));
    }
    final timeout = options.receiveTimeout;
    final incoming = stream.incomingMessages;
    final messages = StreamIterator(
      timeout == null || timeout <= Duration.zero
          ? incoming
          : incoming.timeout(
              timeout,
              onTimeout: (sink) {
                sink.addError(
                  DioException.receiveTimeout(
                    timeout: timeout,
                    requestOptions: options,
                  ),
                );
                stream.terminate();
              },
            ),
    );
    try {
      while (await messages.moveNext()) {
        final message = messages.current;
        if (message is! h2.HeadersStreamMessage) {
          throw const HttpException('Expected HTTP/2 headers');
        }
        final fields = <String, List<String>>{};
        for (final h in message.headers) {
          fields
              .putIfAbsent(ascii.decode(h.name), () => [])
              .add(latin1.decode(h.value));
        }
        final status = int.parse(fields.remove(':status')!.single);
        if (status < 200) continue;
        Stream<List<int>> bytes = _body(messages, options);
        if (status != 304 &&
            status != 204 &&
            fields['content-encoding']?.first == 'gzip') {
          bytes = gzip.decoder.bind(bytes);
          fields.remove('content-encoding');
          fields.remove('content-length');
        }
        return ResponseBody(
          bytes.map(
            (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
          ),
          status,
          headers: fields,
          onClose: stream.terminate,
        );
      }
      throw const HttpException('HTTP/2 ended before response headers');
    } catch (_) {
      stream.terminate();
      await messages.cancel();
      rethrow;
    }
  }

  Stream<List<int>> _body(
    StreamIterator<h2.StreamMessage> messages,
    RequestOptions options,
  ) async* {
    try {
      while (await messages.moveNext()) {
        final message = messages.current;
        if (message is h2.DataStreamMessage) {
          if (kDebugMode) {
            final timer = options.extra['_requestTimer'];
            if (timer is Stopwatch) {
              options.extra['_lastDataMs'] = timer.elapsedMilliseconds;
            }
          }
          yield message.bytes;
        }
      }
    } finally {
      await messages.cancel();
    }
  }
}
