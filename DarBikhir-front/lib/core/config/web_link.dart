import 'package:flutter/foundation.dart';

/// Address of the web version, used by the links that members share.
const _webAppUrl = String.fromEnvironment(
  'WEB_APP_URL',
  defaultValue: 'http://localhost:5000',
);

/// [route] is a route of the app, for example `/posts/1`.
String webLink(String route) =>
    '${kIsWeb ? Uri.base.origin : _webAppUrl}/#$route';
