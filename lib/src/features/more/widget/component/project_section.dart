import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/section_widget.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/scope/more_scope.dart';
import 'package:material_ui/material_ui.dart';

class ProjectSection extends StatelessWidget {
  const ProjectSection({super.key});

  @override
  Widget build(BuildContext context) {
    final wm = MoreScope.wmOf(context);
    return SectionWidget(
      title: 'AniLiberty',
      children: [
        for (final page in ProjectPage.values)
          ListTile(
            leading: Icon(switch (page) {
              ProjectPage.support => Icons.volunteer_activism_outlined,
              ProjectPage.apps => Icons.devices,
              ProjectPage.rules => Icons.rule,
            }),
            title: Text(page.title),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => wm.openProject(page),
          ),
        const ExpansionTile(
          leading: Icon(Icons.forum_outlined),
          title: Text('Сообщества и контакты'),
          children: [
            _Link('ВКонтакте', 'https://vk.com/aniliberty'),
            _Link('Telegram', 'https://t.me/aniliberty_tv'),
            _Link('Discord', 'https://discord.gg/M6yCGeGN9B'),
            _Link('YouTube', 'https://www.youtube.com/user/anilibriatv/'),
            ListTile(
              title: Text('Авторские права'),
              subtitle: SelectableText('copyrights@anilibria.top'),
            ),
            ListTile(
              title: Text('Реклама и сотрудничество'),
              subtitle: SelectableText('contact@anilibria.top'),
            ),
          ],
        ),
        const _Link('Мониторинг сервисов', 'https://status.anilibria.top'),
        const _Link('Документация API', 'https://aniliberty.top/api/docs/v1'),
      ],
    );
  }
}

class ProjectScreen extends StatelessWidget {
  final ProjectPage page;

  const ProjectScreen({required this.page, super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(page.title)),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: switch (page) {
              ProjectPage.support => _support,
              ProjectPage.apps => _apps,
              ProjectPage.rules => _rules,
            },
          ),
        ),
      ),
    ),
  );

  static const _support = <Widget>[
    ListTile(
      title: Text(
        'Подписки помогают команде озвучивать новые серии и поддерживать сайт.',
      ),
      subtitle: Text(
        'Выбрать уровень и условия подписки можно на странице сервиса.',
      ),
    ),
    _Link(
      'Boosty · для зрителей из России',
      'https://boosty.to/aniliberty',
    ),
    _Link(
      'Patreon · из других стран',
      'https://www.patreon.com/anilibria',
    ),
  ];

  static const _apps = <Widget>[
    ListTile(
      title: Text('Установить сайт'),
      subtitle: Text(
        'Откройте страницу приложений в браузере на нужном устройстве. '
        'На компьютере выберите установку сайта, на телефоне добавьте его на главный экран. '
        'Доступность зависит от браузера.',
      ),
    ),
    _Link('Установка и все версии', 'https://www.aniliberty.top/apps'),
    _Link(
      'Android · RuStore',
      'https://www.rustore.ru/catalog/app/ru.radiationx.anilibria.app',
    ),
    _Link(
      'Android TV · RuStore',
      'https://www.rustore.ru/catalog/app/ru.radiationx.anilibria.app.tv',
    ),
    _Link(
      'Android и TV · APK',
      'https://github.com/anilibria/anilibria-app/releases',
    ),
    _Link(
      'iOS и macOS',
      'https://github.com/anilibria/anilibria-ios/releases',
    ),
    _Link(
      'Windows, macOS и Linux',
      'https://github.com/anilibria/anilibria-winmaclinux/releases',
    ),
    _Link('AniLibrix', 'https://github.com/pavloniym/anilibrix/releases'),
    _Link(
      'Установка на iOS',
      'https://github.com/anilibria/anilibria-ios#установка',
    ),
    _Link(
      'Установка и обновление на компьютере',
      'https://github.com/anilibria/anilibria-winmaclinux#как-установить-и-обновлять',
    ),
    _Link('Новости AniLibrix', 'https://t.me/anilibrix'),
  ];

  static const _rules = <Widget>[
    ListTile(
      title: Text('Пишите по теме'),
      subtitle: Text(
        'Избегайте флуда и бессодержательных сообщений. Сокращайте цитаты до десяти строк.',
      ),
    ),
    ListTile(
      title: Text('Не используйте мат'),
      subtitle: Text(
        'Правило касается и замаскированной брани. Исключения для материалов согласуйте с администрацией и предупредите читателя.',
      ),
    ),
    ListTile(
      title: Text('Используйте собственное имя'),
      subtitle: Text(
        'Не выдавайте себя за участника команды или актёра озвучки.',
      ),
    ),
    ListTile(
      title: Text('Согласуйте рекламу'),
      subtitle: Text(
        'Для коммерческих публикаций нужно разрешение администрации.',
      ),
    ),
    ListTile(
      title: Text('Не размещайте материалы для взрослых'),
      subtitle: Text(
        'Это касается в том числе изображений в комментариях и профиле.',
      ),
    ),
    ListTile(
      title: Text('Уважайте собеседников'),
      subtitle: Text('Не допускайте унижений и оскорблений других участников.'),
    ),
    _Link('Полные правила', 'https://www.aniliberty.top/rules'),
  ];
}

class _Link extends StatelessWidget {
  final String label;
  final String url;
  const _Link(this.label, this.url);

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    trailing: const Icon(Icons.open_in_new),
    onTap: () => openExternalLink(context, Uri.parse(url)),
  );
}
