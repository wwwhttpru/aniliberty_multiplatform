import 'package:aniliberty_multiplatform/src/datasource_v2/user/user.dart';
import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_feedback.dart';
import 'package:material_ui/material_ui.dart';

enum AccountField {
  nickname('Никнейм'),
  login('Логин'),
  email('Электронная почта'),
  password('Изменить пароль'),
  deletion('Удалить аккаунт');

  final String title;
  const AccountField(this.title);
}

/// One submitted change per dialog. Validation failures retain the draft.
class AccountEditor extends StatefulWidget {
  final AccountField field;
  final UserProfileModel profile;
  final IAccountRepository repository;

  const AccountEditor({
    required this.field,
    required this.profile,
    required this.repository,
    super.key,
  });

  @override
  State<AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<AccountEditor> {
  final _form = GlobalKey<FormState>();
  final _input = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _code = TextEditingController();
  bool _confirmEmail = false;
  bool _sentCode = false;
  bool _saving = false;
  AccountException? _failure;
  AccountDeletion? _deletion;

  String get _original => switch (widget.field) {
    AccountField.login => widget.profile.login,
    AccountField.nickname => widget.profile.nickname,
    AccountField.email => widget.profile.email,
    AccountField.deletion || AccountField.password => '',
  };

  String get _confirmation {
    final user = widget.profile;
    if (user.login.isNotEmpty) return user.login;
    if (user.email.isNotEmpty) return user.email;
    return 'Удалить аккаунт';
  }

  @override
  void initState() {
    super.initState();
    _input.text = _original;
  }

  @override
  void dispose() {
    _input.dispose();
    _password.dispose();
    _repeat.dispose();
    _code.dispose();
    super.dispose();
  }

  void _switchEmailStep() {
    setState(() {
      _confirmEmail = !_confirmEmail;
      _failure = null;
    });
  }

  Future<void> _submit() async {
    if (_saving || _form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    final repository = widget.repository;
    try {
      switch (widget.field) {
        case AccountField.nickname:
          await repository.changeNickname(_input.text);
        case AccountField.login:
          await repository.changeLogin(_input.text);
        case AccountField.password:
          await repository.changePassword(
            current: _input.text,
            password: _password.text,
            confirmation: _repeat.text,
          );
        case AccountField.email:
          if (!_confirmEmail) {
            await repository.requestEmailCode(_input.text);
            if (!mounted) return;
            _sentCode = true;
            _code.clear();
            _switchEmailStep();
            return;
          }
          await repository.confirmEmail(_code.text);
        case AccountField.deletion:
          final result = await repository.deleteAccount();
          if (mounted) setState(() => _deletion = result);
          return;
      }
      if (mounted) Navigator.pop(context, true);
    } on AccountException catch (error) {
      if (mounted) setState(() => _failure = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Заполните поле';
    if (widget.field == AccountField.deletion) {
      return text == _confirmation ? null : 'Подтверждение не совпадает';
    }
    if (_confirmEmail) return null;
    if (text == _original) return 'Введите новое значение';
    return null;
  }

  Widget _secret(
    String label,
    TextEditingController controller, {
    bool confirmation = false,
  }) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    readOnly: _saving,
    enableSuggestions: false,
    autocorrect: false,
    obscureText: true,
    validator: (value) {
      if (value == null || value.isEmpty) return 'Введите пароль';
      if (confirmation && value != _password.text) return 'Пароли не совпадают';
      return null;
    },
  );

  List<Widget> _fields() {
    final field = widget.field;
    final email = field == AccountField.email;
    final deleting = field == AccountField.deletion;
    if (field == AccountField.password) {
      return [
        _secret('Текущий пароль', _input),
        _secret('Новый пароль', _password),
        _secret('Повторите пароль', _repeat, confirmation: true),
      ];
    }
    return [
      if (deleting) ...[
        const Text(
          'Аккаунт будет удалён через 14 дней. До этого срока отменить удаление можно только через поддержку AniLiberty.',
        ),
        Text('Для подтверждения введите «$_confirmation».'),
      ],
      if (_confirmEmail && _sentCode)
        const Text('Код отправлен на новую почту.'),
      if (field == AccountField.login)
        const Text('При следующем входе используйте новый логин.'),
      TextFormField(
        key: ValueKey(_confirmEmail),
        controller: _confirmEmail ? _code : _input,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        readOnly: _saving,
        obscureText: _confirmEmail,
        keyboardType: email && !_confirmEmail
            ? TextInputType.emailAddress
            : null,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: switch (field) {
            AccountField.email when _confirmEmail => 'Код из письма',
            AccountField.email => 'Новая почта',
            AccountField.deletion => 'Подтверждение',
            _ => field.title,
          },
        ),
        validator: _validate,
      ),
      if (email)
        TextButton(
          onPressed: _saving ? null : _switchEmailStep,
          child: Text(_confirmEmail ? 'Изменить почту' : 'У меня уже есть код'),
        ),
    ];
  }

  String get _action => switch (widget.field) {
    AccountField.email => _confirmEmail ? 'Подтвердить' : 'Получить код',
    AccountField.deletion => 'Да, удалить',
    AccountField.password => 'Изменить пароль',
    AccountField.login || AccountField.nickname => 'Сохранить',
  };

  @override
  Widget build(BuildContext context) {
    if (_deletion case final result?) {
      return AlertDialog(
        title: const Text('Заявка на удаление принята'),
        content: Text(switch (result) {
          AccountDeletion.signedOut => 'Вы вышли из аккаунта.',
          AccountDeletion.signedOutLocally => 'Вы вышли на этом устройстве. Сервер не подтвердил завершение сеанса.',
          AccountDeletion.signOutFailed =>
            'Не удалось выйти из аккаунта. Выйдите вручную.',
        }),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      );
    }
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(widget.field.title),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                ..._fields(),
                if (_failure case final failure?)
                  AccountFeedback(failure: failure, section: 'account'),
                if (_saving) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            style: widget.field == AccountField.deletion
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            child: Text(_action),
          ),
        ],
      ),
    );
  }
}
