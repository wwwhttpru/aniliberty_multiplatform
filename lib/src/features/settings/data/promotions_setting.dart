import 'package:aniliberty_multiplatform/src/core/database/database.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/state_manager/setting_value_sm.dart';

/// Null follows the responsive default until the viewer makes a choice.
final class PromotionsSetting implements ISettingValueUseCase<bool?> {
  final IKeyValueDB<bool> _storage;
  const PromotionsSetting(this._storage);

  @override
  bool? get defaultValue => null;

  @override
  Future<bool?> read() => _storage.read();

  @override
  Future<void> createOrUpdate(bool? value) =>
      value == null ? _storage.delete() : _storage.createOrUpdate(value);
}
