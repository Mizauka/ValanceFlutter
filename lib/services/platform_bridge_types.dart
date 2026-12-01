enum NotificationPermissionState { unsupported, prompt, granted, denied }

class PickedTextFile {
  const PickedTextFile({required this.name, required this.content});

  final String name;
  final String content;
}

class ScheduledReminderPayload {
  const ScheduledReminderPayload({
    required this.id,
    required this.title,
    required this.body,
    required this.weekday,
    required this.hour,
    required this.minute,
  });

  final String id;
  final String title;
  final String body;
  final int weekday; // Dart DateTime.weekday: 1=Mon .. 7=Sun
  final int hour;
  final int minute;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'body': body,
    'weekday': weekday,
    'hour': hour,
    'minute': minute,
  };
}
