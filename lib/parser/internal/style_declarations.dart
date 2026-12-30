final RegExp _important = RegExp(r'!\s*important\s*$', caseSensitive: false);

/// The declarations of [style], without `!important`.
///
/// The ones that had it come last, because they win over the others.
List<String> declarationsOf(String style) {
  final List<String> normal = [];
  final List<String> important = [];
  for (final declaration in style.split(';')) {
    if (_important.hasMatch(declaration)) {
      important.add(declaration.replaceFirst(_important, ''));
    } else {
      normal.add(declaration);
    }
  }
  return [...normal, ...important];
}
