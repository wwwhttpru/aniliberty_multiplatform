import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/otp.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/common/auth_scroll_layout.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/consumer/auth_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/otp/otp_message.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

class OtpLinkDeviceScreen extends StatelessWidget {
  const OtpLinkDeviceScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Привязать устройство')),
    body: AuthScrollLayout(
      child: AuthStateBuilder(
        builder: (context, state, _) {
          if (state.isUnknown) return const CircularProgressIndicator();
          if (state.isAuthenticated) return const _LinkForm();
          return Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              const Text(
                'Войдите в аккаунт, к которому хотите привязать своё устройство.',
              ),
              FilledButton(
                onPressed: AuthScope.containerOf(context)
                    .navigationInteractor
                    .openLogin,
                child: const Text('Войти в аккаунт'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _LinkForm extends StatefulWidget {
  const _LinkForm();

  @override
  State<_LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends State<_LinkForm> {
  final _code = TextEditingController();
  late final IOtpRepository _repository;
  bool _busy = false;
  bool _linked = false;
  OtpFailure? _failure;

  @override
  void initState() {
    super.initState();
    _repository = AuthScope.containerOf(context, listen: false).createOtp();
  }

  @override
  void dispose() {
    _repository.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (OtpChallenge.parseCode(code) == null) {
      setState(() => _failure = OtpFailure.invalid);
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Разрешить вход в аккаунт?'),
          content: Text(
            'Проверьте, что код $code показан на вашем устройстве. Тот, кто видит этот код на своём экране входа, получит доступ к вашему аккаунту.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Это моё устройство'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await _repository.linkDevice(code);
      if (!mounted) return;
      _code.clear();
      _linked = true;
    } on OtpFailure catch (failure) {
      if (mounted) _failure = failure;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_linked) {
      return const Text(
        'Привязка подтверждена. Вернитесь на своё устройство и нажмите «Проверить вход».',
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        const Text(
          'На втором устройстве откройте экран входа в AniLiberty и выберите «Войти по коду устройства».',
        ),
        Text(
          'Не вводите чужой код, даже если его прислал знакомый или сотрудник поддержки. Это даст владельцу устройства доступ к вашему аккаунту.',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: Theme.of(context).colorScheme.error),
        ),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          enabled: !_busy,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Код с экрана вашего устройства',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _confirm(),
        ),
        if (_failure case final failure?) Text(failure.message),
        if (_busy && (ModalRoute.isCurrentOf(context) ?? false))
          const LinearProgressIndicator(),
        FilledButton(
          onPressed: _busy ? null : _confirm,
          child: const Text('Привязать'),
        ),
      ],
    );
  }
}
