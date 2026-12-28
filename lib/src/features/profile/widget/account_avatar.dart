import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keep the original file on the device. Only the selected square is sent.
Future<Uint8List?> pickAccountAvatar(BuildContext context) async {
  const images = XTypeGroup(
    label: 'Изображения',
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
    uniformTypeIdentifiers: [
      'public.jpeg',
      'public.png',
      'org.webmproject.webp',
    ],
    mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
  );
  final file = await openFile(acceptedTypeGroups: [images]);
  if (file == null || !context.mounted) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  return showDialog<Uint8List>(
    context: context,
    builder: (_) => AccountAvatarCropper(bytes: bytes),
  );
}

class AccountAvatarCropper extends StatefulWidget {
  final Uint8List bytes;
  const AccountAvatarCropper({required this.bytes, super.key});

  @override
  State<AccountAvatarCropper> createState() => _AccountAvatarCropperState();
}

class _AccountAvatarCropperState extends State<AccountAvatarCropper> {
  ui.Image? _image;
  bool _saving = false;
  bool _failed = false;
  double _zoom = 1;
  double _initialZoom = 1;
  Rect _crop = Rect.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_decode());
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(widget.bytes),
        getTargetSize: (width, height) {
          // Decode large originals at a bounded size before cropping.
          final scale = math.min(1, 4096 / math.max(width, height));
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).round()),
            height: math.max(1, (height * scale).round()),
          );
        },
      );
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        final image = frame.image;
        setState(() {
          _image = image;
          _crop = Rect.fromCenter(
            center: Offset(image.width / 2, image.height / 2),
            width: _side(image),
            height: _side(image),
          );
        });
      } finally {
        codec.dispose();
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  double _side(ui.Image image) => math.min(image.width, image.height) / _zoom;

  void _move(Offset delta, double zoom) {
    final image = _image;
    if (image == null || _saving) return;
    setState(() {
      _zoom = zoom.clamp(1, 8).toDouble();
      final side = _side(image);
      final center = _crop.center + delta;
      _crop = Rect.fromLTWH(
        (center.dx - side / 2).clamp(0, image.width - side).toDouble(),
        (center.dy - side / 2).clamp(0, image.height - side).toDouble(),
        side,
        side,
      );
    });
  }

  void _wheel(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      _move(Offset.zero, _zoom - event.scrollDelta.dy / 200);
    }
  }

  Future<void> _save() async {
    final image = _image;
    if (_saving || image == null) return;
    setState(() => _saving = true);
    try {
      final bytes = await encodeAccountAvatar(image, _crop);
      if (mounted && (ModalRoute.isCurrentOf(context) ?? false)) {
        Navigator.pop(context, bytes);
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _preview(ui.Image image) {
    final step = _crop.width / 20;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _move(Offset(-step, 0), _zoom),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _move(Offset(step, 0), _zoom),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _move(Offset(0, -step), _zoom),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _move(Offset(0, step), _zoom),
      },
      child: Focus(
        autofocus: true,
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) => Listener(
              onPointerSignal: _wheel,
              child: GestureDetector(
                onScaleStart: (_) => _initialZoom = _zoom,
                onScaleUpdate: (event) => _move(
                  -event.focalPointDelta * (_crop.width / constraints.maxWidth),
                  _initialZoom * event.scale,
                ),
                child: CustomPaint(painter: _CropPainter(image, _crop)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Выберите область'),
    scrollable: true,
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_failed)
            const Text(
              'Не удалось открыть изображение. Выберите JPG, PNG или WebP.',
            )
          else if (_image case final image?) ...[
            _preview(image),
            Slider(
              value: _zoom,
              min: 1,
              max: 8,
              onChanged: (value) => _move(Offset.zero, value),
            ),
            const Text('Перемещайте изображение пальцем, мышью или стрелками.'),
          ] else
            const LinearProgressIndicator(),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: _image == null || _failed || _saving ? null : _save,
        child: const Text('Загрузить'),
      ),
    ],
  );
}

class _CropPainter extends CustomPainter {
  final ui.Image image;
  final Rect crop;
  const _CropPainter(this.image, this.crop);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    crop,
    Offset.zero & size,
    // Bilinear sampling avoids the cubic filter's extra border pixels.
    Paint()..filterQuality = FilterQuality.low,
  );

  @override
  bool shouldRepaint(_CropPainter oldDelegate) =>
      image != oldDelegate.image || crop != oldDelegate.crop;
}

/// Render the preview region only, capped at the site's 1024 px avatar size.
Future<Uint8List> encodeAccountAvatar(ui.Image source, Rect crop) async {
  final side = crop.width.round().clamp(1, 1024);
  final recorder = ui.PictureRecorder();
  final size = Size.square(side.toDouble());
  _CropPainter(source, crop).paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  try {
    final result = await picture.toImage(side, side);
    try {
      final data = await result.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException('Missing avatar');
      return Uint8List.sublistView(data);
    } finally {
      result.dispose();
    }
  } finally {
    picture.dispose();
  }
}
