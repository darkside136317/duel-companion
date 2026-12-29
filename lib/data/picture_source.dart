/// Pictures from YGOPRODeck. Its server lets web pages show them, but not read
/// them, so a browser needs another way to keep them.
library;

export 'picture_source_device.dart'
    if (dart.library.js_interop) 'picture_source_web.dart';
