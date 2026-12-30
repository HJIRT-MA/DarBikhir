import 'dart:js_interop';
import 'dart:typed_data';

import 'package:dio/browser.dart';
import 'package:dio/dio.dart';
import 'package:web/web.dart' as web;

/// Dio waits for the end of the answer in a browser, so the streamed requests use `fetch` instead.
void streamInBrowser(Dio dio) {
  final adapter = dio.httpClientAdapter;
  if (adapter is BrowserHttpClientAdapter) {
    dio.httpClientAdapter = _StreamingAdapter(adapter);
  }
}

class _StreamingAdapter implements HttpClientAdapter {
  _StreamingAdapter(this._usual);

  final HttpClientAdapter _usual;

  @override
  void close({bool force = false}) => _usual.close(force: force);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.responseType != ResponseType.stream) {
      return _usual.fetch(options, requestStream, cancelFuture);
    }
    final body = BytesBuilder(copy: false);
    await requestStream?.forEach(body.add);
    final abort = web.AbortController();
    cancelFuture?.whenComplete(() => abort.abort()).ignore();
    final headers = web.Headers();
    options.headers.forEach((name, value) => headers.set(name, '$value'));

    final web.Response response;
    try {
      response = await web.window
          .fetch(
            options.uri.toString().toJS,
            web.RequestInit(
              method: options.method,
              headers: headers,
              body: body.isEmpty ? null : body.takeBytes().toJS,
              signal: abort.signal,
            ),
          )
          .toDart;
    } catch (_) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'The browser could not reach the server.',
      );
    }
    return ResponseBody(
      _read(response, options),
      response.status,
      headers: {
        Headers.contentTypeHeader: [response.headers.get('content-type') ?? ''],
      },
    );
  }

  static Stream<Uint8List> _read(
    web.Response response,
    RequestOptions options,
  ) async* {
    final stream = response.body;
    if (stream == null) return;
    final reader = stream.getReader() as web.ReadableStreamDefaultReader;
    try {
      while (true) {
        final web.ReadableStreamReadResult chunk;
        try {
          chunk = await reader.read().toDart;
        } catch (_) {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'The answer stopped before its end.',
          );
        }
        if (chunk.done) return;
        yield (chunk.value! as JSUint8Array).toDart;
      }
    } finally {
      reader.cancel().toDart.ignore();
    }
  }
}
