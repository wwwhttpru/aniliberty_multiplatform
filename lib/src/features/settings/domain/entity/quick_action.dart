/// Stable storage identifiers for the shortcuts on the home screen.
enum QuickAction {
  random('Случайный релиз'),
  search('Поиск'),
  settings('Настройки'),
  favorites('Избранное'),
  collections('Коллекции'),
  history('История просмотра');

  final String label;
  const QuickAction(this.label);

  static const defaults = {random, search, settings};
}
