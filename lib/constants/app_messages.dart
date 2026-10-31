/// Thông điệp hiển thị cho người dùng (toast, lỗi, fallback) — gom một chỗ.
abstract final class AppMessages {
  // ── Chung ───────────────────────────────────────────────────────────────────
  static const genericError = 'Có lỗi xảy ra, vui lòng thử lại.';
  static const loadDataFailed = 'Không tải được dữ liệu, vui lòng thử lại.';
  static const loadDayDataFailed =
      'Không tải được dữ liệu ngày này, vui lòng thử lại.';
  static const loadMonthDataFailed = 'Không tải được dữ liệu tháng này.';
  static const loadChatHistoryFailed = 'Không tải được lịch sử trò chuyện.';

  // ── Mạng (fallback của ApiException) ────────────────────────────────────────
  static const networkTimeout = 'Kết nối quá hạn, vui lòng thử lại.';
  static const networkError =
      'Không thể kết nối máy chủ, kiểm tra mạng và thử lại.';
  static const requestCancelled = 'Yêu cầu đã bị huỷ.';
  static String unknownServerError(int? statusCode) =>
      'Máy chủ trả về lỗi không xác định (HTTP $statusCode).';

  // ── Xác thực ────────────────────────────────────────────────────────────────
  static const passwordChanged =
      'Đổi mật khẩu thành công. Vui lòng đăng nhập lại.';
  static const passwordReset =
      'Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại.';
  static const otpResent = 'Đã gửi lại mã OTP, kiểm tra email của bạn.';
  static const otpResendFailed = 'Không gửi được mã, vui lòng thử lại.';
  static const otpSentIfEmailExists =
      'Nếu email tồn tại, mã OTP đã được gửi. Vui lòng kiểm tra hộp thư.';
  static const otpVerified = 'Xác thực thành công, hãy đăng nhập';
  static const checkEmailForOtp = 'Vui lòng kiểm tra email lấy mã OTP';

  // ── Hệ thống ────────────────────────────────────────────────────────────────
  static const stillInMaintenance =
      'Hệ thống vẫn đang bảo trì, vui lòng thử lại sau.';

  // ── Dinh dưỡng ──────────────────────────────────────────────────────────────
  static String addedFoodToMeal(String food, String meal) =>
      'Đã thêm $food vào $meal';
  static String addedSuggestionToDiary(String name) =>
      'Đã thêm "$name" vào nhật ký';
  static const analysisDone = 'AI đã phân tích xong món ăn';
  static const analysisFailed = 'Phân tích ảnh chưa thành công';
  static const coachAnswerCopied = 'Đã sao chép câu trả lời';

  // ── Cân nặng ────────────────────────────────────────────────────────────────
  static const weightOutOfRange = 'Cân nặng phải từ 30 đến 300 kg.';
  static const weightSaved = 'Đã lưu cân nặng.';

  // ── Thanh toán ──────────────────────────────────────────────────────────────
  static const paymentNotReceived =
      'Chưa nhận được thanh toán. Nếu đã chuyển, vui lòng đợi thêm ít phút.';
  static const checkPaymentFailed = 'Không kiểm tra được, vui lòng thử lại.';
  static const cancelFailed = 'Không huỷ được giao dịch, vui lòng thử lại.';
  static String copied(String label) => 'Đã sao chép $label';
  static const qrPermissionRequired = 'Cần cấp quyền lưu ảnh để tải mã QR.';
  static const qrNoSpace = 'Máy không đủ dung lượng để lưu ảnh.';
  static const qrSaved = 'Đã lưu mã QR vào thư viện ảnh';
  static const qrSaveFailed = 'Không lưu được mã QR, vui lòng chụp màn hình.';
  static const paymentPageOpenFailed = 'Không mở được trang thanh toán.';
  static const createTransactionFailed =
      'Không tạo được giao dịch, vui lòng thử lại.';
  static String promoEnded(String price) =>
      'Ưu đãi đã kết thúc, giá hiện tại là $price.';
  static String priceUpdated(String price) => 'Giá đã cập nhật: $price.';

  // ── Đánh giá ────────────────────────────────────────────────────────────────
  static const reviewThanks = 'Cảm ơn bạn đã đánh giá Snaf!';
  static const imageUploadFailed = 'Không tải được ảnh lên, vui lòng thử lại.';
  static const galleryOpenFailed =
      'Không mở được thư viện ảnh, vui lòng thử lại.';
  static String maxReviewImages(int max) => 'Chỉ đính kèm tối đa $max ảnh';
}
