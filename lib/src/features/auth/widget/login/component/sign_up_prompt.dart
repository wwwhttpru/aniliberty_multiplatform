import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/consumer/login_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_login_scope.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Registration uses the website's reCAPTCHA. Confirmation only needs a code.
class SignUpPrompt extends StatelessWidget {
  const SignUpPrompt({super.key});

  @override
  Widget build(BuildContext context) => LoginStateBuilder(
    builder: (context, state, _) => Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          onPressed: state.isIdle ? () => _open(context) : null,
          child: const Text('Регистрация'),
        ),
        TextButton(
          onPressed: state.isIdle
              ? () => AuthScope.containerOf(
                  context,
                  listen: false,
                ).navigationInteractor.openVerifyEmail()
              : null,
          child: const Text('Подтвердить почту'),
        ),
      ],
    ),
  );

  Future<void> _open(BuildContext context) {
    final url = AuthLoginScope.loginWMOf(context, listen: false).signUp;
    return openExternalLink(context, url, useBrowserView: true);
  }
}
