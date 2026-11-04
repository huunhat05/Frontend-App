# Kiến trúc và bản đồ thư mục Frontend-App

> Hướng dẫn đọc mã nguồn Flutter bằng tiếng Việt. Tài liệu tập trung vào vai trò thư mục và cách các phần kết nối với nhau; hướng dẫn cập nhật production nằm trong `docs/`.

**Đọc nhanh:** mục 2 giải thích thư mục gốc; mục 3 giải thích từng nhóm mã nguồn; mục 4 nối các phần thành luồng; mục 5 chỉ vị trí cần mở khi sửa tính năng.

Xem [APP_FLOWS.md](APP_FLOWS.md) để đọc từng bước của 10 luồng nghiệp vụ, đặc biệt thời điểm UI, Provider, Repository và Model tham gia.

## 1. Tổng quan kiến trúc

Đây là ứng dụng **Flutter/Dart về dinh dưỡng/sức khỏe**: theo dõi bữa ăn, phân tích ảnh món ăn, thống kê, AI Coach, hồ sơ và gói Pro. Những công nghệ chính được khai báo trong `pubspec.yaml`:

| Thành phần | Công nghệ | Hiểu đơn giản |
| --- | --- | --- |
| Giao diện | Flutter | Dựng màn hình từ các widget. |
| State management | Riverpod | Giữ trạng thái và cung cấp dữ liệu/phụ thuộc cho UI. |
| Điều hướng | GoRouter | Quyết định màn hình ứng với đường dẫn và chuyển hướng. |
| HTTP | Dio | Gửi yêu cầu tới backend. |
| Lưu dữ liệu trên máy | SharedPreferences, FlutterSecureStorage | Lưu thiết lập/trạng thái và dữ liệu nhạy cảm theo từng cơ chế. |
| Sinh mã | build_runner, riverpod_generator | Sinh phần mã kết nối provider từ annotation. |

Mã nguồn được chia **theo tầng trách nhiệm**, sau đó chia theo nghiệp vụ trong mỗi tầng. Ví dụ, một tính năng có thể trải qua `screens/`, `widgets/`, `providers/` và `data/repositories/`, thay vì nằm trọn trong một thư mục `features/`.

Không nên gọi đây là Clean Architecture đầy đủ: repo không có các tầng `domain/`, `usecases/` riêng. Để đọc dễ hiểu, có thể xem đây là kiến trúc phân tầng với Riverpod và repository.

```text
Screen + Widget          hiển thị và nhận thao tác
       ↕
Riverpod Provider        trạng thái, tải dữ liệu, điều phối hành động
       ↓
Repository + Model       thao tác dữ liệu theo từng nghiệp vụ
       ↓
API client / Storage     HTTP tới backend hoặc lưu trên thiết bị
```

Đây là sơ đồ khái quát để đọc code, không có nghĩa mọi file đều tuân theo cùng một chuỗi gọi tuyệt đối.

## 2. Bản đồ thư mục gốc

| Thư mục | Chức năng | Khi nào cần quan tâm? |
| --- | --- | --- |
| `lib/` | Mã Dart chạy ứng dụng: UI, state, điều hướng, API và lưu trữ. | Hầu hết thay đổi tính năng. |
| `assets/` | Tài nguyên đóng gói cùng app. | Đổi hình, logo, font. |
| `assets/images/` | Logo, icon điều hướng và hình ảnh. | Sửa tài nguyên hình. |
| `assets/google_fonts/` | Font Inter, Baloo 2, Baloo Bhai 2, Fredoka được đóng gói. | Sửa typography; khai báo asset ở `pubspec.yaml`. |
| `android/` | Project native Android, Gradle, manifest, Activity và cấu hình release. | Quyền camera/lưu ảnh, icon, build hoặc ký APK/AAB. |
| `android/app/` | Module ứng dụng Android. | Cấu hình build app và source native. |
| `android/app/src/` | Manifest, Activity Kotlin, resource theo source set. | Sửa quyền, tích hợp native, splash/icon. |
| `docs/` | Hướng dẫn cập nhật production. | Tìm bối cảnh triển khai. |
| `test/` | Unit test, provider/flow test và widget test. | Kiểm tra logic và UI sau thay đổi. |
| `test/helpers/` | Fake repository dùng chung khi test. | Thay backend thật bằng dữ liệu kiểm thử. |
| `.dart_tool/` | Metadata package, cache công cụ, codegen/build Flutter. | Thường không sửa tay. |
| `build/` | Output và cache build/test/plugin. | Tìm artifact; không phải mã nguồn. |
| `android/.gradle/`, `android/build/` | Cache và output công cụ Android. | Chẩn đoán lỗi build; không phải nghiệp vụ. |
| `.idea/` | Cấu hình Android Studio/IntelliJ của môi trường làm việc. | Thiết lập IDE. |
| `.opencode/` | Cấu hình công cụ/agent cục bộ, có `agents/flutter-explainer.md`. | Cấu hình trợ lý phát triển; không chạy trong app. |
| `.git/` | Lịch sử, index, branch và metadata Git. | Git quản lý; không sửa trực tiếp. |

**File cấu hình gốc cần biết:**

- `pubspec.yaml`: tên/version app, dependency, asset; `pubspec.lock`: phiên bản dependency đã resolve.
- `analysis_options.yaml`: cấu hình lint Dart/Flutter.
- `README.md`: hướng dẫn dự án; `CONTRIBUTING.md`: quy ước làm việc, commit và PR.
- `.metadata`, `.flutter-plugins-dependencies`: metadata Flutter/plugin, không phải logic nghiệp vụ.
- `.gitignore`: các file/cache không đưa vào Git.
- `mcp.json`: cấu hình công cụ MCP phục vụ phát triển, không phải cấu hình runtime app.

**Platform:** cây mã nguồn hiện có target Android. Không có thư mục target `ios/`, `web/`, `windows/`, `linux/`, `macos/`. Artifact web cũ trong `build/` không đồng nghĩa repo hiện hỗ trợ build web.

## 3. Chi tiết mã nguồn `lib/`

### 3.1. Các tầng chính

| Đường dẫn | Vai trò |
| --- | --- |
| `lib/main.dart` | Điểm khởi động ứng dụng. |
| `lib/navigation/` | Router, quy tắc chuyển hướng, các flow điều hướng và khung màn hình chính. |
| `lib/screens/` | Các màn hình hoàn chỉnh mà người dùng truy cập. |
| `lib/widgets/` | Các khối UI nhỏ để ghép thành màn hình; có cả thành phần dùng chung lẫn thành phần riêng của nghiệp vụ. |
| `lib/providers/` | State và các hành động nghiệp vụ mà UI theo dõi/gọi thông qua Riverpod. |
| `lib/data/` | Kết nối API, lưu trữ trên máy, model và repository. |
| `lib/data/models/` | Các kiểu dữ liệu: người dùng, hồ sơ sức khỏe, bữa ăn, kết quả phân tích, thanh toán… |
| `lib/data/repositories/` | Các đầu mối truy cập dữ liệu theo nghiệp vụ, che bớt chi tiết HTTP khỏi tầng gọi. |
| `lib/theme/` | Theme, bảng màu và các token thiết kế dùng chung. |
| `lib/constants/` | Hằng số dùng chung, ví dụ nội dung thông báo trong `app_messages.dart`. |
| `lib/utils/` | Các tiện ích như validation, xử lý ảnh, debounce và logging. |

### 3.2. `screens/`: màn hình theo nhóm chức năng

| Thư mục | Chức năng | File tiêu biểu |
| --- | --- | --- |
| `lib/screens/auth/` | Chào mừng, đăng nhập, đăng ký, xác minh OTP, quên/đặt lại mật khẩu. | `login_screen.dart`, `verify_otp_screen.dart` |
| `lib/screens/onboarding/` | Màn hình hướng dẫn ban đầu. | `onboarding_screen.dart` |
| `lib/screens/main/` | Các màn hình chính: trang chủ, camera, kết quả dinh dưỡng, thống kê, AI Coach và hồ sơ. | `home_screen.dart`, `camera_screen.dart`, `nutrition_result_screen.dart` |
| `lib/screens/profile/` | Form hồ sơ sức khỏe và đổi mật khẩu. | `profile_form_screen.dart`, `change_password_screen.dart` |
| `lib/screens/profile/widgets/` | Widget riêng của form/kết quả hồ sơ, đặt gần màn hình sử dụng. | `profile_option_card.dart`, `profile_result_view.dart` |
| `lib/screens/pro/` | Gói Pro, checkout, thanh toán và màn hình thanh toán thành công; có helper xuất ảnh QR. | `pro_screen.dart`, `checkout_screen.dart`, `payment_screen.dart`, `qr_image_export.dart` |
| `lib/screens/app_status/` | Màn hình thông báo bảo trì. | `maintenance_screen.dart` |

**Phân biệt hai nơi có tên `profile`:** `screens/main/profile_screen.dart` là màn hình hồ sơ trong khu vực chính; `screens/profile/` chứa các màn hình chỉnh sửa/thiết lập liên quan.

### 3.3. `widgets/`: các mảnh ghép giao diện

| Thư mục | Vai trò |
| --- | --- |
| `lib/widgets/auth/` | Khối hero và nút xác thực Google. |
| `lib/widgets/brand/` | Logo và hiệu ứng nhận diện thương hiệu. |
| `lib/widgets/neu/` | Bộ UI phong cách neumorphism/clay: surface, card, button, text field, control và thông báo lỗi trường nhập. |
| `lib/widgets/nav_bar/` | Thanh điều hướng cong và painter vẽ hình dạng của thanh. |
| `lib/widgets/home/` | Các phần của trang chủ: header, hero, tracker, quick-add, nhiệm vụ, thành tích và các helper liên quan. |
| `lib/widgets/camera/` | Control chụp ảnh, overlay, placeholder và style cho màn camera. |
| `lib/widgets/nutrition/` | Thành phần hỗ trợ dinh dưỡng: trạng thái phân tích, điểm bữa ăn, form món ăn và sheet gợi ý. |
| `lib/widgets/nutrition/suggestions/` | Chi tiết UI gợi ý: card, chọn bữa, trạng thái và style. |
| `lib/widgets/nutrition_result/` | UI kết quả phân tích: ảnh xem lại, trạng thái đang phân tích, tổng dinh dưỡng, món có thể chỉnh sửa, ghi chú. |
| `lib/widgets/coach/` | Header, tin nhắn, trạng thái và empty state của AI Coach. |
| `lib/widgets/stats/` | Bộ chọn tuần, timeline bữa ăn, tổng kết ngày/tháng và lịch tháng. |
| `lib/widgets/profile/` | Header, nội dung và phần cài đặt của màn hồ sơ. |
| `lib/widgets/pro/` | Badge Pro, thẻ gói, danh sách quyền lợi, quota và paywall. |
| `lib/widgets/payment/` | Các card và panel phụ cho giao diện thanh toán. |
| `lib/widgets/review/` | Sheet đánh giá, bình luận, ảnh và host hiển thị lời nhắc đánh giá. |
| `lib/widgets/app_status/` | Dialog cập nhật phiên bản, thông báo chung và khung dialog dùng chung. |
| `lib/widgets/layout/` | Hiện rỗng, chưa có triển khai; không phải một tầng layout đang hoạt động. |

Các file ngay dưới `lib/widgets/` như `app_button.dart`, `app_text_field.dart`, `app_toast.dart` là thành phần dùng chung, không thuộc riêng một màn hình.

### 3.4. `providers/`, `data/` và các tầng hỗ trợ

`providers/` không có thư mục con theo feature; nhóm nghiệp vụ thể hiện qua tên file:

| Nhóm file | Phạm vi |
| --- | --- |
| `auth_provider.dart`, `onboarding_provider.dart`, `profile_provider.dart` | Phiên đăng nhập, onboarding và hồ sơ. |
| `home_provider.dart`, `nutrition_provider.dart`, `nutrition_actions.dart` | Dữ liệu trang chủ, dinh dưỡng và hành động liên quan bữa ăn. |
| `analysis_job_provider.dart`, `nutrition_result_provider.dart` | Trạng thái công việc phân tích và dữ liệu màn kết quả. |
| `coach_provider.dart` | Trạng thái chat AI Coach. |
| `subscription_provider.dart`, `checkout_provider.dart`, `payment_flow_provider.dart`, `pending_checkout_restore_provider.dart` | Quyền lợi Pro, checkout, thanh toán và khôi phục checkout đang dở. |
| `review_provider.dart`, `review_sheet_provider.dart` | Đánh giá ứng dụng và trạng thái form đánh giá. |
| `app_status_provider.dart` | Trạng thái hoạt động, cập nhật và thông báo của app. |

Trong `data/`:

- `api_client.dart` tập trung cơ chế HTTP dùng chung.
- `token_storage.dart` là đầu mối lưu/đọc token.
- `pending_checkout_store.dart` lưu thông tin checkout đang dở.
- `repositories/` chia đầu mối dữ liệu theo auth, profile, onboarding, home, nutrition, coach, subscription, review và app status.
- `models/` định nghĩa cấu trúc dữ liệu. Ví dụ `meal_entry.dart` là bữa ăn, `food_analysis.dart` là kết quả phân tích, `billing.dart` liên quan thanh toán; model không phải màn hình hay dịch vụ HTTP.

Các tầng hỗ trợ:

- `theme/app_theme.dart`, `app_colors.dart`, `neu_tokens.dart`: theme toàn app và thông số thiết kế; widget trong `widgets/neu/` dùng các giá trị này để dựng UI.
- `constants/app_messages.dart`: gom thông điệp dùng chung.
- `utils/validators.dart`: kiểm tra dữ liệu nhập; `picked_image.dart`, `image_compress.dart`: xử lý ảnh; `debounced_request_runner.dart`: hỗ trợ trì hoãn/gom yêu cầu; các helper meal/review/maintenance và `app_logger.dart` phục vụ từng luồng.

### 3.5. `navigation/`: đường đi giữa các màn hình

- `app_router.dart`: dựng GoRouter, ghép route và lắng nghe các state ảnh hưởng quyền truy cập.
- `redirect_logic.dart`: hàm thuần `resolveRedirect` quyết định chuyển hướng.
- `auth_flow.dart`, `onboarding_flow.dart`, `profile_flow.dart`, `pro_flow.dart`: gom route theo luồng chức năng.
- `main_shell.dart`: khung **4 branch Home / Stats / AI Coach / Profile**, thanh điều hướng, chỉ báo phân tích và host lời nhắc đánh giá.
- `navigation_types.dart`: các kiểu dữ liệu hỗ trợ điều hướng; `page_transitions.dart`: hiệu ứng chuyển trang.
- Camera là nút giữa trên thanh điều hướng nhưng mở **route riêng**, không phải tab thứ năm. Màn kết quả dinh dưỡng cũng nằm ngoài shell.

### 3.6. DI và cơ chế lưu trữ

**DI (dependency injection)** nghĩa là cấp đối tượng phụ thuộc cho nơi cần dùng. Ở đây Riverpod làm việc đó: provider tạo `TokenStorage` → `ApiClient` → repository implementation; provider nghiệp vụ nhận repository qua `ref`. Không có container DI riêng hay thư mục `core/`.

- Production wiring dùng các implementation `Dio...Repository`; onboarding dùng `SharedPrefsOnboardingRepository`. Fake repository trong `test/helpers/` phục vụ test, không đại diện nguồn dữ liệu mặc định của app.
- State kết hợp AsyncNotifier sinh mã, FutureProvider, StateProvider, NotifierProvider và state cục bộ trong widget. Không phải mọi logic UI đều đã chuyển vào notifier.
- `token_storage.dart` dùng secure storage cho token/email. SharedPreferences được dùng cho onboarding, ẩn announcement, pending checkout và điều kiện nhắc review.
- Chưa thấy local database hay hàng đợi đồng bộ offline. Cache trong provider không đồng nghĩa dữ liệu được lưu bền qua lần tắt app.
- `api_client.dart` tập trung Bearer token, refresh/retry khi 401 và xử lý lỗi chung. Có thể override base URL bằng `SNAF_API_BASE_URL`; không cần sửa từng screen để đổi backend.

## 4. Các luồng hoạt động chính

### 4.1. Khởi động và kiểm soát màn hình được truy cập

```text
main()
  → Flutter binding + xử lý lỗi + portrait/system UI + prewarm font
  → ProviderScope
  → SnafApp
  → MaterialApp.router + AppTheme.light + routerProvider
  → resolveRedirect dựa trên state
```

`app_router.dart` lắng nghe auth, onboarding, app-status và profile để đánh giá lại redirect mà không dựng lại router mỗi lần. Trong `redirect_logic.dart`, thứ tự chính là:

1. Chờ auth/onboarding hết loading.
2. Kiểm tra bảo trì; có ngoại lệ route auth khi cấu hình `allowLogin` cho phép.
3. Chưa đăng nhập → khu vực auth.
4. Chưa onboarding → onboarding.
5. Hồ sơ chưa hoàn thiện → form thiết lập hồ sơ.
6. Đủ điều kiện → Home nếu đang ở khu vực auth/onboarding.

Lỗi tải profile không mặc định khóa toàn bộ main. Bảo trì được xử lý qua router; dialog cập nhật/announcement do `SnafApp` điều phối. Khi resume, app tải lại status và cập nhật dữ liệu theo ngày nếu ngày đã đổi.

### 4.2. Đăng nhập và phiên làm việc

```text
LoginScreen kiểm tra dữ liệu
  → AuthNotifier.login
  → AuthRepository: POST /auth/login
  → lưu token/email → auth = true
  → router tự xét onboarding/profile để chuyển màn hình
```

Google sign-in đổi Google ID token lấy session backend qua `/auth/google`. Đăng ký, OTP và reset mật khẩu không tự đồng nghĩa đã đăng nhập; đổi mật khẩu thành công dẫn tới logout.

Khi request protected gặp 401, `ApiClient` thử refresh và retry tối đa một lần; các request đồng thời dùng chung lần refresh. Refresh bị từ chối thì xóa token/ép logout; lỗi mạng hoặc 5xx khi refresh không tự xóa phiên. Cơ chế session generation ngăn phản hồi phiên cũ tác động lên phiên mới.

**Lưu ý:** bước khôi phục auth lúc khởi động chỉ kiểm tra token có tồn tại, không tự kiểm tra hạn JWT. Backend và cơ chế refresh vẫn cần xác minh phiên.

### 4.3. Chụp ảnh → phân tích → lưu bữa ăn

```text
Camera hoặc thư viện ảnh → xác nhận ảnh → NutritionResult
  → AnalysisJob → nén ảnh → POST /meals/analyze
  → chỉnh món → debounce POST /meals/score
  → POST /meals
  → refresh Home/Stats/tháng → clear job → Home
```

- `analysis_job_provider.dart` giữ job sống khi rời màn hình bằng provider không autoDispose. Đây **không phải** background service và không persist qua kill process.
- `nutrition_result_provider.dart` quản lý dữ liệu chỉnh sửa, rescore và lưu; màn hình lắng nghe event để toast/điều hướng.
- `nutrition_actions.dart` gom việc refresh các dữ liệu liên quan sau khi thay đổi bữa ăn.
- `meal_save_operation.dart` giữ idempotency key cho cùng payload khi retry, giúp tránh ghi trùng; lỗi refresh sau khi ghi không biến thao tác ghi đã thành công thành thất bại.
- `nutrition_provider.dart` có cache theo ngày, trả cache rồi tải lại, prefetch ngày kề và chặn phản hồi cũ ghi đè state mới.

`camera_placeholders.dart` là UI cho trạng thái chờ/lỗi/quyền truy cập, **không có nghĩa camera đang mock**.

### 4.4. Gói Pro → checkout → thanh toán

```text
Pro → CheckoutNotifier → POST /billing/checkout
  → lưu pending checkout theo tài khoản
  → vào payment route → kiểm tra đơn với server
  → PaymentFlow poll trạng thái
  → paid → refresh entitlements → màn thành công
```

`subscription_provider.dart` tải bảng giá từ `/billing/plans`, có fallback khi lỗi. Hiện phương thức khả dụng là `bankQr`; MoMo/VNPay có trong enum để dành, chưa nên coi là tích hợp hoạt động.

`payment_flow_provider.dart` quản lý polling, countdown, kiểm tra lại khi resume và hủy đơn. `pending_checkout_store.dart` lưu đơn đang dở, phân theo tài khoản; `pending_checkout_restore_provider.dart` xác minh lại với server khi vào payment route. Không đồng nghĩa app tự mở lại màn thanh toán sau mọi cold start.

Frontend đã có HTTP flow thực, nhưng **đọc mã frontend không chứng minh backend thanh toán hiện đã triển khai hoặc đang hoạt động**. Comment cũ nói billing chưa có backend cần đối chiếu implementation và môi trường thực tế.

### 4.5. Đánh giá ứng dụng

```text
Mở thủ công từ Profile hoặc đủ điều kiện nhắc sau lưu bữa AI
  → ReviewSheet → ReviewSheetNotifier
  → lấy review hiện có → upload ảnh nếu có
  → PUT /reviews/me → cập nhật cache và trạng thái đã review
```

`review_prompt.dart` tính điều kiện nhắc từ dữ liệu local; host chỉ hiển thị tại Home khi phù hợp và kiểm tra backend chưa có review. Đây là **đánh giá nội bộ gửi backend**, không phải tích hợp Google Play in-app review.

### 4.6. AI Coach

`ai_coach_screen.dart` và `widgets/coach/` hiển thị hội thoại; `coach_provider.dart` giữ state và gọi `coach_repository.dart` để làm việc với backend. Tên route `/main/messages` hiện trỏ tới AI Coach, không phải màn tin nhắn cộng đồng mock.

## 5. Muốn sửa tính năng thì tìm ở đâu?

| Muốn thay đổi | Bắt đầu ở đâu? | Các phần thường liên quan |
| --- | --- | --- |
| Giao diện đăng nhập/đăng ký | `lib/screens/auth/` | `widgets/auth/`, `providers/auth_provider.dart`, `data/repositories/auth_repository.dart` |
| Trang chủ, quick-add, tracker | `lib/screens/main/home_screen.dart` | `widgets/home/`, `providers/home_provider.dart`, `data/repositories/home_repository.dart` |
| Camera/chọn ảnh | `lib/screens/main/camera_screen.dart` | `widgets/camera/`, `utils/picked_image.dart`, `utils/image_compress.dart` |
| Phân tích và sửa kết quả bữa ăn | `lib/screens/main/nutrition_result_screen.dart` | `providers/analysis_job_provider.dart`, `providers/nutrition_result_provider.dart`, `widgets/nutrition_result/`, `data/repositories/nutrition_repository.dart` |
| Gợi ý món ăn | `lib/widgets/nutrition/suggestions/` | `widgets/nutrition/suggestions_sheet.dart`, `providers/nutrition_provider.dart` |
| Chat AI Coach | `lib/screens/main/ai_coach_screen.dart` | `widgets/coach/`, `providers/coach_provider.dart`, `data/repositories/coach_repository.dart` |
| Thống kê tuần/tháng | `lib/screens/main/stats_screen.dart` | `widgets/stats/`, `providers/nutrition_provider.dart` |
| Hồ sơ sức khỏe | `lib/screens/profile/profile_form_screen.dart` | `providers/profile_provider.dart`, `data/repositories/profile_repository.dart`, `data/models/health_profile.dart` |
| Gói Pro và thanh toán | `lib/screens/pro/` | `widgets/pro/`, `widgets/payment/`, các provider checkout/payment/subscription và `data/repositories/subscription_repository.dart` |
| Đánh giá ứng dụng | `lib/widgets/review/` | `providers/review_provider.dart`, `providers/review_sheet_provider.dart`, `data/repositories/review_repository.dart` |
| Maintenance/cập nhật/thông báo | `lib/screens/app_status/`, `lib/widgets/app_status/` | `providers/app_status_provider.dart`, `data/repositories/app_status_repository.dart`, `navigation/redirect_logic.dart` |
| Quy tắc truy cập màn hình | `lib/navigation/redirect_logic.dart` | `navigation/app_router.dart`, các file `navigation/*_flow.dart`, provider auth/profile/onboarding |
| Màu sắc, typography, độ nổi UI | `lib/theme/` | `lib/widgets/neu/`; tránh hard-code style lặp lại ở nhiều screen |
| Cách gọi API/token | `lib/data/api_client.dart` | `data/token_storage.dart`, repository tương ứng và thư mục `test/` ở root |

Đường dẫn rút gọn trong cột cuối được hiểu là nằm dưới `lib/`, ngoại trừ `test/` đã ghi rõ ở root.

**Quy trình đọc một tính năng:** mở screen → tìm `ref.watch`/`ref.read` → mở provider → xem repository được gọi → xem model và API/storage. Sau đó quay lại các widget con để hiểu cách hiển thị.

**Khi thêm API:** khai báo/điều chỉnh model nếu cần → bổ sung repository → nối provider → cập nhật UI và test. Không thêm lời gọi Dio rải rác vào widget.

## 6. Kiểm thử, mã sinh tự động và lưu ý

### Kiểm thử

`test/` hiện tổ chức phần lớn theo tên tính năng, không chia nhiều tầng thư mục:

- Unit/model/utils: validation, API exception, model, debounce.
- Provider/flow: refresh token, nutrition, checkout/payment/restore, review, redirect.
- Widget: Home, thống kê/tháng, camera controls, hồ sơ, AI Coach, maintenance, login, toast…
- `test/helpers/fake_repositories.dart`: fake dữ liệu và repository để test độc lập với backend.
- `test/widget_test.dart`: smoke test dựng app, **không phải** kiểm thử end-to-end.

Chưa thấy thư mục `integration_test/`. Test widget camera không xác minh camera phần cứng. Tài liệu này được tổng hợp bằng đọc mã nguồn, **không khẳng định test/build đã chạy thành công**.

### Mã sinh tự động

- Các file `lib/providers/*.g.dart` được sinh từ annotation Riverpod; sửa file `.dart` gốc, không sửa trực tiếp `.g.dart`.
- Sau khi sửa provider dùng codegen, chạy `dart run build_runner build --delete-conflicting-outputs`; tuân theo `CONTRIBUTING.md` về commit file sinh.
- Sau thay đổi logic, nên chạy `flutter analyze` và `flutter test` trên môi trường đã cấu hình.
- Không suy luận chức năng hiện tại từ cache `.dart_tool/` hay output `build/`.

### Thứ tự đọc gợi ý cho người mới

1. `pubspec.yaml`: nắm dependency và asset.
2. `lib/main.dart`: app được dựng như thế nào.
3. `lib/navigation/app_router.dart` và `redirect_logic.dart`: màn hình nào được vào, điều kiện là gì.
4. Chọn một screen đơn giản, theo `ref.watch` đến provider rồi đến repository/model.
5. Đọc `lib/theme/` và `lib/widgets/neu/` trước khi thêm UI để giữ thiết kế nhất quán.
6. Đọc test cùng tính năng và `CONTRIBUTING.md` trước khi sửa code.

### Các điểm tài liệu/cấu hình dễ gây hiểu nhầm

- `pubspec.yaml` còn mô tả sản phẩm là cộng đồng sinh viên khởi nghiệp, nhưng nghiệp vụ hiện tại là dinh dưỡng/sức khỏe. Comment Dio về endpoint chưa active cũng không nên dùng để kết luận toàn app đang mock.
- Khoảng SDK khai báo trong pubspec rộng hơn yêu cầu dependency lock hiện tại; khi cài môi trường, đối chiếu `pubspec.lock` và README thay vì chỉ nhìn `>=3.3.0`.
- Font có asset đóng gói, nhưng không nên khẳng định app tuyệt đối không fetch font mạng vì cấu hình tắt runtime fetching trong `main.dart` đang bị comment.
- Android release yêu cầu cấu hình/khóa ký phù hợp; không đưa khóa ký, token hay giá trị nhạy cảm vào tài liệu hoặc Git.
- [Hướng dẫn cập nhật production](docs/PRODUCTION_UPDATE.md) là nguồn bối cảnh; trạng thái triển khai thực tế cần xác minh riêng.
