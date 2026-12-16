/// Prefers the current R2 reference column and keeps legacy posts readable.
String communityPostMediaReference(Map<String, dynamic> post) {
  for (final key in const ['media_object_key', 'media_url']) {
    final reference = post[key]?.toString().trim();
    if (reference != null && reference.isNotEmpty) return reference;
  }
  return '';
}
