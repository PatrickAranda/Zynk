import 'dart:typed_data';
import 'dart:ui' as ui;

/// Scales an encoded image (JPEG, PNG, WebP...) so its longest side is at
/// most [maxSide] pixels and re-encodes it as PNG.
///
/// Works the same on Android and Windows (image pickers on desktop ignore
/// their own resize options), keeping avatars small for upload and cache.
Future<Uint8List> resizeToPng(Uint8List bytes, {int maxSide = 384}) async {
  final descriptor = await ui.ImageDescriptor.encoded(
    await ui.ImmutableBuffer.fromUint8List(bytes),
  );
  final w = descriptor.width;
  final h = descriptor.height;
  final scale = (w > h ? w : h) > maxSide ? maxSide / (w > h ? w : h) : 1.0;
  final codec = await descriptor.instantiateCodec(
    targetWidth: (w * scale).round(),
    targetHeight: (h * scale).round(),
  );
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  frame.image.dispose();
  codec.dispose();
  descriptor.dispose();
  return data!.buffer.asUint8List();
}
