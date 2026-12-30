import 'dart:math';

import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/block_tags.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/css_wide_keywords.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/disabled_formats.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/element_style.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';
import 'package:flutter_quill_delta_from_html/parser/typedef/typedefs.dart';
import 'package:html/dom.dart' as dom;

final Set<String> _inheritedAttributes = {
  ...inheritedProperties.values,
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

/// The font sizes that `flutter_quill` gives to the ones with a name, in pixels.
const Map<String, double> _namedSizes = {'small': 10, 'large': 18, 'huge': 22};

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
    if (parseStyleAttribute(e.localName!, styleOf(e)).containsKey('color')) {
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

  /// The attributes of its line breaks, without the font sizes of the text:
  /// [lineOf] has the ones of a line.
  final Map<String, dynamic> line = {};

  final dom.Element _element;

  final CSSVarible? _onDetectLineheightCssVariable;

  BlockStyle.of(
    dom.Element element, {
    CSSVarible? onDetectLineheightCssVariable,
  })  : _element = element,
        _onDetectLineheightCssVariable = onDetectLineheightCssVariable {
    _attributesOf(
      element,
      onDetectLineheightCssVariable,
      lineFontSizeOf(element),
    ).forEach(
      (name, value) =>
          (_lineAttributes.contains(name) ? line : text)[name] = value,
    );
  }

  /// The attributes of the line break after [content].
  ///
  /// The editor multiplies the line height by the largest font size of the line.
  Map<String, dynamic> lineOf(Iterable<Operation> content) {
    if (!line.containsKey('line-height')) return line;
    final double defaultSize = lineFontSizeOf(_element);
    final double fontSize = content.map(_sizeOf).fold(defaultSize, max);
    if (fontSize == defaultSize) return line;
    return {
      ...line,
      'line-height': _attributesOf(
        _element,
        _onDetectLineheightCssVariable,
        fontSize,
      )['line-height'],
    };
  }

  static double _sizeOf(Operation op) {
    final Object? size = op.attributes?['size'];
    return _namedSizes[size] ?? double.tryParse('$size') ?? 0;
  }

  /// The [fontSize] is the one of the line that gets the attributes, even for the
  /// parents: a line height is inherited in pixels, unless it has no unit.
  static Map<String, dynamic> _attributesOf(
    dom.Element element,
    CSSVarible? onDetectLineheightCssVariable,
    double fontSize, {
    bool onlyInherited = false,
  }) {
    final dom.Element? parent = element.parent;
    final Map<String, dynamic> inherited = {
      if (parent != null && !const {'body', 'html'}.contains(parent.localName))
        ..._attributesOf(
          parent,
          onDetectLineheightCssVariable,
          fontSize,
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

    if (element.getSafeAttribute('dir').toLowerCase() case 'ltr' || 'auto') {
      attributes.remove('direction');
    }
    final String style = styleOf(element);
    removeDisabledFormats(attributes, style, inherited: inherited);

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
      elementFontSize: fontSize,
      emFontSize: fontSizeOf(element),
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
