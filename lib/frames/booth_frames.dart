import 'dart:ui' show Rect;

/// A single photo window within a frame, in the frame PNG's own pixel space.
class FrameSlot {
  final double left;
  final double top;
  final double width;
  final double height;
  const FrameSlot(this.left, this.top, this.width, this.height);

  Rect get rect => Rect.fromLTWH(left, top, width, height);
}

/// A print frame: the overlay PNG (whose photo windows were knocked out to
/// transparent) plus the slot rectangles the captured photos are drawn into,
/// behind the frame. The frame's opaque border, header text and mascots then
/// sit on top of the photo edges.
class BoothFrame {
  final String asset;
  final List<FrameSlot> slots;
  final bool landscape;
  const BoothFrame({
    required this.asset,
    required this.slots,
    required this.landscape,
  });

  int get cuts => slots.length;
}

// Slot rectangles were measured directly from the delivered COSCUP x UbuCon
// Asia 2026 frame PNGs (the gray placeholder windows), so photos land exactly
// where the design expects.

/// Portrait, single photo (1200x1800).
const BoothFrame kFrameVertical1 = BoothFrame(
  asset: 'assets/images/frame_vertical_1.png',
  landscape: false,
  slots: <FrameSlot>[
    FrameSlot(60, 226, 1079, 1439),
  ],
);

/// Portrait, 2x2 grid (1200x1800).
const BoothFrame kFrameVertical4 = BoothFrame(
  asset: 'assets/images/frame_vertical_4.png',
  landscape: false,
  slots: <FrameSlot>[
    FrameSlot(60, 226, 524, 699),
    FrameSlot(615, 226, 524, 699),
    FrameSlot(60, 966, 524, 699),
    FrameSlot(615, 966, 524, 699),
  ],
);

/// Landscape, single photo (1800x1200).
const BoothFrame kFrameHorizontal1 = BoothFrame(
  asset: 'assets/images/frame_horizontal_1.png',
  landscape: true,
  slots: <FrameSlot>[
    FrameSlot(226, 60, 1439, 1079),
  ],
);

/// Resolve the frame for a cut count and orientation. Landscape only applies to
/// the single-cut mode; the 4-cut grid is portrait only.
BoothFrame resolveBoothFrame({required int cuts, required bool landscape}) {
  if (cuts == 1) {
    return landscape ? kFrameHorizontal1 : kFrameVertical1;
  }
  return kFrameVertical4;
}
