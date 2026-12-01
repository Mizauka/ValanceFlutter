import 'package:flutter_test/flutter_test.dart';
import 'package:valence_app/services/platform_bridge.dart';

void main() {
  test('PlatformBridge JSON type group includes iOS UTIs and Android MIME types', () {
    final groups = PlatformBridge.jsonTypeGroups;
    expect(groups, isNotEmpty);
    final jsonGroup = groups.first;
    expect(jsonGroup.extensions, contains('json'));
    expect(jsonGroup.mimeTypes, contains('application/json'));
    expect(jsonGroup.uniformTypeIdentifiers, contains('public.json'));
    expect(jsonGroup.uniformTypeIdentifiers, contains('public.plain-text'));
  });

  test('ScheduledReminderPayload serializes cleanly for native iOS scheduling', () {
    const payload = ScheduledReminderPayload(
      id: 'plan-1-1-slot-1',
      title: 'Reminder',
      body: '08:00 · E2 2mg (Oral)',
      weekday: 1,
      hour: 8,
      minute: 0,
    );
    expect(payload.toJson(), {
      'id': 'plan-1-1-slot-1',
      'title': 'Reminder',
      'body': '08:00 · E2 2mg (Oral)',
      'weekday': 1,
      'hour': 8,
      'minute': 0,
    });
  });
}
