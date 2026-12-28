import 'package:aniliberty_multiplatform/src/features/more/widget/component/about_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/account_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/profile_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/project_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/section_widget.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/settings_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/scope/more_scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/search/search.dart';
import 'package:material_ui/material_ui.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ещё')),
    body: const CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: ProfileSection()),
        SliverToBoxAdapter(child: _BrowseSection()),
        SliverToBoxAdapter(child: SettingsSection()),
        SliverToBoxAdapter(child: ProjectSection()),
        SliverToBoxAdapter(child: AboutSection()),
        SliverToBoxAdapter(child: AccountSection()),
      ],
    ),
  );
}

class _BrowseSection extends StatelessWidget {
  const _BrowseSection();

  @override
  Widget build(BuildContext context) => SectionWidget(
    title: 'Просмотр',
    children: [
      ListTile(
        leading: const Icon(Icons.search),
        title: const Text('Поиск'),
        trailing: const Icon(Icons.chevron_right),
        onTap: SearchScope.animeSearchWMOf(context).open,
      ),
      ListTile(
        leading: const Icon(Icons.groups_outlined),
        title: const Text('Смотрим вместе'),
        trailing: const Icon(Icons.chevron_right),
        onTap: MoreScope.wmOf(context).openTogether,
      ),
      ListTile(
        leading: const Icon(Icons.playlist_play),
        title: const Text('Очередь просмотра'),
        trailing: const Icon(Icons.chevron_right),
        onTap: MoreScope.wmOf(context).openQueue,
      ),
      ListTile(
        leading: const Icon(Icons.history),
        title: const Text('История просмотра'),
        trailing: const Icon(Icons.chevron_right),
        onTap: MoreScope.wmOf(context).openHistory,
      ),
      ListTile(
        leading: const Icon(Icons.download_outlined),
        title: const Text('Торренты'),
        trailing: const Icon(Icons.chevron_right),
        onTap: ReleasesScope.navigationInteractorOf(context).openTorrents,
      ),
    ],
  );
}
