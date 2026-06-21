/// Lightweight auth model — ready to deserialize a real API response.
/// The SharedPreferences implementation populates only [isAuthenticated];
/// swap the repository implementation when real endpoints are wired.
class AuthUser {
  final String? id;
  final String? email;
  final String? displayName;
  final bool isAuthenticated;

  const AuthUser({
    this.id,
    this.email,
    this.displayName,
    required this.isAuthenticated,
  });

  /// Unauthenticated sentinel.
  static const unauthenticated = AuthUser(isAuthenticated: false);

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String?,
      email: json['email'] as String?,
      displayName: json['displayName'] as String?,
      isAuthenticated: json['isAuthenticated'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'isAuthenticated': isAuthenticated,
      };

  @override
  String toString() =>
      'AuthUser(id: $id, email: $email, isAuthenticated: $isAuthenticated)';
}
