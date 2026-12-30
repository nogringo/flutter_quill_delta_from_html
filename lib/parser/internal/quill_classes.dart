import 'package:flutter_quill_delta_from_html/parser/internal/font_tag.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/mathml.dart';
import 'package:html/dom.dart' as dom;

final RegExp _formatClass =
    RegExp(r'^ql-(align|direction|font|indent|size)-(.+)$');

/// The sizes of the stylesheet of Quill.
const Map<String, String> _sizes = {
  'small': '0.75em',
  'large': '1.5em',
  'huge': '2.5em',
};

/// The `style` of [element], after the ones of what it wins over: the attributes
/// of a `<font>`, then the classes that Quill gives.
String declaredStyleOf(dom.Element element) => [
      if (element.localName == 'font') ...fontTagDeclarationsOf(element),
      for (final name in element.classes)
        if (_formatClass.firstMatch(name) case final match?)
          _declarationOf(match[1]!, match[2]!),
      element.attributes['style'] ?? '',
    ].join(';');

String _declarationOf(String format, String value) => switch (format) {
      'align' => 'text-align: $value',
      'direction' => 'direction: $value',
      'font' => 'font-family: $value',
      'indent' => 'padding-left: ${3 * (int.tryParse(value) ?? 0)}em',
      _ => 'font-size: ${_sizes[value] ?? value}',
    };

/// The TeX of [element], a formula of Quill or a `<math>`, or null if it is
/// neither.
///
/// `vsc_quill_delta_to_html` has no `data-value`, only the text, with its line
/// breaks as `<br>` tags.
String? formulaOf(dom.Element element) {
  if (element.localName == 'math') return mathToTex(element);
  if (element.localName != 'span' || !element.classes.contains('ql-formula')) {
    return null;
  }
  final String? value = element.attributes['data-value'];
  if (value != null) return value;

  final dom.Element copy = element.clone(true);
  for (final lineBreak in copy.querySelectorAll('br')) {
    lineBreak.replaceWith(dom.Text('\n'));
  }
  return copy.text;
}

/// Whether [element] is a code block of Quill 2, or one of its lines.
bool isQuillCodeBlock(dom.Element element) =>
    element.localName == 'div' &&
    (element.classes.contains('ql-code-block-container') ||
        element.classes.contains('ql-code-block'));

/// Whether [element] is a video of Quill, which is a block, unlike a `<video>`.
bool isQuillVideo(dom.Element element) =>
    element.localName == 'iframe' && element.classes.contains('ql-video');
