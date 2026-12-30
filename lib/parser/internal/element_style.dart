import 'dart:math';

import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/font_size_parser.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/font_size_keywords.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';
import 'package:html/dom.dart' as dom;

typedef _FontSize = ({double pixels, bool isDefault});

const _FontSize _defaultFontSize = (pixels: 16, isDefault: true);

final RegExp _emOrPercentage = RegExp(r'^([\d.]+)(em|%)$');

/// The values that `parseStyleAttribute` reads as `small`, `large` and `huge`.
const Set<String> _quillSizes = {'0.75em', '1.5em', '2.5em'};

/// The font sizes that browsers give to headings, in `em`.
const Map<String, double> _headingSizes = {
  'h1': 2,
  'h2': 1.5,
  'h3': 1.17,
  'h4': 1,
  'h5': 0.83,
  'h6': 0.67,
};

/// The declarations of [declaredStyleOf], with the font size in pixels if it is
/// relative to the one of the parent, or the default one in a heading.
String styleOf(dom.Element element) => declarationsOf(declaredStyleOf(element))
    .map((declaration) => _withAbsoluteFontSize(declaration, element))
    .join(';');

String _withAbsoluteFontSize(String declaration, dom.Element element) {
  final String? value = _fontSizeIn(declaration);
  // Without a size, the text of a heading gets the one of the heading
  if (value case 'initial' || 'medium' when _isInHeading(element)) {
    return 'font-size:${_defaultFontSize.pixels}px';
  }
  final double? ratio = value == null ? null : _ratioOf(value);
  if (ratio == null) return declaration;
  // Unlike the size in pixels, it leaves the text without a size if the parent
  // has none. A heading does not have the size of its parent by default.
  if (ratio == 1 && !element.isHeader) return 'font-size:inherit';

  final _FontSize parent = _fontSizeOf(element.parent);
  if (parent.isDefault && _quillSizes.contains(value)) return declaration;
  // The rounding hides the errors of floating-point numbers, like 56.99999999
  return 'font-size:${(parent.pixels * ratio).toStringAsFixed(3)}px';
}

bool _isInHeading(dom.Element? element) =>
    element != null && (element.isHeader || _isInHeading(element.parent));

String? _fontSizeIn(String declaration) {
  final List<String> parts = declaration.split(':');
  return parts.length == 2 && parts[0].trim() == 'font-size'
      ? parts[1].trim()
      : null;
}

/// The number that multiplies the font size of the parent, or null if [value] is
/// not relative to it.
double? _ratioOf(String value) {
  if (value == 'inherit') return 1;
  if (value == 'larger') return 1.2;
  if (value == 'smaller') return 1 / 1.2;
  final RegExpMatch? match = _emOrPercentage.firstMatch(value);
  final double? number = double.tryParse(match?[1] ?? '');
  return number != null && match![2] == '%' ? number / 100 : number;
}

/// The font size of [element] in browsers, in pixels.
double fontSizeOf(dom.Element element) => _fontSizeOf(element).pixels;

/// The font size of [element] in browsers.
///
/// It is the default one if no `font-size` sets it, even in a heading.
_FontSize _fontSizeOf(dom.Element? element) {
  // The converter ignores the style of the `<body>`
  if (element == null || const {'body', 'html'}.contains(element.localName)) {
    return _defaultFontSize;
  }
  final _FontSize parent = _fontSizeOf(element.parent);
  _FontSize size = (
    pixels: parent.pixels * (_headingSizes[element.localName] ?? 1),
    isDefault: parent.isDefault,
  );
  for (final declaration in declarationsOf(declaredStyleOf(element))) {
    final String? value = _fontSizeIn(declaration);
    if (value == null) continue;
    if (value == 'inherit') {
      size = parent;
    } else if (value case 'initial' || 'medium') {
      size = _defaultFontSize;
    } else if (_pixelsOf(value, parent.pixels) case final pixels?) {
      size = (pixels: pixels, isDefault: false);
    }
  }
  return size;
}

/// The font size that `flutter_quill` gives to the lines of [element], in pixels.
///
/// Smaller text does not reduce the height of a line, not even in `<h5>` and `<h6>`.
double lineFontSizeOf(dom.Element? element) => element == null
    ? _defaultFontSize.pixels
    : max(
        _defaultFontSize.pixels * (_headingSizes[element.localName] ?? 1),
        lineFontSizeOf(element.parent),
      );

double? _pixelsOf(String value, double parentPixels) {
  final double? ratio = _ratioOf(value);
  if (ratio != null) return parentPixels * ratio;
  try {
    return fontSizeKeywords[value] ?? parseSizeToPx(value);
  } on UnsupportedError {
    return null;
  }
}
