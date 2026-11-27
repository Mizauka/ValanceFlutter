// Platform capabilities used by the settings panel and reminder engine.
//
// The package exposes one API across IO and Web via conditional exports. The
// web implementation uses the browser Notification / File System Access APIs
// (the same primitives as the original PWA), while the IO implementation uses
// native dialogs and file-system paths for desktop builds.
export 'platform_bridge_types.dart';
export 'platform_bridge_stub.dart'
    if (dart.library.io) 'platform_bridge_io.dart'
    if (dart.library.js_interop) 'platform_bridge_web.dart';
