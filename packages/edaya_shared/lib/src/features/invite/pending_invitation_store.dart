import 'package:shared_preferences/shared_preferences.dart';

/// Lives only while the app is open, including an ordinary sign-in detour.
class PendingInvitationStore {
  String? token;
  String? routePath;
  Map<String, dynamic>? review;
  String? requestId;
  String? origin;
  bool resumeAfterLogin = false;
  bool signInAfterSwitch = false;

  Future<void> hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('edaya_pending_invitation_token');
    await prefs.remove('edaya_pending_invitation_expires_at');
  }

  Future<void> clear() async {
    token = null;
    routePath = null;
    review = null;
    requestId = null;
    origin = null;
    resumeAfterLogin = false;
    signInAfterSwitch = false;
  }
}
