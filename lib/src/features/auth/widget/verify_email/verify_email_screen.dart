import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/email_verification.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/common/auth_scroll_layout.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  late final IEmailVerification _verification;
  final _code = TextEditingController();
  bool _busy = false;
  bool _verified = false;
  VerificationFailure? _failure;

  @override
  void initState() {
    super.initState();
    _verification = AuthScope.containerOf(
      context,
      listen: false,
    ).createEmailVerification();
  }

  @override
  void dispose() {
    _verification.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _verified) return;
    setState(() {
      _failure = null;
      _busy = true;
    });
    try {
      await _verification.verify(_code.text);
      if (!mounted) return;
      _code.clear();
      _verified = true;
    } on VerificationFailure catch (failure) {
      if (mounted) _failure = failure;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _login() => AuthScope.containerOf(
    context,
    listen: false,
  ).navigationInteractor.openLogin();

  Future<void> _openWebsite() => openExternalLink(
    context,
    Uri.https('www.aniliberty.top', '/auth/registration/verify'),
    useBrowserView: true,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Подтверждение почты')),
    body: AuthScrollLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (_verified) ...[
            const Text('Почта подтверждена. Теперь вы можете войти в аккаунт.'),
            FilledButton(onPressed: _login, child: const Text('Войти')),
          ] else ...[
            const Text(
              'Введите код из письма, которое вы получили при регистрации.',
            ),
            AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: TextField(
                controller: _code,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.oneTimeCode],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Код из письма',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            if (_failure case final failure?) Text(failure.message),
            if (_busy) const LinearProgressIndicator(),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: const Text('Подтвердить почту'),
            ),
            if (_failure == VerificationFailure.restricted ||
                _failure == VerificationFailure.unavailable)
              OutlinedButton(
                onPressed: _openWebsite,
                child: const Text('Подтвердить на сайте'),
              ),
            TextButton(
              onPressed: _busy ? null : _login,
              child: const Text('Войти'),
            ),
          ],
        ],
      ),
    ),
  );
}

extension on VerificationFailure {
  String get message => switch (this) {
    VerificationFailure.invalidCode =>
      'Проверьте код из письма. Он может быть недействителен или просрочен.',
    VerificationFailure.rateLimited =>
      'Слишком много попыток. Повторите позже.',
    VerificationFailure.restricted =>
      'Сервис отклонил запрос. Попробуйте подтвердить почту на сайте.',
    VerificationFailure.unavailable =>
      'Не удалось подтвердить почту. Повторите попытку.',
    VerificationFailure.sessionChanged =>
      'Сеанс изменился. Откройте экран заново.',
  };
}
