import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

enum PhotoSource { camera, gallery }

/// Takes or chooses a shop-front photo and keeps a copy on the phone.
abstract class PhotoProvider {
  /// Returns the path of the saved copy, or null if the agent cancelled.
  /// Throws if the camera / gallery can't be used (e.g. permission denied).
  Future<String?> pick(PhotoSource source);
}

/// Real implementation: `image_picker`, then a copy into the app's documents
/// folder. The picker's own file is temporary and may be deleted by the OS,
/// so the visit must point at a copy we own.
class DevicePhotoProvider implements PhotoProvider {
  DevicePhotoProvider({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pick(PhotoSource source) async {
    final picked = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      // Small enough to store many and upload on a weak connection.
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 75,
    );
    if (picked == null) return null;

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/visit_photos');
    await dir.create(recursive: true);
    final ext = picked.path.contains('.')
        ? picked.path.substring(picked.path.lastIndexOf('.'))
        : '.jpg';
    final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(picked.path).copy(target);
    return target;
  }
}
