import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/app_route.dart';
import 'package:aniliberty_multiplatform/src/features/app/widget/scope/app_scope.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/profile/profile.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_settings_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Displays only the account owner's profile, excluding tracker credentials.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Профиль')),
    body: ProfileScope(
      unauthenticated: (context) => Center(
        child: FilledButton(
          onPressed: AuthScope.containerOf(context)
              .navigationInteractor
              .openLogin,
          child: const Text('Войти в аккаунт'),
        ),
      ),
      authenticated: (context) => ProfileStateBuilder(
        builder: (context, state, _) => state.map(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          error: (_) =>
              ErrorLayout(onTap: ProfileScope.profileWMOf(context).read),
          success: (value) => _Details(profile: value.profile),
        ),
      ),
    ),
  );
}

class _Details extends StatelessWidget {
  final UserProfileModel profile;
  const _Details({required this.profile});

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(profile.createdAt.toLocal());
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: context.spacingAll,
            children: [
              ListTile(
                leading: SizedBox.square(
                  dimension: 48,
                  child: ClipOval(
                    child: StorageNetworkImage(src: profile.avatar?.src),
                  ),
                ),
                title: Text(
                  profile.nickname,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: Text('ID: ${profile.id}'),
              ),
              ListTile(
                title: const Text('Логин'),
                subtitle: SelectableText(profile.login),
              ),
              ListTile(
                title: const Text('Почта'),
                subtitle: SelectableText(profile.email),
              ),
              ListTile(
                title: const Text('Дата регистрации'),
                subtitle: Text(date),
              ),
              ListTile(
                leading: const Icon(Icons.devices),
                title: const Text('Привязать устройство'),
                subtitle: const Text(
                  'Ввести одноразовый код с вашего устройства',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: AuthScope.containerOf(context)
                    .navigationInteractor
                    .openLinkDevice,
              ),
              for (final section in AccountSection.values)
                ListTile(
                  title: Text(section.title),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openAccountSettings(context, section),
                ),
              if (profile.isBanned)
                const ListTile(title: Text('Аккаунт заблокирован')),
              if (profile.torrents case final torrents?) ...[
                ListTile(
                  title: const Text('Отдано'),
                  subtitle: Text(_size(torrents.uploaded)),
                ),
                ListTile(
                  title: const Text('Загружено'),
                  subtitle: Text(_size(torrents.downloaded)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _size(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} МиБ';
}

void openAccountSettings(BuildContext context, AccountSection section) {
  final navigation = AppScope.navigationScopeOf(context, listen: false);
  final route = MoreRoute(moreTab: const AppRoute().moreTab);
  navigation.moduleNavigationContainer.navigationController.push(
    route.accountSettings,
    arguments: {'section': section.name},
  );
}
