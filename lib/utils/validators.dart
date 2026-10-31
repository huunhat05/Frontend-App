// Quy tắc kiểm tra form dùng chung cho các màn đăng nhập / đăng ký / đặt lại /
// đổi mật khẩu. Thông báo lỗi do từng màn tự giữ (câu chữ mỗi màn hơi khác nhau).

/// Định dạng email cơ bản (cố ý không bao quát hết RFC 5321).
final RegExp kEmailRegex =
    RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$');

/// Mật khẩu: ít nhất 1 chữ thường, 1 chữ hoa, 1 chữ số (khớp backend).
final RegExp kPasswordRegex = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).+$');

const int kPasswordMinLength = 8;
const int kPasswordMaxLength = 64;

/// [email] đã được trim bởi người gọi (các màn đều truyền `v.trim()`).
bool isValidEmail(String email) => kEmailRegex.hasMatch(email);

/// Có đủ chữ thường, chữ hoa và chữ số (không kiểm tra độ dài).
bool hasPasswordMix(String password) => kPasswordRegex.hasMatch(password);

/// Độ dài nằm trong [kPasswordMinLength], [kPasswordMaxLength].
bool isPasswordLengthValid(String password) =>
    password.length >= kPasswordMinLength &&
    password.length <= kPasswordMaxLength;
