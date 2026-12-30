import 'package:flutter_quill_delta_from_html/parser/internal/shorthands.dart';

final RegExp _important = RegExp(r'!\s*important\s*$', caseSensitive: false);

// Hex colors are copied to the Delta, and the names of CSS variables are
// case-sensitive
final RegExp _keptOrUppercase = RegExp(r'(#\w+|--[^\s,)]+)|[A-Z]+');

/// The declarations of [style] in lowercase, without `!important` and
/// shorthands.
///
/// The ones that had it come last, because they win over the others.
List<String> declarationsOf(String style) {
  final List<String> normal = [];
  final List<String> important = [];
  for (final declaration in style.split(';')) {
    if (_important.hasMatch(declaration)) {
      final String value = declaration.replaceFirst(_important, '');
      important.addAll(longhandsOf(value).map(_toLowerCase));
    } else {
      normal.addAll(longhandsOf(declaration).map(_toLowerCase));
    }
  }
  return [...normal, ...important];
}

String _toLowerCase(String declaration) {
  final int valueStart = declaration.indexOf(':') + 1;
  final String property = declaration.substring(0, valueStart).toLowerCase();
  final String value = declaration.substring(valueStart);
  // The names of fonts are copied to the Delta
  if (property.trimLeft().startsWith('font-family') &&
      value.trim().toLowerCase() != 'inherit') {
    return '$property$value';
  }
  return property +
      value.replaceAllMapped(
        _keptOrUppercase,
        (match) => match[1] ?? match[0]!.toLowerCase(),
      );
}
