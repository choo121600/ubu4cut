import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../frames/booth_frames.dart';

/// Composites captured [photos] behind [frameImage]'s transparent windows.
///
/// Each photo is cover-cropped into its [slots] rectangle first, then the frame
/// PNG is painted on top so its opaque border, header text and mascots sit over
/// the photo edges (the knocked-out windows reveal the photos beneath). The
/// output matches the frame's own pixel size (e.g. 1200x1800 portrait,
/// 1800x1200 landscape).
Future<ByteData> createFramedImage({
  required ByteData frameImage,
  required List<ByteData> photos,
  required List<FrameSlot> slots,
}) async {
  final ui.Image frame = await _decode(frameImage.buffer.asUint8List());
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);
  final Paint paint = Paint()..filterQuality = FilterQuality.high;

  final int n = photos.length < slots.length ? photos.length : slots.length;
  for (int i = 0; i < n; i++) {
    final ui.Image photo = await _decode(photos[i].buffer.asUint8List());
    final FrameSlot slot = slots[i];
    final ui.Rect src = _coverSrc(
      photo.width.toDouble(),
      photo.height.toDouble(),
      slot.width,
      slot.height,
    );
    canvas.drawImageRect(photo, src, slot.rect, paint);
  }

  // Frame on top: opaque areas cover any photo overflow, transparent windows
  // reveal the photos, and the mascots overlap the photo corners by design.
  canvas.drawImage(frame, Offset.zero, paint);

  final ui.Image out =
      await recorder.endRecording().toImage(frame.width, frame.height);
  final ByteData? data = await out.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) {
    throw StateError('Failed to encode the framed image to PNG');
  }
  return data;
}

/// Center-crop source rect so a [srcW]x[srcH] image fills [dstW]x[dstH]
/// (equivalent to BoxFit.cover). When the photo and slot share an aspect ratio
/// this is a no-op crop.
ui.Rect _coverSrc(double srcW, double srcH, double dstW, double dstH) {
  final double scaleW = dstW / srcW;
  final double scaleH = dstH / srcH;
  final double scale = scaleW > scaleH ? scaleW : scaleH;
  final double cropW = dstW / scale;
  final double cropH = dstH / scale;
  return ui.Rect.fromLTWH((srcW - cropW) / 2, (srcH - cropH) / 2, cropW, cropH);
}

Future<ui.Image> _decode(List<int> bytes) async {
  return decodeImageFromList(Uint8List.fromList(bytes));
}
