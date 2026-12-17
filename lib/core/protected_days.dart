/// Local, inclusive date keys. A vacation is shared by all habits. A freeze
/// covers one date for the particular habit being evaluated.
class ProtectedDays {
  const ProtectedDays({this.freezes = const {}, this.vacations = const []});

  final Set<String> freezes;
  final List<({String first, String last})> vacations;

  bool get isEmpty => freezes.isEmpty && vacations.isEmpty;
  bool onVacation(String key) =>
      vacations.any((v) => v.first.compareTo(key) <= 0 && v.last.compareTo(key) >= 0);
  bool contains(String key) => freezes.contains(key) || onVacation(key);
}
