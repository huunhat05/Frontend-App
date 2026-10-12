# Snaf Frontend — Kiến trúc

Tài liệu này mô tả kiến trúc code để nắm nhanh trước khi phát triển tiếp.

---

## 1. Bối cảnh

- **Sản phẩm:** Snaf — theo dõi dinh dưỡng bằng ảnh chụp món ăn, có AI phân tích, gợi ý
  món và AI Coach.
- **Phạm vi repo:** frontend Flutter, chạy trên **Android** và **web** (webapp trên điện
  thoại và bản PC). Chưa có target iOS.
- **Backend:** repo `Backend-App` (Spring Boot). Mọi dữ liệu đi qua REST API; app còn có
  **chế độ demo** thay toàn bộ lớp dữ liệu bằng bản giả trong bộ nhớ.

## 2. Stack công nghệ

| Lớp                 | Lựa chọn                                                         |
| ------------------- | ---------------------------------------------------------------- |
| UI                  | Flutter, Material 3, font đóng gói sẵn qua `google_fonts`        |
| Điều hướng          | `go_router` ^14.2 (`StatefulShellRoute` cho các tab chính)       |
| State management    | `flutter_riverpod` ^2.5 + `riverpod_annotation` (code-gen)       |
| Gọi API             | `dio` ^5.7                                                       |
| Lưu token           | `flutter_secure_storage`                                         |
| Lưu cục bộ khác     | `shared_preferences` (onboarding, thông báo đã ẩn...)            |
| Camera / ảnh        | `camera`, `image_picker`, `permission_handler`, `flutter_image_compress` |
| Đăng nhập Google    | `google_sign_in`, `google_sign_in_web`                           |
| Khác                | `cached_network_image`, `qr_flutter`, `package_info_plus`, `url_launcher`, `intl` |
| Codegen (dev)       | `build_runner`, `riverpod_generator`                             |

## 3. Các tầng

```
screens/ + widgets/        Giao diện. Đọc state qua ref.watch, gọi hành động qua notifier.
        │
providers/                 Riverpod: state theo màn / theo tính năng.
        │
data/repositories/         Interface + bản thật (Dio*) gọi API.
data/demo/                 Bản giả (Demo*) dùng chung DemoStore — cho chế độ demo.
        │
data/api_client.dart       Dio: gắn access token, tự refresh khi gặp 401.
data/token_storage.dart    Access / refresh token trong secure storage.
```

Mỗi tính năng có một `*RepositoryProvider` quyết định dùng bản thật hay bản demo dựa
trên `demoSessionProvider`. Màn hình và notifier không biết mình đang chạy với dữ liệu
nào.

## 4. Điều hướng

Tất cả nằm trong `lib/navigation/`.

- **`navigation_types.dart`** — `AppRoutes`: nguồn duy nhất của mọi đường dẫn. Luôn dùng
  hằng số này, không viết string tay.
- **`app_router.dart`** — `routerProvider` tạo `GoRouter` với một hàm `redirect` tập
  trung. `_RouterNotifier` lắng nghe các provider liên quan nên router tự chạy lại
  `redirect` khi trạng thái đổi. Thứ tự ưu tiên:
  1. **Bảo trì** (trạng thái app từ `GET /app/status`): chặn mọi route, hoặc chỉ cho vào
     `/auth/*` nếu `allowLogin`.
  2. **Chưa đăng nhập** → `/auth/welcome`.
  3. **Chưa xem onboarding** → `/onboarding`.
  4. **Hồ sơ sức khỏe chưa hoàn thiện** (`GET /profile` trả `completed == false`) →
     `/profile/setup`.
  5. Còn lại → khu vực chính.
- **`auth_flow.dart`, `onboarding_flow.dart`, `profile_flow.dart`, `pro_flow.dart`** —
  khai báo route của từng nhánh.
- **`main_shell.dart`** — `StatefulShellRoute.indexedStack` giữ trạng thái từng tab:
  Home, Thống kê, Camera, AI Coach, Hồ sơ. Màn hẹp dùng thanh nav cong ở đáy
  (`CurvedNavBar`, nút chụp ở giữa); màn rộng dùng thanh bên (`SideNavBar`).
- **`page_transitions.dart`** — hiệu ứng chuyển màn dùng chung.

Hộp thoại **cập nhật** và **thông báo** được mở từ `main.dart` qua `rootNavigatorKey`:
cập nhật hiện cả khi chưa đăng nhập; thông báo chỉ hiện sau khi đăng nhập và người dùng
có thể chọn không hiện lại.

## 5. State management

Đặt trong `lib/providers/`.

- Provider khai báo bằng `@riverpod` có file `*.g.dart` đi kèm (auth, onboarding,
  profile, nutrition, coach, app status). Sửa các provider này xong phải chạy
  `dart run build_runner build --delete-conflicting-outputs`. Không sửa tay `*.g.dart`.
- Một số provider viết tay (`home_provider.dart`, `subscription_provider.dart`,
  `demo_provider.dart`, và `nutritionMonthProvider`).
- Dữ liệu phụ thuộc nhau được làm mới bằng `ref.invalidate`: ví dụ thêm / sửa món hoặc
  ghi cân nặng sẽ làm mới cả `homeSummaryProvider` để điểm và nhiệm vụ ở Home cập nhật.
- Quyền theo gói (lượt AI còn lại, số ngày lịch sử xem được) nằm ở
  `entitlementsProvider`.

## 6. Giao diện

- **`lib/theme/neu_tokens.dart`** — bảng màu (`NeuTones`), bán kính, độ nổi và cách tính
  bóng. Đổi màu nút hoặc thẻ thì đổi ở đây, không hardcode trong màn hình.
- **`lib/widgets/neu/`** — bộ widget dùng chung: `NeuButton`, `NeuCard`, `NeuChip`,
  `NeuIconButton`, `NeuSegmented`, `NeuTextField`, `NeuFieldError`.
- **Nguyên tắc nổi / phẳng:** chỉ phần cần bấm hoặc quan trọng nhất mới nổi kiểu
  neumorphism (nút, ô nhập, thanh nav, chip đang chọn, và tối đa một hai thẻ chính mỗi
  trang qua `NeuCard(raised: true)`). Thẻ thông tin mặc định **phẳng** (nền + viền mảnh)
  để trang không chói.
- **Responsive:** `lib/utils/responsive.dart` — mobile `< 600`, tablet `600–1023`,
  desktop `>= 1024`. Giao diện mobile là gốc; tablet / desktop chỉ bổ sung bố cục
  (thường là hai cột).
- **`app_colors.dart` / `app_theme.dart`** — màu thương hiệu và `ThemeData` Material 3.

## 7. Chế độ demo

- Bật bằng `kDemoLoginEnabled` (`SNAF_DEMO_LOGIN`; mặc định bật ở debug, tắt ở release).
- Đăng nhập tài khoản demo → `demoSessionProvider` = `true` → mọi repository provider
  trả bản `Demo*`, tất cả dùng chung một `DemoStore` trong bộ nhớ.
- Các quy tắc tính toán phía backend (điểm bữa ăn, điểm và nhiệm vụ ở Home, gợi ý món)
  được **viết lại bằng Dart** trong `lib/data/demo/`. Khi đổi quy tắc ở backend cần cập
  nhật cả bản demo, nếu không số liệu demo sẽ lệch với bản thật.

## 8. Test

`test/` có unit test và widget test (model, điểm bữa ăn, luồng thanh toán, màn Pro, bố
cục responsive, màn Thống kê...). Chạy bằng `flutter test`.

Chưa có test cho: trang Home, chế độ Tháng, camera, hộp thoại thông báo.

## 9. Lưu ý khi phát triển

- Thêm API mới: model trong `data/models/`, interface + bản `Dio*` trong
  `data/repositories/`, bản `Demo*` trong `data/demo/`, rồi provider.
- Ảnh món ăn dùng URL ký tạm (query đổi mỗi lần tải) — khi hiển thị bằng
  `CachedNetworkImage` phải đặt `cacheKey` bỏ phần query, nếu không ảnh sẽ tải lại liên tục.
- Trên web, bóng neumorphism được vẽ sẵn thành ảnh và cache (`neu_surface.dart`) để cuộn
  không giật.
