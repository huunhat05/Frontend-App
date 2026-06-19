# Snaf — Frontend

> Community platform for student entrepreneurs.
> Ứng dụng cộng đồng dành cho sinh viên khởi nghiệp.

Snaf là một ứng dụng **Flutter** chạy trên **nền web** (Flutter Web). Repo này chứa
toàn bộ phần frontend: giao diện, điều hướng (routing) và state management. Hiện tại
app chưa kết nối backend thật — luồng đăng nhập / onboarding được giả lập (mock) bằng
`shared_preferences` để có thể demo và test full luồng UI.

---

## 1. Yêu cầu môi trường (Prerequisites)

| Công cụ            | Phiên bản khuyến nghị        | Ghi chú                                       |
| ------------------ | ---------------------------- | --------------------------------------------- |
| Flutter SDK        | **3.44.x** (channel stable)  | Bản app đang dùng: Flutter 3.44.2 / Dart 3.12 |
| Dart SDK           | `>=3.3.0 <4.0.0`             | Đi kèm Flutter, không cần cài riêng           |
| Trình duyệt        | Chrome (khuyến nghị)         | Dùng để chạy & debug web                      |
| Git                | bất kỳ                       | Để clone & cộng tác                           |

Kiểm tra môi trường sau khi cài Flutter:

```bash
flutter --version          # xác nhận Flutter 3.44.x, Dart 3.12.x
flutter doctor             # đảm bảo Chrome được nhận diện cho web
flutter devices            # phải thấy "Chrome (web)" trong danh sách
```

> ⚠️ App này **chỉ build cho web** (chỉ có thư mục `web/`, chưa có `android/`, `ios/`).
> Mọi lệnh chạy / build đều dùng target `-d chrome` hoặc `-d web-server`.

---

## 2. Cài đặt & chạy thử trên web (Quick start — dưới 5 phút)

```bash
# 1. Clone repo
git clone <REPO_URL>
cd frontend

# 2. Tải dependencies
flutter pub get

# 3. Chạy app trên Chrome
flutter run -d chrome
```

Flutter sẽ tự mở Chrome và build app. Lần đầu sẽ hơi lâu (compile), các lần sau có
**hot reload** (nhấn `r` trong terminal) và **hot restart** (nhấn `R`).

### Các cách chạy khác

```bash
# Chạy bằng web-server (mở thủ công bằng trình duyệt, hữu ích khi test trên máy khác / LAN)
flutter run -d web-server --web-port 8080
# → mở http://localhost:8080

# Build bản production tĩnh (output vào thư mục build/web)
flutter build web --release
# Sau đó serve thư mục build/web bằng bất kỳ static server nào, ví dụ:
#   python -m http.server 8000 --directory build/web
```

### Test luồng đăng nhập (vì backend đang mock)

- Mở app → màn hình **Welcome** → **Login / Signup**.
- Nhấn đăng nhập với bất kỳ thông tin nào: trạng thái đăng nhập được lưu vào
  `shared_preferences` (key `isAuthenticated`), app chuyển sang khu vực chính.
- Để "đăng xuất" và test lại từ đầu: dùng nút logout trong app, hoặc xoá site data
  của trang trong Chrome DevTools (Application → Storage → Clear site data).

---

## 3. Lệnh thường dùng

```bash
flutter pub get                 # cài / cập nhật dependencies
flutter run -d chrome           # chạy dev trên Chrome (có hot reload)
flutter analyze                 # lint & phân tích tĩnh (theo analysis_options.yaml)
dart format lib/                # format code
flutter test                    # chạy widget test (test/widget_test.dart)
flutter build web --release     # build production cho web
flutter clean                   # xoá cache build khi gặp lỗi lạ
```

---

## 4. Cấu trúc thư mục

```
frontend/
├── lib/
│   ├── main.dart                 # Entry point — ProviderScope + MaterialApp.router
│   ├── navigation/               # Định tuyến (go_router)
│   │   ├── app_router.dart       # routerProvider + redirect logic (auth gate)
│   │   ├── navigation_types.dart # AppRoutes — hằng số đường dẫn tập trung
│   │   ├── auth_flow.dart        # routes nhánh /auth/*
│   │   ├── onboarding_flow.dart  # route /onboarding
│   │   └── main_shell.dart       # ShellRoute + thanh nav cong (CurvedNavBar)
│   ├── providers/                # State management (Riverpod)
│   │   ├── auth_provider.dart    # AuthNotifier — trạng thái đăng nhập (mock)
│   │   └── onboarding_provider.dart
│   ├── screens/                  # Các màn hình UI
│   │   ├── auth/                 # welcome, login, signup, forgot_password
│   │   ├── onboarding/           # onboarding_screen
│   │   └── main/                 # home, stats, camera, messages, profile, explore
│   ├── theme/                    # Design system
│   │   ├── app_colors.dart       # Bảng màu thương hiệu + semantic
│   │   └── app_theme.dart        # ThemeData (Material 3, font Inter)
│   └── widgets/                  # Widget tái sử dụng (app_button, app_text_field)
├── assets/images/                # Icon PNG cho thanh nav
├── web/                          # index.html, manifest, favicon (target web)
├── test/                         # widget_test.dart
├── pubspec.yaml                  # khai báo dependencies & assets
└── analysis_options.yaml         # cấu hình lint
```

Xem chi tiết kiến trúc trong [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## 5. Tổng quan kiến trúc (tóm tắt)

- **UI framework:** Flutter (Material 3), font **Inter** qua `google_fonts`.
- **Điều hướng:** [`go_router`](https://pub.dev/packages/go_router) với **redirect tập
  trung** trong `app_router.dart` — quyết định người dùng được vào `/auth/*` hay khu
  vực chính dựa trên trạng thái đăng nhập.
- **State management:** [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod).
  Trạng thái auth/onboarding là các `ChangeNotifierProvider`; router lắng nghe
  `authProvider` để tự redirect khi đăng nhập/đăng xuất.
- **Lưu trữ:** `shared_preferences` (lưu cờ `isAuthenticated`, `hasCompletedOnboarding`).
- **Khu vực chính:** một `ShellRoute` bọc 5 tab (Home, Stats, Camera, Messages,
  Profile) với thanh điều hướng cong tự vẽ bằng `CustomPainter` (notch animation,
  FAB camera ở giữa).
- **Chưa có:** lớp gọi API/HTTP, model dữ liệu từ server, dependency injection cho
  service backend — đây là phần dev team cần bổ sung khi tích hợp API thật.

---

## 6. Đóng góp & quy trình Git

Xem [CONTRIBUTING.md](CONTRIBUTING.md) để biết quy ước branch, commit và pull request.

---

## 7. Tài nguyên Flutter

- [Flutter docs](https://docs.flutter.dev/)
- [Flutter Web](https://docs.flutter.dev/platform-integration/web)
- [go_router](https://pub.dev/packages/go_router) · [Riverpod](https://riverpod.dev/)
