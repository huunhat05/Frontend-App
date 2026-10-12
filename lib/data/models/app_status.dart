// ── App status models ──────────────────────────────────────────────────────────
// Matches the `result` field returned by GET /api/v1/app/status.
//
// Field semantics (from backend contract):
//   maintenance  — full-screen blocker when active; allowLogin controls whether
//                  /auth/* routes remain reachable.
//   update       — NULL when the request omitted ?currentVersion; present when
//                  the version param was supplied.  hasUpdate drives the dialog.
//   announcement — shown after login until the user hides that id.
//                  hasAnnouncement drives display.

class MaintenanceStatus {
  final bool active;
  final String? message;
  final bool allowLogin;

  const MaintenanceStatus({
    required this.active,
    required this.message,
    required this.allowLogin,
  });

  factory MaintenanceStatus.fromJson(Map<String, dynamic> json) {
    return MaintenanceStatus(
      active: json['active'] as bool? ?? false,
      message: json['message'] as String?,
      allowLogin: json['allowLogin'] as bool? ?? false,
    );
  }
}

class UpdateInfo {
  final bool hasUpdate;
  final bool forceUpdate;
  final String latestVersion;
  final String title;
  final String description;
  final String updateUrl;

  const UpdateInfo({
    required this.hasUpdate,
    required this.forceUpdate,
    required this.latestVersion,
    required this.title,
    required this.description,
    required this.updateUrl,
  });

  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    return UpdateInfo(
      hasUpdate: json['hasUpdate'] as bool? ?? false,
      forceUpdate: json['forceUpdate'] as bool? ?? false,
      latestVersion: json['latestVersion'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      updateUrl: json['updateUrl'] as String? ?? '',
    );
  }
}

class Announcement {
  final bool hasAnnouncement;
  final String? id;
  final String? title;
  final String? message;
  final String? actionUrl;

  const Announcement({
    required this.hasAnnouncement,
    required this.id,
    required this.title,
    required this.message,
    required this.actionUrl,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      hasAnnouncement: json['hasAnnouncement'] as bool? ?? false,
      id: json['id'] as String?,
      title: json['title'] as String?,
      message: json['message'] as String?,
      actionUrl: json['actionUrl'] as String?,
    );
  }
}

class AppStatus {
  final MaintenanceStatus maintenance;

  /// Null when the request omitted the currentVersion query parameter.
  final UpdateInfo? update;

  final Announcement announcement;

  const AppStatus({
    required this.maintenance,
    this.update,
    required this.announcement,
  });

  factory AppStatus.fromJson(Map<String, dynamic> json) {
    return AppStatus(
      maintenance: MaintenanceStatus.fromJson(
        json['maintenance'] as Map<String, dynamic>,
      ),
      update: json['update'] != null
          ? UpdateInfo.fromJson(json['update'] as Map<String, dynamic>)
          : null,
      announcement: Announcement.fromJson(
        json['announcement'] as Map<String, dynamic>,
      ),
    );
  }

  /// All-false status used as a safe fallback on network errors so the app
  /// remains usable when the status endpoint is unreachable.
  factory AppStatus.benign() => const AppStatus(
        maintenance: MaintenanceStatus(
          active: false,
          message: null,
          allowLogin: false,
        ),
        update: null,
        announcement: Announcement(
          hasAnnouncement: false,
          id: null,
          title: null,
          message: null,
          actionUrl: null,
        ),
      );
}
