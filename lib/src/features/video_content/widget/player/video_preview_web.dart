import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// The browser supplies its own iframe implementation.
bool get supportsEmbed => true;

Future<bool> openDesktopVideo(String id) async => false;

/// Displays an official embed without registering global platform view types.
class VideoEmbed extends StatelessWidget {
  final Uri uri;
  const VideoEmbed({required this.uri, super.key});

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: _configure,
  );

  void _configure(Object element) {
    (element as web.HTMLIFrameElement)
      ..title = 'YouTube'
      ..allowFullscreen = true
      ..allow = 'encrypted-media; picture-in-picture; fullscreen'
      ..referrerPolicy = 'strict-origin-when-cross-origin'
      ..src = uri.toString()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.border = '0';
  }
}
