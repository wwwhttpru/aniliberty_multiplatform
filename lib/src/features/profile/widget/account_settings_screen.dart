import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/user/user.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:aniliberty_multiplatform/src/features/profile/profile.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_avatar.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_editor.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_feedback.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_sessions.dart';
import 'package:material_ui/material_ui.dart';

enum AccountSection {
  account('Настройки аккаунта'),
  sessions('Активные сеансы'),
  ads('Настройки рекламы');

  final String title;
  const AccountSection(this.title);
}

class AccountSettingsScreen extends StatelessWidget {
  final AccountSection section;
  const AccountSettingsScreen({required this.section, super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(section.title)),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ProfileScope(
            unauthenticated: (context) => Center(
              child: FilledButton(
                onPressed: AuthScope.containerOf(context)
                    .navigationInteractor
                    .openLogin,
                child: const Text('Войти в аккаунт'),
              ),
            ),
            authenticated: _content,
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final repository = AuthScope.containerOf(context).createAccount();
    final key = ValueKey((section, ProfileScope.profileSMOf(context)));
    if (section == AccountSection.sessions) {
      return AccountSessions(key: key, repository: repository);
    }
    return ProfileStateBuilder(
      builder: (context, state, _) {
        final refresh = ProfileScope.profileWMOf(context).read;
        if (state.isError) return ErrorLayout(onTap: refresh);
        final profile = state.profileOrNull;
        if (profile == null) return const ProgressLayout();
        return AccountPreferences(
          key: key,
          section: section,
          profile: profile,
          repository: repository,
          refresh: refresh,
          recoverPassword: AuthScope.containerOf(context)
              .navigationInteractor
              .openForgetPassword,
        );
      },
    );
  }
}

/// Refresh the shared profile after a confirmed change so the profile page
/// and all other consumers display the same account data.
class AccountPreferences extends StatefulWidget {
  final AccountSection section;
  final UserProfileModel profile;
  final IAccountRepository repository;
  final VoidCallback refresh;
  final VoidCallback recoverPassword;

  const AccountPreferences({
    required this.section,
    required this.profile,
    required this.repository,
    required this.refresh,
    required this.recoverPassword,
    super.key,
  });

  @override
  State<AccountPreferences> createState() => _AccountPreferencesState();
}

class _AccountPreferencesState extends State<AccountPreferences> {
  bool _busy = false;
  AccountException? _failure;

  Future<void> _edit(AccountField field) async {
    if (_busy) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountEditor(
        field: field,
        repository: widget.repository,
        profile: widget.profile,
      ),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Настройки сохранены')),
    );
    widget.refresh();
  }

  Future<bool> _confirmRemoval() async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить аватар?'),
        content: const Text(
          'Чтобы вернуть изображение, понадобится загрузить его заново.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    return remove ?? false;
  }

  Future<void> _avatar({required bool remove}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      if (remove) {
        if (!await _confirmRemoval() || !mounted) return;
        await widget.repository.changeAvatar(null);
      } else {
        final png = await pickAccountAvatar(context);
        if (png == null || !mounted) return;
        await widget.repository.changeAvatar(png);
      }
      if (mounted) widget.refresh();
    } on AccountException catch (error) {
      if (mounted) _failure = error;
    } on Exception catch (error) {
      if (mounted) {
        _failure = AccountException(
          'Не удалось прочитать изображение',
          cause: error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(AccountAd ad) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await widget.repository.toggleAd(ad);
      if (mounted) widget.refresh();
    } on AccountException catch (error) {
      if (mounted) _failure = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _ads() {
    final profile = widget.profile;
    final rows = [
      (
        AccountAd.video,
        profile.isWithVideoAds,
        'Видеореклама перед просмотром',
      ),
      (
        AccountAd.everyEpisode,
        profile.isWithVideoAdsAlways,
        'Реклама перед каждой серией',
      ),
      (
        AccountAd.content,
        profile.isWithContentAds,
        'Баннеры и промоматериалы на сайте',
      ),
    ];
    // A timeout may happen after a toggle is applied. Require a fresh read
    // before allowing another toggle that could undo the intended change.
    final locked = _busy || _failure != null;
    return [
      const Text(
        'Настройки аккаунта действуют на сайте и в приложениях AniLiberty.',
      ),
      for (final (ad, enabled, title) in rows)
        if (enabled == null)
          ListTile(
            title: Text(title),
            subtitle: const Text('Настройка недоступна на сервере'),
            enabled: false,
          )
        else
          SwitchListTile(
            title: Text(title),
            value: enabled,
            onChanged: locked ? null : (_) => _toggle(ad),
          ),
      TextButton.icon(
        onPressed: _busy ? null : widget.refresh,
        icon: const Icon(Icons.refresh),
        label: const Text('Обновить настройки'),
      ),
    ];
  }

  List<Widget> _account() {
    final profile = widget.profile;
    final avatar = profile.avatar?.src;
    return [
      Align(
        child: ClipOval(
          child: SizedBox.square(
            dimension: 96,
            child: avatar == null
                ? const Icon(Icons.person, size: 64)
                : StorageNetworkImage(src: avatar),
          ),
        ),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _busy ? null : () => _avatar(remove: false),
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Загрузить аватар'),
          ),
          if (avatar != null)
            TextButton(
              onPressed: _busy ? null : () => _avatar(remove: true),
              child: const Text('Удалить аватар'),
            ),
        ],
      ),
      const Divider(),
      for (final (field, value) in [
        (AccountField.nickname, profile.nickname),
        (AccountField.login, profile.login),
        (AccountField.email, profile.email),
        (AccountField.password, null),
      ])
        ListTile(
          title: Text(field.title),
          subtitle: value == null ? null : Text(value),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _busy ? null : () => _edit(field),
        ),
      TextButton(
        onPressed: _busy ? null : widget.recoverPassword,
        child: const Text('Забыли пароль?'),
      ),
      const Divider(),
      TextButton.icon(
        icon: const Icon(Icons.delete_outline),
        label: Text(AccountField.deletion.title),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        onPressed: _busy ? null : () => _edit(AccountField.deletion),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ads = widget.section == AccountSection.ads;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_failure case final failure?)
          AccountFeedback(failure: failure, section: ads ? 'site' : 'account'),
        ...ads ? _ads() : _account(),
      ],
    );
  }
}
