import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

enum CameraAccess { granted, denied, permanentlyDenied }

class MediaService {
  final ImagePicker _picker = ImagePicker();

  Future<CameraAccess> ensureCameraAccess() async {
    if (kIsWeb) return CameraAccess.granted;

    var status = await ph.Permission.camera.status;
    if (!status.isGranted) {
      status = await ph.Permission.camera.request();
    }
    if (status.isGranted || status.isLimited) return CameraAccess.granted;
    if (status.isPermanentlyDenied) return CameraAccess.permanentlyDenied;
    return CameraAccess.denied;
  }

  Future<XFile?> pickImage(ImageSource source) {
    return _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1080,
    );
  }

  Future<bool> openAppSettings() => ph.openAppSettings();
}
