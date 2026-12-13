import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/chroma_key.dart';
import '../../domain/project.dart';
import 'editor_controller.dart';

/// The preview's chroma key: a GPU shader run over each keyed clip.
///
/// Needs Impeller. Without it the preview shows clips unkeyed, while the
/// export still keys them.
abstract final class ChromaKeyShader {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static bool get supported => ui.ImageFilter.isShaderFilterSupported;

  static Future<void> load() => _loading ??= () async {
    if (!supported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/chroma_key.frag');
    } on Object {
      _program = null;
    }
  }();

  static final _cache = <(ChromaKey, bool), ui.ImageFilter>{};

  /// The filter for [key], or null until the shader is loaded. With [mask]
  /// it draws the matte: white kept, black cleared.
  static ui.ImageFilter? filterFor(ChromaKey key, {bool mask = false}) {
    final program = _program;
    if (program == null) return null;
    final cached = _cache[(key, mask)];
    if (cached != null) return cached;
    if (_cache.length > 24) _cache.clear();
    final shader = program.fragmentShader()
      // 0 and 1 are the size, which the engine sets.
      ..setFloat(2, key.red / 255)
      ..setFloat(3, key.green / 255)
      ..setFloat(4, key.blue / 255)
      ..setFloat(5, key.similarity)
      ..setFloat(6, key.blend)
      ..setFloat(7, key.despill)
      ..setFloat(8, key.spill.index.toDouble())
      ..setFloat(9, mask ? 1 : 0);
    return _cache[(key, mask)] = ui.ImageFilter.shader(shader);
  }
}

/// A clip's own picture at timeline time [atUs], at most 720 pixels on its
/// long side, for picking and detecting the key color. Null on failure.
Future<ui.Image?> sourceFrame(EditorController editor, Clip c, int atUs) async {
  try {
    final String path;
    if (c.kind == ClipKind.video) {
      final dir = editor.services.store.cacheDir(editor.project.id);
      await dir.create(recursive: true);
      final source = c.sourceAt(atUs);
      path = '${dir.path}/key_${c.media}_${source ~/ 40000}.png';
      if (!await File(path).exists()) {
        await editor.services.media.grabFrame(
          editor.mediaPath(c.media!),
          source,
          path,
          width: 720,
        );
      }
    } else {
      path = editor.mediaPath(c.media!);
    }
    final bytes = await File(path).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final long = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    final codec = await descriptor.instantiateCodec(
      targetWidth: long > 720
          ? (descriptor.width * 720 / long).round()
          : descriptor.width,
      targetHeight: long > 720
          ? (descriptor.height * 720 / long).round()
          : descriptor.height,
    );
    final frame = await codec.getNextFrame();
    return frame.image;
  } on Object {
    return null;
  }
}

/// Straight RGBA bytes of [image].
Future<Uint8List?> rgbaOf(ui.Image image) async {
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  return data?.buffer.asUint8List();
}

/// The backdrop color guessed from the clip at [atUs], or null.
Future<int?> detectClipKeyColor(
  EditorController editor,
  Clip c,
  int atUs,
) async {
  final image = await sourceFrame(editor, c, atUs);
  if (image == null) return null;
  final px = await rgbaOf(image);
  final found = px == null
      ? null
      : detectKeyColor(px, image.width, image.height);
  image.dispose();
  return found;
}
