import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_gstreamer_player/flutter_gstreamer_player.dart';
import '../controllers/image_controller.dart';
import '../widgets/booth_scaffold.dart';
import '../filters/camera_filters.dart';
import '../frames/booth_frames.dart';

class TakePicturePage extends StatefulWidget {
  const TakePicturePage({super.key});

  @override
  State<TakePicturePage> createState() => _TakePicturePageState();
}

class _TakePicturePageState extends State<TakePicturePage>
    with TickerProviderStateMixin {
  // The capture preview shows the real print frame (WYSIWYG): the live camera
  // fills the target slot with the frame art (border, header, mascots) painted
  // on top, so what the guest sees is what gets printed. The frame display width
  // is env-tunable; the height follows the frame's aspect ratio.
  static final double _kPortraitDispW =
      double.tryParse(Platform.environment['BOOTH_PREVIEW_WIDTH'] ?? '') ??
          660.0;
  static final double _kLandscapeDispW =
      double.tryParse(Platform.environment['BOOTH_PREVIEW_LS_WIDTH'] ?? '') ??
          980.0;

  BoothFrame get _frame =>
      resolveBoothFrame(cuts: _selectedType ?? 1, landscape: _landscape);
  double get _frameNativeW => _landscape ? 1800.0 : 1200.0;
  double get _frameNativeH => _landscape ? 1200.0 : 1800.0;
  double get _frameDispW => _landscape ? _kLandscapeDispW : _kPortraitDispW;
  double get _previewScale => _frameDispW / _frameNativeW;
  double get _frameDispH => _frameNativeH * _previewScale;
  double get _slotDispW => _frame.slots.first.width * _previewScale;
  double get _slotDispH => _frame.slots.first.height * _previewScale;

  Rect _slotDispRect(FrameSlot s) => Rect.fromLTWH(s.left * _previewScale,
      s.top * _previewScale, s.width * _previewScale, s.height * _previewScale);

  final ImageController imageController = Get.put(ImageController());
  final GlobalKey cameraKey = GlobalKey();
  int _countdown = 5;
  Timer? _timer;
  int _picturesTaken = 0;
  int? _selectedType;
  bool _landscape = false;
  bool _takingPicture = false;
  bool _cameraInitialized = false;
  String? _cameraError;
  late AnimationController _animationController;
  int _filterIndex = 0;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    final dynamic args = Get.arguments;
    if (args is Map) {
      _selectedType = args['cuts'] as int?;
      _landscape = args['landscape'] == true;
    } else if (args is int) {
      _selectedType = args;
    }
    imageController.cuts = _selectedType ?? 1;
    imageController.landscape = _landscape;
    imageController.reset(); // start each capture session with a clean slate
    _initializeCamera();
  }

  void _initializeCamera() async {
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;

      setState(() {
        _cameraInitialized = true;
      });

      debugPrint('Camera initialization completed');
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = 'Camera initialization failed: $e';
        });
      }
      debugPrint('Camera initialization error: $e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedType == null || _selectedType! <= 0) {
      return const BoothScaffold(
        child: Center(
          child: Text(
            'Invalid mode',
            style: TextStyle(color: Colors.white, fontSize: 24),
          ),
        ),
      );
    }

    return BoothScaffold(
      showBack: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Bias the live view toward the top: the physical camera sits at the
          // top of the kiosk, so a higher, larger preview keeps eye contact
          // natural (and the framed portrait dominates the screen).
          const SizedBox(height: 150),
          // Progress counter
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35), width: 1.5),
            ),
            child: Text(
              '$_picturesTaken / $_selectedType',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 18),
          // Countdown badge — reserves height so the layout doesn't jump
          SizedBox(
            height: 64,
            child: Center(
              child: _takingPicture && _countdown > 0
                  ? Text(
                      '$_countdown',
                      style: const TextStyle(
                        color: kBoothAccent,
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : const Text(
                      'Tap the button when ready',
                      style: TextStyle(color: Colors.white70, fontSize: 18),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          // Camera preview, framed. The RepaintBoundary still wraps exactly the
          // camera widget so the captured PNG is unaffected by the frame/clip.
          _buildFramedPreview(),
          const SizedBox(height: 28),
          if (_picturesTaken < _selectedType!) ...[
            SizedBox(
              width: 300,
              height: 84,
              child: ElevatedButton.icon(
                onPressed: _takingPicture ? null : _takePicture,
                icon: const Icon(Icons.camera_alt_rounded, size: 28),
                label: Text(
                  _takingPicture ? 'Taking…' : 'Take Photo',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _takingPicture ? Colors.grey : kBoothAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  elevation: 8,
                ),
              ),
            ),
            const SizedBox(height: 22),
            _buildFilterButton(),
          ],
          if (_picturesTaken >= _selectedType!)
            SizedBox(
              width: 320,
              height: 84,
              child: ElevatedButton.icon(
                onPressed: () {
                  Get.toNamed('/print-page',
                      arguments: imageController.capturedImages);
                },
                icon: const Icon(Icons.check_rounded, size: 30),
                label: const Text(
                  'Review & Print',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBoothAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  elevation: 8,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFramedPreview() {
    final BoothFrame frame = _frame;
    final int cuts = _selectedType ?? 1;
    // Keep the live camera at the current slot, clamped so it is NEVER unmounted
    // mid-session: tearing the GstPlayer down between shots races its streaming
    // thread and aborts the process (glibc mutex assertion). When every shot is
    // done it simply sits behind the last captured photo until the page exits.
    final int currentSlot = _picturesTaken < cuts ? _picturesTaken : (cuts - 1);
    return Container(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: SizedBox(
        width: _frameDispW,
        height: _frameDispH,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Live camera fills the current slot. It stays mounted at a stable
            // key/index for the whole session, so it never disposes mid-capture;
            // only its position moves between shots. cameraKey drives capture.
            Positioned.fromRect(
              key: const ValueKey<String>('live'),
              rect: _slotDispRect(frame.slots[currentSlot]),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    key: cameraKey,
                    child: ColorFiltered(
                      colorFilter: kCameraFilters[_filterIndex].filter,
                      child: _buildCameraWidget(),
                    ),
                  ),
                  if (_takingPicture) _buildOverlay(),
                ],
              ),
            ),
            // Captured shots are painted on top, covering their slots (and the
            // live camera once the final slot is filled).
            for (int i = 0; i < _picturesTaken && i < frame.slots.length; i++)
              Positioned.fromRect(
                key: ValueKey<String>('shot_$i'),
                rect: _slotDispRect(frame.slots[i]),
                child: Image.memory(
                  imageController.capturedImages[i].buffer.asUint8List(),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            // Frame art on top: border, header and mascots overlay the photo
            // edges through the knocked-out slot windows.
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(frame.asset, fit: BoxFit.fill),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlay() {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: _animationController.value,
      child: Container(
        width: _slotDispW,
        height: _slotDispH,
        color: Colors.white,
      ),
    );
  }

  Widget _buildFilterButton() {
    // One button instead of a chip strip: each tap advances to the next filter
    // and the live preview (ColorFiltered above) updates immediately. The strip
    // also put a horizontal-drag recognizer in the gesture arena that stole taps
    // on the jittery touchscreen; a single opaque button is far easier to hit.
    final filter = kCameraFilters[_filterIndex];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(
        () => _filterIndex = (_filterIndex + 1) % kCameraFilters.length,
      ),
      child: Container(
        height: 78,
        constraints: const BoxConstraints(minWidth: 300),
        padding: const EdgeInsets.symmetric(horizontal: 26),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.4),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome_rounded,
                color: kBoothAccent, size: 30),
            const SizedBox(width: 14),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FILTER',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  filter.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 20),
            Text(
              '${_filterIndex + 1}/${kCameraFilters.length}',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                color: Colors.white, size: 34),
          ],
        ),
      ),
    );
  }

  void _takePicture() {
    if (_takingPicture) return; // ignore double-taps while a capture runs
    setState(() {
      _countdown = 5;
      _takingPicture = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        // Decrement first, then capture the instant the count hits 0. The old
        // code captured in the *next* tick after reaching 0, so the number
        // vanished and the shutter fired a full second later — guests relaxed
        // their pose during that dead second. Now "1" → shutter is back to back.
        _countdown--;
        if (_countdown <= 0) {
          _timer?.cancel();
          _captureAndSaveImage();
          _animationController.forward();
          Future.delayed(const Duration(milliseconds: 300), () {
            _animationController.reverse();
          });
        }
      });
    });
  }

  Widget _buildCameraWidget() {
    if (_cameraError != null) {
      return Container(
        width: _slotDispW,
        height: _slotDispH,
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                'Camera Error',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _cameraError!,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_cameraInitialized) {
      return Container(
        width: _slotDispW,
        height: _slotDispH,
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text(
                'Initializing Camera...',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    try {
      // Mirror the live view horizontally so posing feels like a mirror. The
      // capture reads this same flipped render tree via the RepaintBoundary, so
      // the saved/printed photo matches what the user saw.
      return Transform.flip(
        flipX: true,
        child: GstPlayer(
          pipeline: _getCameraPipeline(),
          width: _slotDispW,
          height: _slotDispH,
        ),
      );
    } catch (e) {
      debugPrint('GStreamer initialization error: $e');
      if (mounted) {
        setState(() {
          _cameraError = 'GStreamer initialization failed: $e';
        });
      }
      return Container(
        width: _slotDispW,
        height: _slotDispH,
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 16),
              const Text(
                'GStreamer Error',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  e.toString(),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  String _getCameraPipeline() {
    // Camera source is auto-detected by run-booth via env
    // (BOOTH_CAMERA_KIND / DEFAULT_CAMERA_DEVICE).
    final String kind =
        (Platform.environment['BOOTH_CAMERA_KIND'] ?? '').toLowerCase();
    final String device =
        Platform.environment['DEFAULT_CAMERA_DEVICE'] ?? '/dev/video0';
    if (kind == 'libcamera') {
      // Raspberry Pi CSI (libcamera / PiSP). Two things matter here:
      //  * libcamerasrc defaults to the sensor's RAW Bayer stream
      //    (video/x-bayer,bggr16le) which videoconvert cannot consume, so an
      //    unconstrained `video/x-raw` fails to negotiate — request NV12.
      //  * The imx219 640x480 sensor mode is a narrow-FOV CROP (looks zoomed in);
      //    capture the full-FOV binned mode (1640x1232) and scale down instead.
      //  * Scale (in NV12) BEFORE converting to RGBA: downscaling the 2MP frame
      //    first cuts videoconvert's per-pixel work ~6x.
      //  * Request framerate=40/1: the imx219 binned mode tops out near 37fps
      //    (50/1 stalls) and without an explicit cap libcamera settles at
      //    ~28fps. Measured on-device: 28 -> 37fps, still full FOV.
      //  * ISP controls (sharpness/brightness/exposure/contrast/saturation) are
      //    OFF by default: the camera stays at libcamera's own defaults (auto
      //    exposure + its default "reasonable" sharpening) so photos aren't
      //    over-processed. The look is left to the filters. Set any BOOTH_CAM_*
      //    env to opt back into a specific override.
      final Map<String, String> env = Platform.environment;
      final List<String> controls = <String>[];
      void addControl(String prop, String key) {
        final String? v = env[key]?.trim();
        if (v != null && v.isNotEmpty) controls.add('$prop=$v');
      }

      addControl('sharpness', 'BOOTH_CAM_SHARPNESS');
      addControl('brightness', 'BOOTH_CAM_BRIGHTNESS');
      addControl('contrast', 'BOOTH_CAM_CONTRAST');
      addControl('saturation', 'BOOTH_CAM_SATURATION');
      addControl('exposure-value', 'BOOTH_CAM_EV');
      final String src = controls.isEmpty
          ? 'libcamerasrc'
          : 'libcamerasrc ${controls.join(' ')}';
      return '$src ! '
          'video/x-raw,format=NV12,width=1640,height=1232,framerate=40/1 ! '
          'videoscale ! video/x-raw,format=NV12,width=640,height=480 ! '
          'videoconvert ! video/x-raw,format=RGBA,width=640,height=480 ! '
          'appsink name=sink emit-signals=true sync=false max-buffers=1 drop=true';
    }
    // USB UVC (v4l2).
    return '''v4l2src device=$device ! video/x-raw,width=640,height=480,framerate=30/1 ! videoconvert ! video/x-raw,format=RGBA ! appsink name=sink emit-signals=true sync=false max-buffers=1 drop=true''';
  }

  void _captureAndSaveImage() async {
    if (!mounted) return;
    try {
      RenderRepaintBoundary boundary =
          cameraKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage();

      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        setState(() {
          imageController.capturedImages.add(byteData);
          _picturesTaken++;
          _takingPicture = false;
          if (_picturesTaken < _selectedType!) {
            _takePicture();
          }
        });
      }
    } catch (e) {
      debugPrint('Error capturing image: $e');
      setState(() {
        _takingPicture = false;
      });
    }
  }
}
