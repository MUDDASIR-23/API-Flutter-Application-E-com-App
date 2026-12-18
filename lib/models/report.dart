import 'sath_user.dart';

enum ReportTargetType { user, message, meetup }

ReportTargetType parseReportTarget(String? value) {
  return ReportTargetType.values.firstWhere(
    (type) => type.name == value,
    orElse: () => ReportTargetType.user,
  );
}

/// Moderation queue entry at `reports/{reportId}`. Kept intentionally simple:
/// future admin tooling can read, triage and resolve these documents.
class UserReport {
  const UserReport({
    required this.id,
    required this.reporterId,
    required this.targetType,
    required this.targetUserId,
    required this.targetId,
    required this.reason,
    required this.details,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String reporterId;
  final ReportTargetType targetType;
  final String targetUserId;
  final String targetId;
  final String reason;
  final String details;
  final String status;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'reporterId': reporterId,
    'targetType': targetType.name,
    'targetUserId': targetUserId,
    'targetId': targetId,
    'reason': reason,
    'details': details,
    'status': status,
    'createdAt': createdAt,
  };

  factory UserReport.fromMap(String id, Map<String, dynamic> map) {
    return UserReport(
      id: id,
      reporterId: (map['reporterId'] ?? '').toString(),
      targetType: parseReportTarget(map['targetType']?.toString()),
      targetUserId: (map['targetUserId'] ?? '').toString(),
      targetId: (map['targetId'] ?? '').toString(),
      reason: (map['reason'] ?? '').toString(),
      details: (map['details'] ?? '').toString(),
      status: (map['status'] ?? 'open').toString(),
      createdAt: asDateTime(map['createdAt']),
    );
  }
}

/// A blocked user in `blocked_users/{uid}/blocked/{blockedUid}`.
class BlockedUser {
  const BlockedUser({
    required this.uid,
    required this.name,
    required this.blockedAt,
  });

  final String uid;
  final String name;
  final DateTime blockedAt;

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'blockedAt': blockedAt,
  };

  factory BlockedUser.fromMap(String uid, Map<String, dynamic> map) {
    return BlockedUser(
      uid: uid,
      name: (map['name'] ?? 'Alongside member').toString(),
      blockedAt: asDateTime(map['blockedAt']),
    );
  }
}

/// Simple exception with a user-presentable message.
class SathException implements Exception {
  const SathException(this.message);
  final String message;

  @override
  String toString() => message;
}
