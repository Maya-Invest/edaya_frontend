import 'package:clock/clock.dart';

import 'session.dart';

/// Read-only views over API rows. They name what the screens use and keep the
/// rest of the payload intact.
extension type School(Json json) {
  String get id => json['id'] as String;
  String get name => json['name'] as String;
  String get shortName => json['shortName'] as String;
  String? get city => json['city'] as String?;
  String? get country => json['country'] as String?;
  String get place => [city, country].nonNulls.join(', ');
  String? get ownerId => json['ownerSubjectId'] as String?;
  String get createdAt => json['createdAt'] as String;
  int get revision => json['revision'] as int;
  Json get policy => json['policy'] as Json;
  Json get effective => json['effective'] as Json;
  bool get active => policy['active'] as bool;
  String get reason => policy['reason'] as String;
  String? get organizationId => policy['organizationId'] as String?;
  Organization? get organization =>
      json['organization'] == null ? null : Organization(json['organization'] as Json);
  bool get ready => json['onboardingCompleted'] as bool;
  int get step => (json['onboardingStep'] as num).toInt();
  double get progress => ready ? 1 : ((step - 1) / 4).clamp(0, 1).toDouble();
}

extension type Organization(Json json) {
  String get id => json['id'] as String;
  String get name => json['name'] as String;
  String? get email => json['email'] as String?;
  String? get phone => json['phone'] as String?;
  String? get address => json['address'] as String?;
  bool get archived => json['archived'] as bool;
  int get revision => json['revision'] as int;
  String get createdAt => json['createdAt'] as String;
}

extension type Invitation(Json json) {
  String get id => json['id'] as String;
  String get email => json['email'] as String;
  String get locale => json['locale'] as String;
  bool get expired => json['expired'] == true;
  String get status => json['status'] as String;
  String get state => expired && status == 'pending' ? 'expired' : status;
  String get delivery => json['delivery'] as String;
  String? get failure => json['deliveryFailure'] as String?;
  String get expiresAt => json['expiresAt'] as String;
  String get createdAt => json['createdAt'] as String;
  String get createdBy => json['createdBy'] as String;
  String? get schoolId => json['schoolId'] as String?;
  String? get usedBy => json['consumedBy'] as String?;
  bool get setupDone => json['onboardingCompleted'] == true;
  int get revision => json['revision'] as int;
}

extension type SupportCase(Json json) {
  String get id => json['id'] as String;
  String get schoolId => json['schoolId'] as String;
  String get subject => json['subject'] as String;
  String get description => json['description'] as String;
  String? get assigneeId => json['assigneeId'] as String?;
  String get priority => json['priority'] as String;
  String get status => json['status'] as String;
  bool get settled => const {'resolved', 'closed'}.contains(status);
  String get createdBy => json['createdBy'] as String;
  String get createdAt => json['createdAt'] as String;
  String get updatedAt => json['updatedAt'] as String;
  int get revision => json['revision'] as int;
  List<Json> get replies => (json['replies'] as List).cast<Json>();
}

extension type Grant(Json json) {
  String get id => json['id'] as String;
  String get schoolId => json['schoolId'] as String;
  String get caseId => json['caseId'] as String;
  String get operatorId => json['operatorId'] as String;
  List<String> get actions => (json['actions'] as List).cast<String>();
  String get status => json['status'] as String;
  String get expiresAt => json['expiresAt'] as String;
  String? get approvedAt => json['approvedAt'] as String?;
  String get createdAt => json['createdAt'] as String;
  int get revision => json['revision'] as int;
  DateTime get deadline => DateTime.parse(expiresAt);
  bool get past => !deadline.isAfter(clock.now());
  String get state => status != 'revoked' && past ? 'expired' : status;
  bool get readable => status == 'approved' && !past;
}

extension type Delivery(Json json) {
  String get id => json['id'] as String;
  String get schoolId => json['schoolId'] as String;
  String get title => json['title'] as String;
  String get status => json['status'] as String;
  String? get eventKey => json['eventKey'] as String?;
  String? get recipientKind => json['recipientKind'] as String?;
  String? get recipientId => json['recipientId'] as String?;
  String? get failure => json['failureReason'] as String?;
  String get createdAt => json['createdAt'] as String;

  List<Json> get channels => (json['channels'] as List? ?? const []).cast<Json>();
}

extension type Job(Json json) {
  String get id => json['id'] as String;
  String? get schoolId => json['schoolId'] as String?;
  String get kind => json['kind'] as String;
  String get status => json['status'] as String;
  int get attempts => (json['attempts'] as num).toInt();
  String? get failureCode => json['failureCode'] as String?;
  String get updatedAt => json['updatedAt'] as String;
  bool get retryable => json['retryable'] == true && schoolId != null;
}

extension type AuditEntry(Json json) {
  String get id => json['id'] as String;
  String get actorId => json['actorId'] as String;
  String? get schoolId => json['schoolId'] as String?;
  String get action => json['action'] as String;
  String get resourceType => json['resourceType'] as String;
  String get resourceId => json['resourceId'] as String;
  String? get reason => json['reason'] as String?;
  String get outcome => json['outcome'] as String;
  String get createdAt => json['createdAt'] as String;
}

extension type PlatformUser(Json json) {
  String get id => json['id'] as String;
  String get subjectId => json['subjectId'] as String;
  String get email => json['email'] as String;
  Set<String> get permissions => (json['permissions'] as List).cast<String>().toSet();
  bool get active => json['isActive'] as bool;
  String get createdAt => json['createdAt'] as String;
  String get updatedAt => json['updatedAt'] as String;
  int get revision => json['revision'] as int;
}

extension type Integration(Json json) {
  String get id => json['id'] as String;
  String get schoolId => json['schoolId'] as String;
  String get clientId => json['clientId'] as String;
  String get accessClass => json['accessClass'] as String;
  Set<String> get scopes => (json['actionScopes'] as List).cast<String>().toSet();
  String get keyPrefix => json['keyPrefix'] as String;
  String get createdAt => json['createdAt'] as String;
  String? get expiresAt => json['expiresAt'] as String?;
  String? get revokedAt => json['revokedAt'] as String?;
  String? get lastUsedAt => json['lastUsedAt'] as String?;
  String? get lastFailureAt => json['lastFailureAt'] as String?;
  int get requests => (json['requestCount'] as num).toInt();
  int get failures => (json['failureCount'] as num).toInt();
  bool get active => json['isActive'] as bool;
  bool get spark => json['sparkManaged'] as bool;
  int get revision => json['revision'] as int;
  String get state => active
      ? 'active'
      : revokedAt != null
      ? 'revoked'
      : 'expired';
}
