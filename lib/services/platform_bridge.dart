// Cross-platform native & web capabilities used by settings, export/import, and reminders.
export 'platform_bridge_types.dart';
export 'platform_bridge_web.dart'
    if (dart.library.io) 'platform_bridge_io.dart';
