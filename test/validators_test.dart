import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/utils/validators.dart';

void main() {
  group('isValidEmail', () {
    test('chấp nhận email thông dụng', () {
      for (final e in ['a@b.co', 'user.name+tag@mail-x.example.vn', 'A_1%@x.io']) {
        expect(isValidEmail(e), isTrue, reason: e);
      }
    });

    test('từ chối email sai định dạng', () {
      for (final e in ['', 'abc', 'a@b', 'a@b.c', '@b.com', 'a b@c.com', 'a@b..', ' a@b.com']) {
        expect(isValidEmail(e), isFalse, reason: e);
      }
    });
  });

  group('mật khẩu', () {
    test('hasPasswordMix cần chữ thường, hoa và số', () {
      expect(hasPasswordMix('Abcdef12'), isTrue);
      expect(hasPasswordMix('abcdef12'), isFalse);
      expect(hasPasswordMix('ABCDEF12'), isFalse);
      expect(hasPasswordMix('Abcdefgh'), isFalse);
      expect(hasPasswordMix(''), isFalse);
    });

    test('isPasswordLengthValid trong khoảng 8-64', () {
      expect(isPasswordLengthValid('a' * 7), isFalse);
      expect(isPasswordLengthValid('a' * 8), isTrue);
      expect(isPasswordLengthValid('a' * 64), isTrue);
      expect(isPasswordLengthValid('a' * 65), isFalse);
    });
  });

  test('MealType.label giữ nguyên tên hiển thị', () {
    expect([for (final t in MealType.values) t.label],
        ['Bữa sáng', 'Bữa trưa', 'Bữa tối', 'Bữa phụ']);
  });
}
