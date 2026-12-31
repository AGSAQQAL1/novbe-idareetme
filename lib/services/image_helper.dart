import 'dart:convert';
import 'package:image_picker/image_picker.dart';

class ImageHelper {
  ImageHelper._();

  static final ImagePicker _picker = ImagePicker();

  /// Picks an image from the device gallery, compresses it cleanly (256x256 JPEG q70),
  /// and returns a compact Base64 string (~10-25 KB) safe for Firestore real-time sync.
  static Future<String?> pickCompressedBase64() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 70,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      return base64Encode(bytes);
    } catch (_) {
      return null;
    }
  }
}
