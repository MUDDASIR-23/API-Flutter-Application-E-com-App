import 'sath_user.dart';

enum AppNotificationType {
  request,
  accepted,
  declined,
  cancelled,
  message,
  reminder,
  availability,
  completed,
  system,
}

AppNotificationType parseNotificationType(String? value) {
  return AppNotificationType.values.firstWhere(
    (type) => type.name == value,
    orElse: () => AppNotificationType.system,
  );
}

/// In-app notification stored at `users/{userId}/notifications/{id}`.
/// A Cloud Function listens to this collection and mirrors it as an FCM push.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    required this.data,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final AppNotificationType type;
  final Map<String, String> data;
  final bool read;
  final DateTime createdAt;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    userId: userId,
    title: title,
    body: body,
    type: type,
    data: data,
    read: read ?? this.read,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'title': title,
    'body': body,
    'type': type.name,
    'data': data,
    'read': read,
    'createdAt': createdAt,
  };

  factory AppNotification.fromMap(String id, Map<String, dynamic> map) {
    return AppNotification(
      id: id,
      userId: (map['userId'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      body: (map['body'] ?? '').toString(),
      type: parseNotificationType(map['type']?.toString()),
      data: asStringMap(map['data']),
      read: map['read'] == true,
      createdAt: asDateTime(map['createdAt']),
    );
  }
}
