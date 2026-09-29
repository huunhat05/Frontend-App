import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

/// Nén ảnh [sourcePath] trước khi upload lên `/meals/analyze`:
/// - Giới hạn cạnh dài nhất ở 1024px.
/// - JPEG, quality ~80.
/// - keepExif: false — loại bỏ metadata (bao gồm GPS) trước khi gửi lên server.
///
/// Trả về đường dẫn file đã nén, hoặc [sourcePath] gốc nếu nén thất bại
/// (fallback an toàn — vẫn cho phép luồng phân tích tiếp tục).
///
/// Trên web bỏ qua bước nén (không có thư mục tạm / file system) và trả về
/// [sourcePath] (blob URL) nguyên vẹn.
Future<String> compressImageForUpload(String sourcePath) async {
  if (kIsWeb) return sourcePath;
  try {
    final tempDir = await getTemporaryDirectory();
    final targetPath =
        '${tempDir.path}/snaf_upload_${DateTime.now().microsecondsSinceEpoch}.jpg';

    final result = await FlutterImageCompress.compressAndGetFile(
      sourcePath,
      targetPath,
      minWidth: 1024,
      minHeight: 1024,
      quality: 80,
      keepExif: false,
      format: CompressFormat.jpeg,
    );

    if (result == null) return sourcePath;
    // length() ném lỗi nếu file không tồn tại → rơi vào fallback bên dưới.
    await result.length();
    return result.path;
  } catch (_) {
    return sourcePath;
  }
}
