import 'package:aniliberty_multiplatform/src/features/catalog/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/consumer/catalog_filter_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/scope/catalog_scope.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/widget_model/catalog_release_wm.dart';
import 'package:material_ui/material_ui.dart';

class CatalogSearchField extends StatefulWidget {
  const CatalogSearchField({super.key});

  @override
  State<CatalogSearchField> createState() => _CatalogSearchFieldState();
}

class _CatalogSearchFieldState extends State<CatalogSearchField> {
  late final ICatalogReleaseWM _catalogReleaseWM;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _catalogReleaseWM = CatalogScope.catalogReleaseWMOf(
      context,
      listen: false,
    );

    _controller = TextEditingController(
      text: _catalogReleaseWM.search,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatalogFilterStateListener(
    listenWhen: (previous, state) =>
        previous.filter.search != state.filter.search || state.isSubmitted,
    listener: _syncSearch,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              onChanged: _catalogReleaseWM.onSearch,
              decoration: InputDecoration(
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
                hintText: 'Поиск по каталогу...',
                suffixIcon: ValueListenableBuilder(
                  valueListenable: _controller,
                  builder: (context, value, child) {
                    if (value.text.isNotEmpty) {
                      return _ClearButton(onPressed: _onClear);
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const _FilterButton(),
        ],
      ),
    ),
  );

  void _syncSearch(BuildContext context, CatalogFilterState state) {
    final query = state.filter.search ?? '';
    if (query != _catalogReleaseWM.search || _controller.text.trim() == query) {
      return;
    }
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
  }

  void _onClear() {
    _controller.clear();
    _catalogReleaseWM.onSearch('');
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton();

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    icon: const Icon(Icons.filter_alt, color: Colors.black),
    onPressed: () => CatalogScope.catalogReleaseWMOf(
      context,
      listen: false,
    ).onTapOpenFilter(),
  );
}

class _ClearButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _ClearButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    icon: const Icon(Icons.clear),
  );
}
