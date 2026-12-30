import 'package:flutter_quill_delta_from_html/parser/indent_parser.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/style_declarations.dart';
import 'package:flutter_quill_delta_from_html/parser/typedef/typedefs.dart';

import 'colors.dart';
import 'font_size_parser.dart';
import 'internal/block_tags.dart';
import 'internal/disabled_formats.dart';
import 'internal/font_size_keywords.dart';
import 'line_height_parser.dart';

/// Checks if the given [tag] corresponds to an inline HTML element.
///
/// Inline elements include: 'i', 'em', 'u', 'ins', 's', 'del', 'strike', 'b', 'strong', 'sub', 'sup'.
///
/// Parameters:
/// - [tag]: The HTML tag name to check.
///
/// Returns:
/// `true` if [tag] is an inline element, `false` otherwise.
bool isInline(String tag) {
  return [
    "i",
    "em",
    "u",
    "ins",
    "s",
    "del",
    "strike",
    "b",
    "strong",
    "sub",
    "sup"
  ].contains(tag);
}

final RegExp _length = RegExp(r'^([\d.]+(px|pt|pc|r?em|%)|0[a-z]*)$');

final RegExp _cssVariable = RegExp(r'\bvar\(', caseSensitive: false);

/// Parses a CSS style attribute string into Delta attributes.
///
/// Converts CSS styles (like 'text-align', 'color', 'font-size', etc.) from [style]
/// into Quill Delta attributes suitable for rich text formatting.
///
/// Parameters:
/// - [style]: The CSS style attribute string to parse.
/// - [elementFontSize]: The font size of the element in pixels, used to convert the line height.
///   Defaults to the one in [style], or 16.
/// - [emFontSize]: The font size in pixels that a line height in `em` or `%` is relative to, if it is
///   not the one of the element.
///
/// Returns:
/// A map of Delta attributes derived from the CSS styles.
///
/// Example:
/// ```dart
/// final style = 'color: #ff0000; font-size: 16px;';
/// print(parseStyleAttribute(style)); // Output: {'color': '#ff0000', 'size': '16'}
/// ```
Map<String, dynamic> parseStyleAttribute(
  String tag,
  String style, {
  CSSVarible? onDetectLineheightCssVariable,
  double? elementFontSize,
  double? emFontSize,
}) {
  Map<String, dynamic> attributes = {};
  final Map<String, int> indentations = {};
  if (style.isEmpty) return attributes;

  final styles = declarationsOf(style);
  double? fontSize;
  final List<String> lineHeightValues = [];

  for (var style in styles) {
    final parts = style.split(':');
    if (parts.length == 2) {
      final key = parts[0].trim();
      final value = parts[1].trim();

      // The last value of a repeated property wins
      removeDisabledFormats(attributes, style);
      switch (key) {
        case 'text-align':
          if (value case 'left' || 'center' || 'right' || 'justify') {
            attributes['align'] = value;
          } else if (value == 'end') {
            // In flutter_quill, `right` is the end of the line in both directions:
            // https://github.com/singerdmx/flutter-quill/issues/2205
            attributes['align'] = 'right';
          }
          break;
        case 'direction':
          if (value == 'rtl') {
            attributes['direction'] = value;
          }
          break;
        case 'color':
          final color = validateAndGetColor(value);
          if (color != null) attributes['color'] = color;
          break;
        case 'background-color':
          final color = validateAndGetColor(value);
          if (color != null) {
            attributes['background'] = color;
          } else if (value case 'inherit' || 'initial' || 'transparent') {
            attributes.remove('background');
          }
          break;
        case 'padding-left' || 'padding-right':
          final indentation = parseToIndent(value);
          if (indentation == 0 &&
              !const {'inherit', 'initial'}.contains(value) &&
              !_length.hasMatch(value)) {
            break;
          }
          // Both sides share the attribute: 0 keeps the value of the other one
          indentations.remove(key);
          if (indentation != 0) indentations[key] = indentation;
          attributes.remove('indent');
          if (indentations.isNotEmpty) {
            attributes['indent'] = indentations.values.last;
          }
          break;
        case 'font-size':
          if (value case 'inherit' || 'initial' || 'medium') {
            fontSize = null;
            break;
          }
          String? sizeToPass;

          // Handle default values used by [vsc_quill_delta_to_html]
          if (value == '0.75em') {
            fontSize = 10;
            sizeToPass = 'small';
          } else if (value == '1.5em') {
            fontSize = 18;
            sizeToPass = 'large';
          } else if (value == '2.5em') {
            fontSize = 22;
            sizeToPass = 'huge';
          } else {
            try {
              final size = fontSizeKeywords[value] ?? parseSizeToPx(value);
              if (size <= 10) {
                fontSize = 10;
                sizeToPass = 'small';
              } else {
                fontSize = size.floorToDouble();
                sizeToPass = '${size.floor()}';
              }
            } on UnsupportedError {
              //ignore error
              break;
            }
          }
          attributes['size'] = sizeToPass;
          break;
        case 'font-family':
          if (!const {'', 'inherit', 'initial'}.contains(value) &&
              !_cssVariable.hasMatch(value)) {
            attributes['font'] = value;
          }
          break;
        case 'line-height':
          if (value case 'inherit' || 'initial') {
            lineHeightValues.clear();
          } else {
            lineHeightValues.add(value);
          }
          break;
        case 'font-style':
          if (value.contains('italic') || value.contains('oblique')) {
            attributes['italic'] = true;
          }
          break;
        case 'text-decoration-line':
          if (value.contains('underline')) {
            attributes['underline'] = true;
          }
          if (value.contains('line-through')) {
            attributes['strike'] = true;
          }
          break;
        case 'font-weight':
          // Browsers show the weights from 600 as bold
          if (value == 'bold' ||
              value == 'bolder' ||
              (double.tryParse(value) ?? 0) >= 600) {
            attributes['bold'] = true;
          }
          break;
        case 'vertical-align':
          // On a block or a table cell, it does not raise or lower the text
          if (value case 'sub' || 'super' when !blockTags.contains(tag)) {
            attributes['script'] = value;
          }
          break;
        default:
          break;
      }
    } else {
      switch (style) {
        case 'justify' || 'center' || 'left' || 'right':
          attributes['align'] = style;
        case 'rtl':
          attributes['direction'] = 'rtl';
        case 'true' || 'false':
          // Treat as check list
          if (style == 'true') {
            attributes['list'] = 'checked';
          } else {
            attributes['list'] = 'unchecked';
          }
          break;
        default:
          break;
      }
    }
  }

  // The font size can be declared after the line height
  for (final value in lineHeightValues.reversed) {
    double? lineHeight =
        onDetectLineheightCssVariable?.call(tag, 'line-height', value);
    if (lineHeight == null) {
      try {
        lineHeight = parseLineHeight(
          value,
          fontSize: elementFontSize ?? fontSize ?? 16.0,
          emFontSize: emFontSize,
        );
      } on FormatException {
        // Like in browsers, the value declared before stays
        continue;
      }
    }
    attributes['line-height'] = lineHeight;
    break;
  }

  return attributes;
}

/// Parses a CSS `<img>` style attribute string into Delta attributes.
///
/// Converts CSS styles (like 'width', 'height', 'margin') from [style]
/// into Quill Delta attributes suitable for image rich text formatting.
///
/// Parameters:
/// - [style]: The CSS style attribute string to parse.
///
/// Returns:
/// A map of Delta attributes derived from the CSS styles.
///
/// Example:
/// ```dart
/// final style = 'width: 50px; height: 250px;';
/// print(parseStyleAttribute(style)); // Output: {'width': '50px', 'height': '250px'}
/// ```
Map<String, dynamic> parseImageStyleAttribute(String style, String align) {
  Map<String, dynamic> attributes = {};

  final styles = declarationsOf(style);
  for (var style in styles) {
    final parts = style.split(':');
    if (parts.length == 2) {
      final key = parts[0].trim();
      final value = parts[1].trim();

      switch (key) {
        case 'width':
          attributes['width'] = value;
          break;
        case 'height':
          attributes['height'] = value;
          break;
        case 'margin':
          attributes['margin'] = value;
          break;
        default:
          // Ignore other styles
          break;
      }
    }
  }

  if (align.isNotEmpty) attributes['alignment'] = align;
  return attributes;
}
