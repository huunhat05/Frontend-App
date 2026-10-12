# Đóng góp vào Snaf Frontend

Cảm ơn bạn đã tham gia phát triển Snaf! Tài liệu này mô tả quy trình làm việc chung.

## 1. Chuẩn bị môi trường

```bash
flutter --version    # cần Flutter 3.44.x (stable)
flutter pub get      # cài dependencies
flutter run -d chrome   # web; bỏ "-d chrome" để chạy trên thiết bị Android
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
flutter analyze        # không thêm warning/error mới
flutter test           # test pass
```

- Format bằng `dart format` **chỉ trên các file bạn sửa**. Nhiều file cũ chưa theo chuẩn
  format, chạy `dart format lib/` sẽ làm diff phình to bằng thay đổi không liên quan.
- Sửa provider có `@riverpod` thì chạy
  `dart run build_runner build --delete-conflicting-outputs` và commit cả file `*.g.dart`.
- Thay đổi giao diện nên kiểm tra ở cả màn hẹp (điện thoại) và màn rộng (PC).

## 5. Pull Request

- Mở PR vào `main`, mô tả ngắn gọn thay đổi + cách test.
- Đính kèm ảnh chụp màn hình nếu thay đổi UI.
- Cần ít nhất 1 review approve trước khi merge.

## 6. Quy ước code

- Tham chiếu đường dẫn qua `AppRoutes` (`lib/navigation/navigation_types.dart`),
  không hardcode string.
- Dùng màu từ `NeuTones` (`lib/theme/neu_tokens.dart`) và `AppColors`, hạn chế hardcode
  `Color(...)` trong màn hình.
- Dùng bộ widget trong `lib/widgets/neu/` (`NeuButton`, `NeuCard`, `NeuTextField`...).
  Thẻ mặc định phẳng; chỉ đặt `raised: true` cho thẻ quan trọng nhất của trang.
- Logic trạng thái đặt trong `lib/providers/`, không nhét vào widget.
- Gọi API qua repository trong `lib/data/repositories/`; thêm API mới thì thêm cả bản
  `Demo*` trong `lib/data/demo/` để chế độ demo không vỡ.
