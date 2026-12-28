import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Only accepts secure web destinations and explicitly enabled torrent links.
bool isSupportedLink(Uri uri, {bool allowMagnet = false}) {
  if (uri.isScheme('https')) {
    return uri.host.isNotEmpty && uri.userInfo.isEmpty;
  }
  return allowMagnet &&
      uri.isScheme('magnet') &&
      (uri.queryParametersAll['xt'] ?? const <String>[]).any(
        (value) => value.startsWith('urn:btih:'),
      );
}

/// Reports both platform failures and missing handlers to the initiating page.
Future<void> openExternalLink(
  BuildContext context,
  Uri uri, {
  bool allowMagnet = false,
  bool useBrowserView = false,
}) async {
  if (!isSupportedLink(uri, allowMagnet: allowMagnet)) {
    _notify(context, 'Ссылка недоступна');
    return;
  }
  try {
    final mode = useBrowserView && uri.isScheme('https')
        ? LaunchMode.inAppBrowserView
        : LaunchMode.externalApplication;
    if (await launchUrl(uri, mode: mode)) {
      return;
    }
  } on PlatformException {
    // Platform errors and a false result both mean no app opened the link.
  } on MissingPluginException {
    // The host may not have a URL handler registered.
  }
  if (context.mounted) _notify(context, 'Не удалось открыть ссылку');
}

void _notify(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
