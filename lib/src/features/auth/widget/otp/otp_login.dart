import 'dart:async';
import 'dart:math' as math;

import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/otp.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/otp/otp_message.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Opened only by the explicit device-code button on the login screen.
class OtpLogin extends StatefulWidget {
  final VoidCallback onSuccess;
  final VoidCallback onCancel;

  const OtpLogin({required this.onSuccess, required this.onCancel, super.key});

  @override
  State<OtpLogin> createState() => _OtpLoginState();
}

class _OtpLoginState extends State<OtpLogin> {
  late final IOtpRepository _repository;
  Timer? _timer;
  OtpChallenge? _challenge;
  int _remaining = 0;
  bool _busy = false;
  OtpFailure? _failure;

  @override
  void initState() {
    super.initState();
    _repository = AuthScope.containerOf(context, listen: false).createOtp();
    unawaited(_request());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _repository.cancel();
    super.dispose();
  }

  void _cancel() {
    _timer?.cancel();
    _repository.cancel();
    widget.onCancel();
  }

  Future<void> _request() async {
    if (_busy) return;
    _timer?.cancel();
    setState(() {
      _busy = true;
      _failure = null;
      _challenge = null;
    });
    try {
      final challenge = await _repository.requestCode();
      if (!mounted) return;
      final seconds = challenge.secondsLeft;
      _challenge = challenge;
      _remaining = seconds;
      // This timer only updates the countdown. Login checks are manual.
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        final left = math.min(seconds - timer.tick, challenge.secondsLeft);
        setState(() {
          _remaining = left;
          if (left <= 0) {
            _challenge = null;
            _failure = OtpFailure.expired;
            timer.cancel();
          }
        });
      });
    } on OtpFailure catch (failure) {
      if (mounted) _failure = failure;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy || _challenge == null) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await _repository.checkLogin();
      if (mounted) widget.onSuccess();
    } on OtpFailure catch (failure) {
      if (!mounted) return;
      _failure = failure;
      if (failure == OtpFailure.expired || failure == OtpFailure.invalid) {
        _timer?.cancel();
        _challenge = null;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    onPopInvokedWithResult: (popped, _) {
      if (popped) _repository.cancel();
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Text(
          'Вход по коду устройства',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const Text(
          'На устройстве, где вы уже вошли в AniLiberty, откройте «Ещё» → «Профиль» → «Привязать устройство».',
        ),
        const Text(
          'Введите код с этого экрана и подтвердите привязку. Никому не передавайте код.',
        ),
        if (_challenge case final challenge?) ...[
          Text(
            challenge.code,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall,
          ),
          Text('Код действует ещё $_remaining с', textAlign: TextAlign.center),
          FilledButton(
            onPressed: _busy ? null : _verify,
            child: const Text('Проверить вход'),
          ),
        ],
        if (_failure case final failure?) Text(failure.message),
        if (_busy) const LinearProgressIndicator(),
        OutlinedButton(
          onPressed: _busy ? null : _request,
          child: const Text('Запросить новый код'),
        ),
        TextButton(onPressed: _cancel, child: const Text('Отменить')),
      ],
    ),
  );
}
