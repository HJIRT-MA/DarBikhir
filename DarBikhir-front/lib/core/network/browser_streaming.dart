/// Lets a browser read an answer while it is being written; the other platforms already do.
library;

export 'browser_streaming_stub.dart'
    if (dart.library.js_interop) 'browser_streaming_web.dart';
