/// Model auth gọn nhẹ — sẵn sàng deserialize response API thật.
/// Implementation SharedPreferences chỉ điền [isAuthenticated]; đổi
/// repository khi nối endpoint thật.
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

  /// Sentinel cho trạng thái chưa đăng nhập.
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
