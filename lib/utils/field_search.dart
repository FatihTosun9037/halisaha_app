/// PostgREST `or` filtresi. Boş arama filtre uygulamaz.
/// `%`, `_` ve `\` LIKE jokerinden çıkarılır; değer tırnak içinde gider.
String? fieldSearchOrFilter(String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return null;

  final literal = trimmed
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_')
      .replaceAll('"', r'\"');
  final pattern = '"%$literal%"';
  return 'name.ilike.$pattern,location.ilike.$pattern';
}
