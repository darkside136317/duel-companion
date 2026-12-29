/// Shows a picture from the `ImageStore`.
library;

export 'stored_picture_device.dart'
    if (dart.library.js_interop) 'stored_picture_web.dart';
