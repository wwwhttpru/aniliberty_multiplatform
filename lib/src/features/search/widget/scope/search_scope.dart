import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/search/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/widget_model/search_wm.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

class SearchScope extends StatelessWidget {
  final Widget child;

  const SearchScope({
    required this.child,
    super.key,
  });

  static SearchContainerOutputScope containerOf(
    BuildContext context, {
    bool listen = true,
  }) {
    final container = ScopeProvider.of<SearchContainerOutputScope>(
      context,
      listen: listen,
    );
    return ArgumentError.checkNotNull(container, 'SearchContainerOutputScope');
  }

  static AnimeSearchSM animeSearchSMOf(
    BuildContext context, {
    bool listen = true,
  }) => containerOf(context, listen: listen).animeSearchSM;

  static IAnimeSearchWM animeSearchWMOf(
    BuildContext context, {
    bool listen = true,
  }) => containerOf(context, listen: listen).animeSearchWM;

  @override
  Widget build(BuildContext context) =>
      ScopeProvider<SearchContainerOutputScope>(
        holder: AppScope.containerOf(context).searchContainerHolder,
        child: ScopeBuilder<SearchContainerOutputScope>.withPlaceholder(
          placeholder: const ProgressLayout(),
          builder: (context, scope) => CallbackShortcuts(
            bindings: {const SearchActivator(): scope.animeSearchWM.open},
            child: child,
          ),
        ),
      );
}

/// The global slash shortcut must leave text input and key repeat alone.
class SearchActivator extends SingleActivator {
  const SearchActivator()
    : super(LogicalKeyboardKey.slash, includeRepeats: false);

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) {
    if (!super.accepts(event, state)) return false;
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.widget is! EditableText &&
        context?.findAncestorWidgetOfExactType<EditableText>() == null;
  }
}
