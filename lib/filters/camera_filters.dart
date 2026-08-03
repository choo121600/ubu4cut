import 'package:flutter/widgets.dart';

/// A named colour filter for the live camera preview and the captured photo.
class CameraFilter {
  final String name;
  final ColorFilter filter;
  const CameraFilter(this.name, this.filter);
}

/// Colour-matrix filters offered on the capture screen. They are applied inside
/// the preview's RepaintBoundary, so the saved photo matches what the user saw.
/// (Trailing `//` keeps `dart format` from collapsing each 5-value row.)
const List<CameraFilter> kCameraFilters = <CameraFilter>[
  // Original — no colour change (identity matrix).
  CameraFilter(
    'Original',
    ColorFilter.matrix(<double>[
      1, 0, 0, 0, 0, //
      0, 1, 0, 0, 0, //
      0, 0, 1, 0, 0, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Portrait — iPhone-style grade: vibrant, warm skin with a soft glow. Pairs
  // with the ISP sharpening for that crisp, bright portrait feel.
  CameraFilter(
    'Portrait',
    ColorFilter.matrix(<double>[
      1.127, -0.088, -0.009, 0, 6, //
      -0.026, 1.034, -0.009, 0, 5, //
      -0.025, -0.083, 1.078, 0, 3, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Radiant — the bright, airy booth look: lifts shadows, warms skin a touch,
  // and mixes a little cross-channel in to smooth out blotchy skin tones.
  CameraFilter(
    'Radiant',
    ColorFilter.matrix(<double>[
      0.94, 0.06, 0.02, 0, 18, //
      0.03, 0.93, 0.04, 0, 15, //
      0.03, 0.06, 0.89, 0, 12, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Warm — golden skin: boosts red and eases blue back.
  CameraFilter(
    'Warm',
    ColorFilter.matrix(<double>[
      1.10, 0, 0, 0, 8, //
      0, 1.02, 0, 0, 4, //
      0, 0, 0.88, 0, 0, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Soft — low-contrast pastel: fades the frame toward a dreamy, flattering
  // wash while lifting shadows so skin looks smooth.
  CameraFilter(
    'Soft',
    ColorFilter.matrix(<double>[
      0.82, 0.05, 0.03, 0, 30, //
      0.03, 0.83, 0.04, 0, 28, //
      0.03, 0.05, 0.84, 0, 28, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Film — muted, cinematic fade: desaturates gently and lifts the blacks with
  // a cool cast against warm mids.
  CameraFilter(
    'Film',
    ColorFilter.matrix(<double>[
      0.88, 0.07, 0.03, 0, 12, //
      0.04, 0.90, 0.04, 0, 12, //
      0.04, 0.08, 0.86, 0, 18, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Peach — warm pink glow: lifts red with a hint of blue so skin reads peachy
  // rather than orange.
  CameraFilter(
    'Peach',
    ColorFilter.matrix(<double>[
      1.09, 0, 0.02, 0, 10, //
      0, 0.99, 0.01, 0, 5, //
      0.02, 0, 1.02, 0, 6, //
      0, 0, 0, 1, 0,
    ]),
  ),
  // Mono — clean black & white with a touch of extra brightness so faces stay
  // bright instead of muddy.
  CameraFilter(
    'Mono',
    ColorFilter.matrix(<double>[
      0.24, 0.70, 0.08, 0, 6, //
      0.24, 0.70, 0.08, 0, 6, //
      0.24, 0.70, 0.08, 0, 6, //
      0, 0, 0, 1, 0,
    ]),
  ),
];
