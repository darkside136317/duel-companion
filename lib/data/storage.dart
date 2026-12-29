/// Where the app keeps its files: `dart:io` on phones, and in a browser the
/// same names on top of its database.
library;

export 'storage_device.dart' if (dart.library.js_interop) 'storage_web.dart';
