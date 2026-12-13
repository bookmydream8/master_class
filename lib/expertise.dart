/// Category and subcategory labels a master can search, plus custom values.
List<String> expertiseChoices(Map<String, List<String>> categories) {
  final values = <String>[];
  for (final entry in categories.entries) {
    values.add(entry.key);
    for (final sub in entry.value) {
      final name = sub.trim();
      if (name.isEmpty) continue;
      values.add('${entry.key} · $name');
    }
  }
  return values;
}

String normalizeExpertise(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Options for the typed query. An unknown value offers Add "text".
List<String> expertiseOptions({
  required List<String> choices,
  required String query,
  required Set<String> selected,
  int limit = 8,
}) {
  final typed = normalizeExpertise(query);
  final needle = typed.toLowerCase();
  final matches = <String>[];
  if (needle.isNotEmpty) {
    for (final choice in choices) {
      if (selected.contains(choice)) continue;
      if (choice.toLowerCase().contains(needle)) matches.add(choice);
      if (matches.length >= limit) break;
    }
  }
  final known = choices.any((choice) => choice.toLowerCase() == needle) ||
      selected.any((choice) => choice.toLowerCase() == needle);
  if (typed.isEmpty || known || typed.length > 80) return matches;
  return ['Add "$typed"', ...matches];
}

/// The value to store when the master picks a row, or null when it is not an add row.
String? expertiseValueFromOption(String option) {
  if (option.startsWith('Add "') && option.endsWith('"') && option.length > 6) {
    return normalizeExpertise(option.substring(5, option.length - 1));
  }
  return option;
}

const maxExpertiseSelections = 12;

/// Category id for a public master card. Known subjects win over a custom slug.
String categoryIdForSkills(
  List<String> skills,
  Map<String, String> categoryNames,
) {
  for (final skill in skills) {
    final head = skill.split(' · ').first.trim();
    for (final entry in categoryNames.entries) {
      if (entry.value == head || entry.value == skill) return entry.key;
    }
  }
  if (skills.isEmpty) return 'music';
  final slug = skills.first
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  if (slug.isEmpty) return 'music';
  return slug.length > 40 ? slug.substring(0, 40) : slug;
}

/// True when this master belongs under the selected Masters filter.
bool masterMatchesFilter({
  required String? filter,
  required String categoryId,
  required List<String> skills,
  required Map<String, String> categoryNames,
}) {
  if (filter == null || filter.isEmpty) return true;
  final categoryName = categoryNames[filter];
  if (categoryName != null) {
    if (categoryId == filter) return true;
    return skills.any(
      (skill) => skill == categoryName || skill.startsWith('$categoryName · '),
    );
  }
  final needle = filter.toLowerCase();
  return skills.any((skill) => skill.toLowerCase() == needle);
}

/// Custom expertise that should appear beside the standard Masters filters.
List<String> customExpertiseFilters(
  Iterable<List<String>> skillLists,
  Map<String, String> categoryNames,
) {
  final known = categoryNames.values.toSet();
  final custom = <String>{};
  for (final skills in skillLists) {
    for (final skill in skills) {
      final value = skill.trim();
      if (value.isEmpty || known.contains(value)) continue;
      if (known.any((name) => value.startsWith('$name · '))) continue;
      custom.add(value);
    }
  }
  return custom.toList()..sort();
}
