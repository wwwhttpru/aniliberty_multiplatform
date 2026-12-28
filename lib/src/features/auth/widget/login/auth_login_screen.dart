import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/common/auth_scroll_layout.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/consumer/login_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/login/component/component.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/login/component/social_login.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/otp/otp_login.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_login_scope.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Login screen for authentication
class AuthLoginScreen extends StatelessWidget {
  const AuthLoginScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      forceMaterialTransparency: true,
      leading: CloseButton(onPressed: () => _onClose(context)),
    ),
    body: const AuthScrollLayout(child: _LoginForm()),
  );

  void _onClose(BuildContext context) {
    final wm = AuthLoginScope.loginWMOf(
      context,
      listen: false,
    );
    return wm.close();
  }
}

/// Login form widget
class _LoginForm extends StatefulWidget {
  const _LoginForm();

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  bool _usingCode = false;

  @override
  Widget build(BuildContext context) {
    if (_usingCode) {
      return OtpLogin(
        onCancel: () => setState(() => _usingCode = false),
        onSuccess: AuthLoginScope.loginWMOf(context, listen: false).close,
      );
    }
    return LoginStateConsumer(
      listener: (context, state) => state.mapOrNull(
        success: (_) => TextInput.finishAutofillContext(),
        error: (_) => _onError(context),
      ),
      builder: (context, state, _) => Column(
        mainAxisAlignment: .center,
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          const LoginHeader(),
          const SizedBox(height: 32),
          const LoginTextFields(),
          const SizedBox(height: 8),
          const ForgotPasswordButton(),
          const SizedBox(height: 24),
          const SignInButton(),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: state.isProgress
                ? null
                : () => setState(() => _usingCode = true),
            icon: const Icon(Icons.devices),
            label: const Text('Войти по коду устройства'),
          ),
          const SignUpPrompt(),
          const SizedBox(height: 16),
          const SocialLogin(),
        ],
      ),
    );
  }

  void _onError(BuildContext context) {
    final theme = Theme.of(context);
    final snackBar = SnackBar(
      content: Text(
        'Не удается авторизоваться. '
        'Пожалуйста, проверьте правильность логина и пароля',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      backgroundColor: theme.colorScheme.errorContainer,
      behavior: SnackBarBehavior.floating,
      shape: context.resolver.snackBarShape,
      margin: const EdgeInsets.all(16),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }
}
