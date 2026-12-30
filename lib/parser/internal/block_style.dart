import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/typedef/typedefs.dart';
import 'package:html/dom.dart' as dom;

/// CSS properties that a block takes from its parent, with their attribute.
const Map<String, String> _inheritedProperties = {
  'color': 'color',
  'direction': 'direction',
  'font-family': 'font',
  'font-size': 'size',
  'font-style': 'italic',
  'font-weight': 'bold',
  'line-height': 'line-height',
  'text-align': 'align',
};

final Set<String> _inheritedAttributes = {
  ..._inheritedProperties.values,
  'strike',
  'underline',
};

const Set<String> _lineAttributes = {
  'align',
  'direction',
  'indent',
  'line-height',
};

/// The style of a block element, with what it inherits from the blocks around it.
class BlockStyle {
  /// The attributes of its text.
  final Map<String, dynamic> text = {};

  /// The attributes of its line breaks.
  final Map<String, dynamic> line = {};

  BlockStyle.of(
    dom.Element element, {
    CSSVarible? onDetectLineheightCssVariable,
  }) {
    _attributesOf(element, onDetectLineheightCssVariable).forEach(
      (name, value) =>
          (_lineAttributes.contains(name) ? line : text)[name] = value,
    );
  }

  static Map<String, dynamic> _attributesOf(
    dom.Element element,
    CSSVarible? onDetectLineheightCssVariable,
  ) {
    final dom.Element? parent = element.parent;
    final Map<String, dynamic> attributes = {
      if (parent != null && !const {'body', 'html'}.contains(parent.localName))
        ..._attributesOf(parent, onDetectLineheightCssVariable),
    };
    attributes.removeWhere((name, _) => !_inheritedAttributes.contains(name));
    // Browsers give these to headings themselves
    if (element.isHeader) {
      attributes.remove('size');
      attributes.remove('bold');
    }
    if (element.localName == 'center') attributes['align'] = 'center';

    final String style = element.getSafeAttribute('style');
    // Some values have no attribute, like `font-weight: normal`, but still
    // replace the inherited one
    for (final declaration in style.split(';')) {
      final List<String> parts = declaration.split(':');
      if (parts.length != 2 || parts[1].trim() == 'inherit') continue;
      attributes.remove(_inheritedProperties[parts[0].trim()]);
    }
    if (element.attributes.containsKey('dir')) attributes.remove('direction');

    return attributes
      ..addAll(
        parseStyleAttribute(
          element.localName!,
          [
            // The one of a table moves the table, not its text
            if (element.localName != 'table') element.getSafeAttribute('align'),
            element.getSafeAttribute('dir'),
            // Comes last, because it wins over the attributes
            style,
          ].join(';'),
          onDetectLineheightCssVariable: onDetectLineheightCssVariable,
        ),
      );
  }
}
