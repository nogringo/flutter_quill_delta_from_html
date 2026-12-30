import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/block_tags.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/disabled_formats.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';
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
  'link',
  'script',
  'strike',
  'underline',
};

const Set<String> _lineAttributes = {
  'align',
  'direction',
  'indent',
  'line-height',
};

final RegExp _inheritedColor = RegExp(r'^\s*color\s*:\s*inherit\s*$');

/// Whether [link] loses the color of the block around it, because browsers give
/// links their own, unless their style has `color: inherit`.
///
/// The color of an inline tag is not lost: Quill writes the color of a bold link
/// on the `<strong>` around it.
bool losesBlockColor(dom.Element link) {
  if (!link.attributes.containsKey('href')) return false;
  if (declarationsOf(styleOf(link)).any(_inheritedColor.hasMatch)) return false;
  for (dom.Element? e = link.parent; e != null; e = e.parent) {
    final String style = e.getSafeAttribute('style');
    if (parseStyleAttribute(e.localName!, style).containsKey('color')) {
      return blockTags.contains(e.localName);
    }
  }
  return false;
}

/// The style of an element that contains text or blocks, with what it inherits
/// from the elements around it.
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
    CSSVarible? onDetectLineheightCssVariable, {
    bool onlyInherited = false,
  }) {
    final dom.Element? parent = element.parent;
    final Map<String, dynamic> inherited = {
      if (parent != null && !const {'body', 'html'}.contains(parent.localName))
        ..._attributesOf(
          parent,
          onDetectLineheightCssVariable,
          onlyInherited: true,
        ),
    };
    final Map<String, dynamic> attributes = Map.from(inherited);
    // Browsers give these to headings themselves
    if (element.isHeader) {
      attributes.remove('size');
      attributes.remove('bold');
    }
    if (element.localName == 'center') attributes['align'] = 'center';
    if (element.isStrong) attributes['bold'] = true;
    if (element.isItalic) attributes['italic'] = true;
    if (element.isUnderline) attributes['underline'] = true;
    if (element.isStrike) attributes['strike'] = true;
    if (element.isSubscript) attributes['script'] = 'sub';
    if (element.isSuperscript) attributes['script'] = 'super';
    if (element.isLink) {
      if (losesBlockColor(element)) attributes.remove('color');
      final String? href = element.getAttribute('href');
      if (href != null) attributes['link'] = href;
    }

    final String style = styleOf(element);
    removeDisabledFormats(attributes, style, inherited: inherited);
    if (element.attributes.containsKey('dir')) attributes.remove('direction');
    // Some values have no attribute, like `font-weight: normal`, but still
    // replace the inherited one
    for (final declaration in declarationsOf(style)) {
      final List<String> parts = declaration.split(':');
      final String? name = _inheritedProperties[parts[0].trim()];
      if (parts.length != 2 || name == null) continue;
      attributes.remove(name);
      if (parts[1].trim() == 'inherit' && inherited.containsKey(name)) {
        attributes[name] = inherited[name];
      }
    }

    final Map<String, dynamic> own = parseStyleAttribute(
      element.localName!,
      [
        // The one of a table moves the table, not its text
        if (element.localName != 'table') element.getSafeAttribute('align'),
        element.getSafeAttribute('dir'),
        // Comes last, because it wins over the attributes
        style,
      ].join(';'),
      onDetectLineheightCssVariable: onDetectLineheightCssVariable,
    );
    final bool isInline = !blockTags.contains(element.localName);
    if (isInline) own.remove('indent');
    if (onlyInherited) {
      // The background of a line of text also applies to the blocks inside
      own.removeWhere((name, _) =>
          !_inheritedAttributes.contains(name) &&
          !(isInline && name == 'background'));
    }
    return attributes..addAll(own);
  }
}
