import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../data/onboarding_service.dart';

const invitationRoles = [
  'deputy_director',
  'studies_director',
  'cpe',
  'secretary',
  'accountant',
  'it_admin',
];

enum StaffIssue {
  email,
  owner,
  duplicate,
  identifier,
  duplicateIdentifier,
  role,
}

typedef StaffEntry = ({int id, StaffInput input});
typedef StaffErrors = ({
  StaffIssue? email,
  StaffIssue? identifier,
  StaffIssue? role,
});

final _identifier = RegExp(r'^[a-zA-Z0-9]+(?:-[a-zA-Z0-9]+)*$');

StaffIssue? _checkIdentifier(String? value, Set<String> identifiers) {
  final id = value?.trim() ?? '';
  if (id.isEmpty) return null;
  if (id.length > 20 || !_identifier.hasMatch(id)) return StaffIssue.identifier;
  return identifiers.add(id.toUpperCase())
      ? null
      : StaffIssue.duplicateIdentifier;
}

class _Review {
  _Review(
    Iterable<StaffInput> invites,
    String? loginEmail,
    String? ownerIdentifier,
  ) {
    final owner = loginEmail?.trim().toLowerCase();
    final seen = <String>{};
    final identifiers = <String>{};
    ownerIssue = _checkIdentifier(ownerIdentifier, identifiers);
    for (final invite in invites) {
      final email = invite.email.trim().toLowerCase();
      final issue = !invite.hasValidEmail
          ? StaffIssue.email
          : email == owner
          ? StaffIssue.owner
          : !seen.add(email)
          ? StaffIssue.duplicate
          : null;
      final role = invitationRoles.contains(invite.role)
          ? null
          : StaffIssue.role;
      final identifier = _checkIdentifier(invite.identifier, identifiers);
      errors.add((email: issue, identifier: identifier, role: role));
      if (issue == null && identifier == null && role == null) count++;
    }
  }

  late final StaffIssue? ownerIssue;
  final errors = <StaffErrors>[];
  int count = 0;
  bool get valid => ownerIssue == null && count == errors.length;
}

bool validStaffInvites(
  List<StaffInput> invites,
  String? loginEmail, {
  String? ownerIdentifier,
}) => _Review(invites, loginEmail, ownerIdentifier).valid;

class OnboardingStaffController extends LevitController {
  OnboardingStaffController(
    List<StaffInput> initial,
    String? ownerIdentifier,
    this._loginEmail,
    this._changed,
    this._continue,
  ) : _owner = LxVar(ownerIdentifier, isSensitive: true),
      _rows = LxVar([
        for (final (id, input) in initial.indexed) (id: id, input: input),
      ], isSensitive: true),
      _nextId = initial.length;

  final String? _loginEmail;
  final void Function(List<StaffInput>, String?) _changed;
  final VoidCallback _continue;
  final LxVar<String?> _owner;
  final LxVar<List<StaffEntry>> _rows;
  final _submitted = LxVar(false);
  int _nextId;
  late final owner = own(TextEditingController(text: _owner.value));
  late final ownerFocus = own(FocusNode());
  List<StaffEntry> get entries => _rows.value;
  List<StaffInput> get _invites => [for (final entry in entries) entry.input];
  late final _review = lxComputed(
    () => _Review(_invites, _loginEmail, _owner.value),
    isSensitive: true,
  );
  StaffIssue? get ownerError =>
      _submitted.value ? _review.value.ownerIssue : null;
  int get count => _review.value.count;
  bool get hasIncomplete => entries.any((entry) => !_complete(entry));
  bool _complete(StaffEntry entry) =>
      entry.input.hasValidEmail && invitationRoles.contains(entry.input.role);

  StaffErrors errors(int index) {
    final issue = _review.value.errors[index];
    if (_submitted.value) return issue;
    return (
      email: issue.email == StaffIssue.email ? null : issue.email,
      identifier: issue.identifier == StaffIssue.identifier
          ? null
          : issue.identifier,
      role: null,
    );
  }

  void _save() => _changed(_invites, _owner.value);
  void editOwner(String value) {
    _owner.value = value;
    _save();
  }

  void add() {
    _rows.value = [
      ...entries,
      (id: _nextId++, input: const StaffInput(email: '', role: 'secretary')),
    ];
    _submitted.value = false;
    _save();
  }

  void edit(int id, {String? email, String? role, String? identifier}) {
    _rows.value = [
      for (final entry in entries)
        if (entry.id != id)
          entry
        else
          (
            id: id,
            input: StaffInput(
              email: email ?? entry.input.email,
              role: role ?? entry.input.role,
              identifier: identifier ?? entry.input.identifier,
            ),
          ),
    ];
    _save();
  }

  void remove(int id) {
    _rows.value = entries.where((entry) => entry.id != id).toList();
    _save();
  }

  void submit({bool skipIncomplete = false}) {
    if (skipIncomplete) {
      _rows.value = entries.where(_complete).toList();
      _save();
    }
    _submitted.value = true;
    if (_review.value.ownerIssue != null) ownerFocus.requestFocus();
    if (_review.value.valid) _continue();
  }
}

/// Removing a row closes its child scope and releases both input fields.
class StaffInviteFields extends LevitController {
  StaffInviteFields(this._initial);
  final StaffInput _initial;
  late final email = own(TextEditingController(text: _initial.email));
  late final identifier = own(TextEditingController(text: _initial.identifier));
}
