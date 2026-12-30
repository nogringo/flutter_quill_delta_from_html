import 'package:flutter_quill_delta_from_html/parser/internal/css_wide_keywords.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';

final RegExp _decorationLine =
    RegExp('none|inherit|initial|underline|overline|line-through');

/// Removes the formats that [style] turns off from [attributes], like `bold`
/// for `font-weight: normal`. With `inherit`, they get the value that they have
/// in [inherited].
///
/// The underline and the strikethrough of [inherited] stay, because browsers
/// also draw the ones of a tag on the tags inside.
void removeDisabledFormats(
  Map<String, dynamic> attributes,
  String style, {
  Map<String, dynamic> inherited = const {},
}) {
  final List<String> declarations = declarationsOf(style);
  for (final declaration in declarations) {
    final List<String> parts = declaration.split(':');
    if (parts.length != 2) continue;
    final String property = parts[0].trim();
    final String value = parts[1].trim();

    final String? name = inheritedProperties[property];
    if (name != null && (value == 'inherit' || value == 'initial')) {
      attributes.remove(name);
      if (value == 'inherit' && inherited.containsKey(name)) {
        attributes[name] = inherited[name];
      }
      continue;
    }

    switch (property) {
      case 'text-align':
        if (value == 'start') attributes.remove('align');
      case 'direction':
        if (value == 'ltr') attributes.remove('direction');
      case 'font-size':
        if (value == 'medium') attributes.remove('size');
      case 'font-weight':
        final double? weight = double.tryParse(value);
        if (value == 'normal' ||
            value == 'lighter' ||
            // Browsers show the weights from 600 as bold
            weight != null && weight < 600) {
          attributes.remove('bold');
        }
      case 'font-style':
        if (value == 'normal') attributes.remove('italic');
      case 'text-decoration-line':
        if (!_decorationLine.hasMatch(value)) continue;
        for (final name in const ['underline', 'strike']) {
          if (!inherited.containsKey(name)) attributes.remove(name);
        }
      case 'vertical-align':
        if (!const {'baseline', 'inherit', 'initial'}.contains(value)) continue;
        // Reset style sheets like normalize.css raise a `<sup>` this way
        if (_isMovedVertically(declarations)) continue;
        attributes.remove('script');
        // The text inside a `<sup>` stays raised
        if (inherited.containsKey('script')) {
          attributes['script'] = inherited['script'];
        }
    }
  }
}

bool _isMovedVertically(List<String> declarations) {
  final Map<String, String> values = {
    for (final declaration in declarations)
      if (declaration.split(':') case [final property, final value])
        property.trim(): value.trim(),
  };
  if (values['position'] != 'relative') return false;
  // `bottom` has no effect next to a `top`
  final String? offset = [values['top'], values['bottom']]
      .whereType<String>()
      .where((value) => value.contains(RegExp(r'\d')))
      .firstOrNull;
  return offset != null && offset.contains(RegExp('[1-9]'));
}
