import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

export 'package:aniliberty_multiplatform/src/features/video_content/widget/player/desktop_video.dart'
    show openDesktopVideo;

/// Platforms with an installed webview_flutter implementation.
bool get supportsEmbed => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS => true,
  TargetPlatform.linux ||
  TargetPlatform.windows ||
  TargetPlatform.fuchsia => false,
};

/// Hosts the official player, preventing top-level navigation to other sites.
class VideoEmbed extends StatefulWidget {
  final Uri uri;

  const VideoEmbed({required this.uri, super.key});

  @override
  State<VideoEmbed> createState() => _VideoEmbedState();
}

class _VideoEmbedState extends State<VideoEmbed> {
  WebViewController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      if (!mounted) return;
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigation,
          onWebResourceError: _onError,
        ),
      );
      if (!mounted) return;
      // The official player requires the installed app ID as the HTTP referrer.
      await controller.loadRequest(
        widget.uri,
        headers: const {'Referer': 'https://ru.wwwhttpru.aniliberty/'},
      );
      if (mounted) setState(() => _controller = controller);
    } on PlatformException {
      _reportFailure();
    } on MissingPluginException {
      _reportFailure();
    }
  }

  NavigationDecision _onNavigation(NavigationRequest request) {
    if (!mounted) return NavigationDecision.prevent;
    if (!request.isMainFrame) return NavigationDecision.navigate;
    final destination = Uri.tryParse(request.url);
    if (destination == widget.uri) {
      return NavigationDecision.navigate;
    }
    return NavigationDecision.prevent;
  }

  void _onError(WebResourceError error) {
    if (error.isForMainFrame ?? false) _reportFailure();
  }

  void _reportFailure() {
    if (mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const Center(child: Text('Не удалось загрузить видео'));
    final controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return WebViewWidget(controller: controller);
  }
}
