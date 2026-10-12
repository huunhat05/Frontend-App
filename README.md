# Snaf — Frontend

> Ứng dụng theo dõi dinh dưỡng: chụp món ăn, AI tính calo và các chất, theo dõi mục tiêu mỗi ngày.

Snaf là ứng dụng **Flutter** chạy trên **Android** và **web** (webapp trên điện thoại và
bản PC). Repo này chứa toàn bộ frontend: giao diện, điều hướng, state management và
lớp gọi API. App kết nối **backend thật** (repo `Backend-App`); ngoài ra có **chế độ
demo** chạy hoàn toàn bằng dữ liệu giả trong máy để xem giao diện mà không cần server.

Các chức năng chính:

- Đăng ký / đăng nhập (email + OTP, Google), quên mật khẩu.
- Hồ sơ sức khỏe → tính mục tiêu calo, đạm, béo, bột mỗi ngày.
- Chụp hoặc chọn ảnh món ăn → AI phân tích dinh dưỡng và chấm điểm bữa ăn.
- Nhật ký theo ngày và tổng quan theo tháng, ghi cân nặng.
- Gợi ý món còn thiếu, AI Coach (chat tư vấn).
- Trang Home: chuỗi ngày, điểm, nhiệm vụ, huy hiệu.
- Gói Free / Pro và thanh toán bằng QR chuyển khoản.

---

## 1. Yêu cầu môi trường

| Công cụ      | Phiên bản                   | Ghi chú                                       |
| ------------ | --------------------------- | --------------------------------------------- |
| Flutter SDK  | **3.44.x** (channel stable) | Đang dùng Flutter 3.44.2 / Dart 3.12          |
| Dart SDK     | `>=3.3.0 <4.0.0`            | Đi kèm Flutter                                |
| Chrome       | bất kỳ bản mới              | Chạy và debug web                             |
| Android SDK  | theo `flutter doctor`       | Chỉ cần khi build / chạy trên Android         |

```bash
flutter --version
flutter doctor
flutter devices
```

Repo có target **`web/`** và **`android/`**. Chưa có `ios/`.

---

## 2. Chạy thử

```bash
git clone https://github.com/Snaf-App/Frontend-App.git
cd Frontend-App
flutter pub get

flutter run -d chrome          # web
flutter run                    # thiết bị / máy ảo Android đang kết nối
```

Mặc định app gọi backend ở `https://snaf.xemtruyen.live/api/v1`. Đổi sang server khác
bằng `--dart-define` (xem mục 3).

### Chế độ demo (không cần backend)

Ở màn đăng nhập, dùng tài khoản demo `khoi@gmail.com` / `12345`. Khi đó mọi dữ liệu
(nhật ký, gợi ý, Coach, thanh toán...) do `lib/data/demo/` sinh ra trong bộ nhớ.

- Bản debug (`flutter run`): tài khoản demo **bật sẵn**.
- Bản release: **tắt** theo mặc định, phải bật bằng `--dart-define=SNAF_DEMO_LOGIN=true`.

---

## 3. Cấu hình lúc build (`--dart-define`)

| Biến                       | Mặc định                                  | Ý nghĩa                                                        |
| -------------------------- | ----------------------------------------- | -------------------------------------------------------------- |
| `SNAF_API_BASE_URL`        | `https://snaf.xemtruyen.live/api/v1`      | Địa chỉ backend                                                |
| `GOOGLE_SERVER_CLIENT_ID`  | client ID trong `lib/data/api_client.dart` | OAuth client loại "Web" để đăng nhập Google                    |
| `SNAF_DEMO_LOGIN`          | `true` ở debug, `false` ở release         | Cho phép đăng nhập tài khoản demo                              |
| `SNAF_NEU_RASTER_CACHE`    | `true`                                    | Cache ảnh bóng neumorphism trên web; tắt khi cần debug hiển thị |

Ví dụ:

```bash
flutter run -d chrome --dart-define=SNAF_API_BASE_URL=http://localhost:8080/api/v1
```

---

## 4. Build

```bash
# Web (output: build/web) — bản đang dùng để deploy
flutter build web --wasm

# Web kèm tài khoản demo
flutter build web --wasm --dart-define=SNAF_DEMO_LOGIN=true

# Android
flutter build apk --release
```

Xem thử bản web đã build bằng một static server bất kỳ, ví dụ:

```bash
python -m http.server 8000 --directory build/web
```

`android/gradle.properties` đã giới hạn RAM và số worker của Gradle để build không
chiếm hết máy; chỉnh ở đó nếu máy mạnh hơn.

---

## 5. Lệnh thường dùng

```bash
flutter pub get                                        # cài / cập nhật dependencies
flutter analyze                                        # lint và phân tích tĩnh
flutter test                                           # chạy toàn bộ test trong test/
dart run build_runner build --delete-conflicting-outputs   # sinh lại các file *.g.dart
flutter clean                                          # xoá cache build khi gặp lỗi lạ
```

Chạy `build_runner` sau khi sửa provider có annotation `@riverpod` (các file
`lib/providers/*.g.dart` là code sinh tự động, không sửa tay).

---

## 6. Cấu trúc thư mục

```
Frontend-App/
├── lib/
│   ├── main.dart                 # Entry point; hộp thoại cập nhật / thông báo
│   ├── data/
│   │   ├── api_client.dart       # Dio + gắn token + tự refresh khi 401
│   │   ├── token_storage.dart    # Lưu access/refresh token
│   │   ├── models/               # Model dữ liệu từ API
│   │   ├── repositories/         # Interface + bản gọi API thật (Dio*)
│   │   └── demo/                 # Bản giả cho chế độ demo (Demo* + DemoStore)
│   ├── navigation/               # go_router: route, redirect, shell có thanh nav
│   ├── providers/                # State management (Riverpod)
│   ├── screens/
│   │   ├── auth/                 # welcome, login, signup, OTP, quên / đặt lại mật khẩu
│   │   ├── onboarding/
│   │   ├── profile/              # form hồ sơ sức khỏe, đổi mật khẩu
│   │   ├── main/                 # home, stats, camera, kết quả phân tích, AI Coach, profile
│   │   ├── pro/                  # Snaf Pro, chọn gói, thanh toán QR
│   │   └── app_status/           # màn bảo trì
│   ├── theme/                    # app_colors, app_theme, neu_tokens
│   ├── utils/                    # responsive, nén ảnh, chọn ảnh theo nền tảng
│   └── widgets/
│       ├── neu/                  # Bộ widget giao diện dùng chung (nút, thẻ, ô nhập, chip)
│       ├── nav_bar/              # Thanh nav cong (mobile) và thanh bên (PC)
│       └── ...                   # nutrition, stats, pro, auth, layout, app_status, brand
├── assets/                       # Ảnh và font đóng gói sẵn
├── android/                      # Target Android
├── web/                          # index.html, manifest, icon
├── test/                         # Unit test và widget test
└── docs/ARCHITECTURE.md
```

Chi tiết kiến trúc: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## 7. Đóng góp

Xem [CONTRIBUTING.md](CONTRIBUTING.md) để biết quy ước branch, commit và pull request.
