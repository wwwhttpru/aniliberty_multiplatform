import 'package:aniliberty_multiplatform/src/core/database/database.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/entity/quick_action.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/state_manager/setting_value_sm.dart';

final class QuickActionsSetting
    implements ISettingValueUseCase<Set<QuickAction>> {
  final IKeyValueDB<String> _storage;
  const QuickActionsSetting(this._storage);

  @override
  Set<QuickAction> get defaultValue => QuickAction.defaults;

  @override
  Future<Set<QuickAction>> read() async {
    final stored = await _storage.read();
    if (stored == null) {
      return defaultValue;
    }
    final names = stored.split(',').toSet();
    return Set.unmodifiable(
      QuickAction.values.where((action) => names.contains(action.name)),
    );
  }

  @override
  Future<void> createOrUpdate(Set<QuickAction> value) =>
      _storage.createOrUpdate(value.map((item) => item.name).join(','));
}
