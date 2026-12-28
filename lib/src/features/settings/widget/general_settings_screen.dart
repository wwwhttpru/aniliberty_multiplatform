import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/profile_screen.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_settings_screen.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/settings/widget/common/list_radio_setting.dart';
import 'package:aniliberty_multiplatform/src/features/settings/widget/consumer/setting_language_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/settings/widget/consumer/setting_theme_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/settings/widget/scope/settings_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class GeneralSettingsScreen extends StatefulWidget {
  const GeneralSettingsScreen({super.key});

  @override
  State<GeneralSettingsScreen> createState() => _GeneralSettingsScreenState();
}

class _GeneralSettingsScreenState extends State<GeneralSettingsScreen> {
  String _query = '';

  void _search(String text) => setState(() {
    _query = text.toLowerCase().trim().replaceAll('ё', 'е');
  });

  bool _matches(String text) =>
      text.toLowerCase().replaceAll('ё', 'е').contains(_query);
  bool get _theme => _matches('Тема светлая тёмная системная');
  bool get _language => _matches('Язык русский английский');
  bool get _promotions => _matches('Показывать промо на главной баннеры');
  bool get _ads => _matches('Настройки рекламы и объявлений');
  bool get _video => _matches(
    'Видео плеер качество скорость автопереход на следующую серию эпизод '
    'открывать на весь экран полноэкранный режим ТВ заполнять экран '
    'пропускать опенинг эндинг без отсчёта',
  );
  List<QuickAction> get _actions => _matches('Быстрые действия')
      ? QuickAction.values
      : QuickAction.values.where((item) => _matches(item.label)).toList();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Общие настройки')),
    body: CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.spacingAllOrSa.copyWith(top: 8),
          sliver: SliverToBoxAdapter(
            child: LocalSearchField(
              hint: 'Поиск по настройкам',
              onChanged: _search,
            ),
          ),
        ),
        if (!_theme &&
            !_language &&
            !_promotions &&
            !_video &&
            !_ads &&
            _actions.isEmpty)
          const SliverToBoxAdapter(
            child: Center(child: Text('Настройки не найдены')),
          ),
        if (_theme)
          SliverPadding(
            padding: context.spacingHOrSa,
            sliver: SliverToBoxAdapter(
              child: SettingThemeStateSelector(
                selector: (state) => state.value,
                builder: (context, state, child) => ListRadioSetting(
                  title: 'Тема',
                  icon: Icons.palette_outlined,
                  items: AppThemeMode.values,
                  selected: state,
                  onChanged: (value) => _onThemeChanged(context, value),
                  itemLabel: (value) => switch (value) {
                    AppThemeMode.light => 'Светлая',
                    AppThemeMode.dark => 'Тёмная',
                    AppThemeMode.system => 'Системная',
                  },
                ),
              ),
            ),
          ),
        if (_language)
          SliverPadding(
            padding: context.spacingHOrSa.copyWith(top: 16),
            sliver: SliverToBoxAdapter(
              child: SettingLanguageStateSelector(
                selector: (state) => state.value,
                builder: (context, state, child) => ListRadioSetting(
                  title: 'Язык',
                  icon: Icons.language_outlined,
                  items: AppLanguage.values,
                  selected: state,
                  onChanged: (value) => _onLanguageChanged(context, value),
                  itemLabel: (value) => switch (value) {
                    AppLanguage.ru => 'Русский',
                    AppLanguage.en => 'Английский',
                  },
                ),
              ),
            ),
          ),
        if (_promotions)
          SliverPadding(
            padding: context.spacingHOrSa,
            sliver: SliverToBoxAdapter(
              child: StateConsumer<SettingValueState<bool?>>(
                listenWhen: (_, state) => state.isError,
                listener: _saveError,
                stateReadable: SettingsScope.containerOf(context).promotionsSM,
                builder: (context, state, _) => SwitchListTile(
                  title: const Text('Показывать промо на главной'),
                  secondary: const Icon(Icons.view_carousel_outlined),
                  value: state.value ?? !context.windowSize.isCompactWidth,
                  onChanged: SettingsScope.containerOf(context)
                      .promotionsSM
                      .createOrUpdate,
                ),
              ),
            ),
          ),
        if (_video)
          SliverPadding(
            padding: context.spacingHOrSa,
            sliver: SliverToBoxAdapter(
              child: ListTile(
                title: const Text('Настройки видео'),
                subtitle: const Text(
                  'Качество, скорость, пропуск опенинга и эндинга, режим ТВ',
                ),
                leading: const Icon(Icons.video_settings),
                trailing: const Icon(Icons.chevron_right),
                onTap: SettingsScope.containerOf(context)
                    .navigationInteractor
                    .openVideoSettings,
              ),
            ),
          ),
        if (_ads)
          SliverPadding(
            padding: context.spacingHOrSa,
            sliver: SliverToBoxAdapter(
              child: ListTile(
                leading: const Icon(Icons.campaign_outlined),
                title: Text(AccountSection.ads.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openAccountSettings(context, AccountSection.ads),
              ),
            ),
          ),
        if (_actions.isNotEmpty)
          SliverPadding(
            padding: context.spacingHOrSa,
            sliver: SliverToBoxAdapter(
              child: _QuickActionsSettings(actions: _actions),
            ),
          ),
        SliverPadding(
          padding: context.spacingAllOrSa.copyWith(top: 0),
          sliver: const SliverToBoxAdapter(),
        ),
      ],
    ),
  );

  void _onThemeChanged(BuildContext context, AppThemeMode value) {
    final wm = SettingsScope.generalSettingsWMOf(
      context,
      listen: false,
    );
    return wm.setThemeMode(value);
  }

  void _onLanguageChanged(BuildContext context, AppLanguage value) {
    final wm = SettingsScope.generalSettingsWMOf(
      context,
      listen: false,
    );
    return wm.setLanguage(value);
  }
}

class _QuickActionsSettings extends StatelessWidget {
  final List<QuickAction> actions;
  const _QuickActionsSettings({required this.actions});

  @override
  Widget build(BuildContext context) =>
      StateConsumer<SettingValueState<Set<QuickAction>>>(
        listenWhen: (_, state) => state.isError,
        listener: _saveError,
        stateReadable: SettingsScope.containerOf(context).quickActionsSM,
        builder: (context, state, _) => Column(
          children: [
            ListTile(
              title: const Text('Быстрые действия'),
              trailing: TextButton(
                onPressed: () => _save(context, QuickAction.defaults),
                child: const Text('Сбросить'),
              ),
            ),
            for (final item in actions)
              SwitchListTile(
                title: Text(item.label),
                value: state.value.contains(item),
                onChanged: (enabled) =>
                    _toggle(context, state.value, item, enabled),
              ),
          ],
        ),
      );

  void _toggle(
    BuildContext context,
    Set<QuickAction> current,
    QuickAction item,
    bool enabled,
  ) {
    final next = {...current};
    if (enabled) {
      next.add(item);
    } else {
      next.remove(item);
    }
    _save(context, Set.unmodifiable(next));
  }

  void _save(BuildContext context, Set<QuickAction> value) =>
      SettingsScope.containerOf(
        context,
        listen: false,
      ).quickActionsSM.createOrUpdate(value);
}

void _saveError(BuildContext context, Object _) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Не удалось сохранить настройку')),
  );
}
