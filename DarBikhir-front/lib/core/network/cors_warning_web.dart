import 'package:dio/browser.dart';
import 'package:dio/dio.dart';

/// Every request has a token or a JSON type, so the browser always asks the server first.
/// The server accepts it (`CORS_ALLOWED_ORIGINS`), and a real refusal is still reported as an error.
void hideCorsWarning(Dio dio) {
  final adapter = dio.httpClientAdapter;
  if (adapter is BrowserHttpClientAdapter) {
    adapter.enableCORSWarning = false;
  }
}
