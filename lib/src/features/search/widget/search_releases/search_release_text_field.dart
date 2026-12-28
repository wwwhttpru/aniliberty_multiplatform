import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/scope/search_scope.dart';
import 'package:material_ui/material_ui.dart';

class SearchReleaseTextField extends StatefulWidget {
  const SearchReleaseTextField({super.key});

  @override
  State<SearchReleaseTextField> createState() => _SearchReleaseTextFieldState();
}

class _SearchReleaseTextFieldState extends State<SearchReleaseTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final wm = SearchScope.animeSearchWMOf(context, listen: false);
    _controller = TextEditingController(text: wm.query);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _controller,
    builder: (context, value, _) {
      final link = SiteLink.tryParse(value.text);
      return TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: _onChanged,
        onSubmitted: (text) => SiteLink.tryParse(text)?.open(context),
        decoration: InputDecoration(
          hint: const Text('Название или ссылка AniLiberty'),
          prefixIcon: const Icon(Icons.search_outlined),
          border: context.resolver.inputBorder,
          errorText: SiteLink.looksLikeLink(value.text) && link == null
              ? 'Ссылка не поддерживается'
              : null,
          suffixIcon: value.text.isEmpty
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (link != null)
                      IconButton(
                        tooltip: link.isExternal
                            ? 'Открыть на сайте'
                            : 'Открыть ссылку',
                        onPressed: () => link.open(context),
                        icon: Icon(
                          link.isExternal
                              ? Icons.open_in_new
                              : Icons.arrow_forward,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Очистить',
                      onPressed: _onClear,
                      icon: const Icon(Icons.clear),
                    ),
                  ],
                ),
        ),
      );
    },
  );

  void _onClear() {
    _controller.clear();
    _onChanged('');
  }

  // Never send pasted URL query parameters to the title search endpoint.
  void _onChanged(String value) {
    SearchScope.animeSearchWMOf(context, listen: false).search(
      SiteLink.looksLikeLink(value) ? '' : value,
    );
  }
}
