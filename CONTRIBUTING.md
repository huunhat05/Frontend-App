# Đóng góp vào Snaf Frontend

Cảm ơn bạn đã tham gia phát triển Snaf! Tài liệu này mô tả quy trình làm việc chung.

## 1. Chuẩn bị môi trường

```bash
flutter --version    # cần Flutter 3.44.x (stable)
flutter pub get      # cài dependencies
flutter run -d chrome
```

Xem chi tiết trong [README.md](README.md) và kiến trúc trong
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## 2. Quy trình branch

- Không commit trực tiếp lên `main`.
- Tạo branch từ `main` theo quy ước:
  - `feat/<tên-tính-năng>` — tính năng mới
  - `fix/<tên-lỗi>` — sửa lỗi
  - `chore/<việc>` — cấu hình, dọn dẹp, không đổi logic
  - `docs/<nội-dung>` — tài liệu

```bash
git checkout main
git pull
git checkout -b feat/profile-edit
```

## 3. Quy ước commit

Dùng [Conventional Commits](https://www.conventionalcommits.org/):

```
feat: thêm màn hình chỉnh sửa profile
fix: sửa lỗi notch nav bar tràn góc bo
chore: cập nhật dependencies
docs: bổ sung hướng dẫn build web
```

## 4. Trước khi mở Pull Request

Chạy đủ các bước kiểm tra:

```bash
flutter analyze        # không còn warning/error
dart format lib/       # code đã format
flutter test           # test pass
```

## 5. Pull Request

- Mở PR vào `main`, mô tả ngắn gọn thay đổi + cách test.
- Đính kèm ảnh chụp màn hình nếu thay đổi UI.
- Cần ít nhất 1 review approve trước khi merge.

## 6. Quy ước code

- Tham chiếu đường dẫn qua `AppRoutes` (`lib/navigation/navigation_types.dart`),
  không hardcode string.
- Dùng màu/theme từ `AppColors` & `AppTheme`, không hardcode `Color(...)` rải rác.
- Ưu tiên tái sử dụng widget trong `lib/widgets/`.
- Logic trạng thái đặt trong `lib/providers/`, không nhét vào widget.
