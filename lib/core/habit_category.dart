/// Keep the spelling the person chose, but treat extra spaces and differences
/// in case as the same category. The empty string means no category.
String categoryLabel(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

String categoryKey(String name) => categoryLabel(name).toLowerCase();

/// First appearance determines the display name and order.
Map<String, String> categoryNames(Iterable<String> names) {
  final result = <String, String>{};
  for (final name in names) {
    final label = categoryLabel(name);
    if (label.isNotEmpty) result.putIfAbsent(label.toLowerCase(), () => label);
  }
  return result;
}
