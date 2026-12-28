import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/social_sign_in.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_login_scope.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Uses an explicit user gesture to open a provider on popup-blocking browsers.
class SocialLogin extends StatefulWidget {
  const SocialLogin({super.key});
  @override
  State<SocialLogin> createState() => _SocialLoginState();
}

class _SocialLoginState extends State<SocialLogin> {
  bool _busy = false;
  String? _message;
  SocialSignIn? _pending;

  Future<void> _start(SocialProvider provider) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final pending = await AuthScope.containerOf(
        context,
        listen: false,
      ).socialSignIn.start(provider);
      if (mounted) _pending = pending;
    } on Exception {
      if (mounted) _message = 'Не удалось начать вход. Попробуйте ещё раз.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete() async {
    final pending = _pending;
    if (pending == null || _busy) return;
    setState(() => _busy = true);
    try {
      final done = await pending.complete();
      if (!mounted) return;
      if (done) {
        AuthLoginScope.loginWMOf(context, listen: false).close();
        return;
      }
      _message = 'Вход ещё не подтверждён. Завершите его в браузере или начните заново.';
    } on Exception {
      if (mounted) _message = 'Не удалось проверить вход. Повторите попытку.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancel() => setState(() {
    _pending = null;
    _message = null;
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_pending case final pending?) ...[
        const Text('Завершите вход в браузере, затем вернитесь в приложение.'),
        TextButton.icon(
          onPressed: _busy
              ? null
              : () => openExternalLink(context, pending.url),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Открыть страницу входа'),
        ),
        FilledButton(
          onPressed: _busy ? null : _complete,
          child: const Text('Проверить вход'),
        ),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text('Выбрать другой способ'),
        ),
      ] else ...[
        const Text('Другие способы входа'),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final provider in SocialProvider.values)
              OutlinedButton(
                onPressed: _busy ? null : () => _start(provider),
                child: Text(provider.label),
              ),
          ],
        ),
      ],
      if (_busy) const LinearProgressIndicator(),
      if (_message case final message?)
        Text(message, textAlign: TextAlign.center),
    ],
  );
}
