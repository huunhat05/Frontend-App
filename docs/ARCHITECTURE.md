# Snaf Frontend — Kiến trúc

Tài liệu này mô tả kiến trúc code base để dev team nắm nhanh trước khi phát triển tiếp.

---

## 1. Bối cảnh & mục tiêu

- **Sản phẩm:** Snaf — nền tảng cộng đồng cho sinh viên khởi nghiệp.
- **Phạm vi repo:** chỉ frontend, **target web** (Flutter Web).
- **Trạng thái:** UI hoàn chỉnh cho các luồng chính; **backend đang được mock** ở tầng
  provider. Mục tiêu kế tiếp của dev team là thay phần mock bằng API thật.

## 2. Stack công nghệ

| Lớp                | Lựa chọn                          |
| ------------------ | --------------------------------- |
| UI                 | Flutter, Material 3, font Inter   |
| Điều hướng         | `go_router` ^14.2                 |
| State management   | `flutter_riverpod` ^2.5           |
| Lưu trữ cục bộ     | `shared_preferences` ^2.3         |
| Ảnh / SVG          | `cached_network_image`, `flutter_svg` |
| Utils              | `intl`                            |
| Codegen (dev)      | `build_runner`, `riverpod_generator` |

## 3. Sơ đồ tổng thể

```
                         main.dart
                  (ProviderScope → SnafApp)
                            │
                  MaterialApp.router(theme, router)
                            │
                     routerProvider  ──────────────► AppTheme.light
                            │                          (theme/)
        ┌───────────────────┼────────────────────┐
        │ redirect() lắng nghe authProvider       │
        ▼                   ▼                      ▼
   authRoutes        onboardingRoutes        mainShellRoute
   (/auth/*)          (/onboarding)           (ShellRoute)
   welcome            onboarding              ┌─────────────────────┐
   login                                      │  CurvedNavBar       │
   signup                                     │  Home  Stats        │
   forgot-password                            │  Camera(FAB)        │
                                              │  Messages  Profile  │
                                              └─────────────────────┘
```

## 4. Điều hướng (Navigation)

Tất cả định tuyến nằm trong `lib/navigation/`.

- **`navigation_types.dart`** — `AppRoutes`: nguồn duy nhất chứa mọi đường dẫn dạng
  hằng số (vd `/auth/welcome`, `/main/home`). Luôn tham chiếu hằng số này thay vì
  viết string thủ công.
- **`app_router.dart`** — `routerProvider` tạo `GoRouter` với một hàm **`redirect`**
  tập trung:
  - Nếu **chưa đăng nhập** → ép về `/auth/welcome` (trừ khi đã ở trong `/auth/*`).
  - Nếu **đã đăng nhập** mà cố vào `/auth/*` hoặc `/onboarding` → đẩy về `/main/home`.
  - `_RouterNotifier` lắng nghe `authProvider` và gọi `notifyListeners()` để router
    **tự redirect** ngay khi trạng thái đăng nhập đổi.
- **`auth_flow.dart` / `onboarding_flow.dart`** — khai báo các `GoRoute` cho từng nhánh.
- **`main_shell.dart`** — `ShellRoute` bọc 5 tab chính + `MainShell` (Scaffold) chứa
  **`_CurvedNavBar`**: thanh nav bo cong tự vẽ bằng `CustomPainter`
  (`_NavBarPainter`), có notch trượt mượt theo tab active và FAB Camera ở giữa.
  Khi vào tab Camera, nav bar bị ẩn để camera chiếm toàn màn hình.

## 5. State management (Riverpod)

Đặt trong `lib/providers/`. Pattern hiện tại: `ChangeNotifier` + `ChangeNotifierProvider`.

- **`auth_provider.dart`** — `AuthNotifier`:
  - `isAuthenticated`, `isLoading`.
  - `login()` / `logout()` ghi/xoá cờ `isAuthenticated` trong `shared_preferences`.
  - **Đây là điểm mock cần thay** bằng gọi API thật + lưu token.
- **`onboarding_provider.dart`** — `OnboardingNotifier`: cờ `hasCompletedOnboarding`.

> Lưu ý cho dev: project đã khai báo `riverpod_generator` + `riverpod_annotation`
> trong dev dependencies. Nếu mở rộng, có thể cân nhắc chuyển sang provider dạng
> code-gen (`@riverpod`) cho các service/API mới, và chạy `dart run build_runner build`.

## 6. Theme & Design system

`lib/theme/`:

- **`app_colors.dart`** — `AppColors`: màu thương hiệu (`primary 0xFF4F46E5`,
  `secondary 0xFF7C3AED`), gradient, màu semantic (success/error/warning) và neutral.
- **`app_theme.dart`** — `AppTheme.light`: `ThemeData` Material 3, seed từ
  `AppColors.primary`, font Inter, và style sẵn cho input / button / card / nav bar.

`lib/widgets/` chứa widget tái sử dụng (`app_button.dart`, `app_text_field.dart`) — ưu
tiên dùng lại thay vì tạo widget mới trùng chức năng.

## 7. Luồng dữ liệu (Data flow)

1. App khởi động → `AuthNotifier._init()` đọc `shared_preferences` (giai đoạn
   `isLoading = true`, router không redirect).
2. Khi đọc xong → `notifyListeners()` → router chạy `redirect` → đưa user vào đúng khu vực.
3. User thao tác login/logout → notifier cập nhật prefs + `notifyListeners()` → router
   tự điều hướng lại.

## 8. Điểm cần lưu ý / Hướng mở rộng

- **Tích hợp API:** thêm package HTTP (vd `dio`/`http`), tạo lớp `services/` +
  `models/`, và thay phần mock trong `auth_provider.dart`.
- **Quản lý token:** hiện chỉ lưu cờ boolean; khi có backend cần lưu access/refresh
  token an toàn.
- **Đa nền tảng:** repo mới chỉ có target `web`. Nếu cần mobile, chạy
  `flutter create --platforms=android,ios .` để sinh thêm thư mục nền tảng.
- **Testing:** mới có 1 widget test mẫu — nên bổ sung test cho provider & navigation.
