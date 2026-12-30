import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';

final RegExp _decorationLine =
    RegExp('none|inherit|underline|overline|line-through');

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
  void inherit(String name) {
    attributes.remove(name);
    if (inherited.containsKey(name)) attributes[name] = inherited[name];
  }

  for (final declaration in declarationsOf(style)) {
    final List<String> parts = declaration.split(':');
    if (parts.length != 2) continue;
    final String value = parts[1].trim();

    switch (parts[0].trim()) {
      case 'font-size':
        if (value == 'inherit') {
          inherit('size');
        } else if (value == 'medium') {
          attributes.remove('size');
        }
      case 'font-weight':
        final double? weight = double.tryParse(value);
        if (value == 'inherit') {
          inherit('bold');
        } else if (value == 'normal' ||
            value == 'lighter' ||
            // Browsers show the weights from 600 as bold
            weight != null && weight < 600) {
          attributes.remove('bold');
        }
      case 'font-style':
        if (value == 'inherit') {
          inherit('italic');
        } else if (value == 'normal') {
          attributes.remove('italic');
        }
      case 'text-decoration' || 'text-decoration-line':
        if (!_decorationLine.hasMatch(value)) continue;
        for (final name in const ['underline', 'strike']) {
          if (!inherited.containsKey(name)) attributes.remove(name);
        }
    }
  }
}
