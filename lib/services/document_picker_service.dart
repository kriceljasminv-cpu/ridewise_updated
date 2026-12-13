import 'package:image_picker/image_picker.dart';

class DocumentPickerService {
  DocumentPickerService._();
  static final DocumentPickerService instance = DocumentPickerService._();

  final ImagePicker _picker = ImagePicker();

  /// Opens the device gallery and returns the selected file.
  /// Returns null if the user cancelled or permission was denied.
  Future<XFile?> pickFromGallery() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2048,
        maxHeight: 2048,
      );
    } catch (_) {
      return null;
    }
  }
}
