import 'dart:typed_data';
import 'package:get/get.dart';

class ImageController extends GetxController {
  List<ByteData> capturedImages = [];

  /// Number of shots for the session (1 or 4) and, for the single-cut mode,
  /// whether the user picked the landscape frame. Set when the capture page
  /// starts; read by the print page to choose the frame + slots.
  int cuts = 1;
  bool landscape = false;

  void reset() {
    capturedImages.clear();
  }
}
