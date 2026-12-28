/// Hides a message that Dio prints in the browser console for each request.
library;

export 'cors_warning_stub.dart'
    if (dart.library.js_interop) 'cors_warning_web.dart';
