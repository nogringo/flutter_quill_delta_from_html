import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:html/dom.dart' as dom;

/// The Delta attributes of [element], an `<img>`, or null if it has none.
Map<String, dynamic>? imageAttributesOf(dom.Element element) {
  final String style = element.attributes['style'] ?? '';
  final Map<String, dynamic> properties =
      parseImageStyleAttribute(style, element.attributes['align'] ?? '');
  final Map<String, dynamic> attributes = {
    // Like in browsers, the size in the style wins
    for (final entry in _sizeOf(element).entries)
      if (!properties.containsKey(entry.key)) entry.key: entry.value,
    if (style.isNotEmpty)
      'style': properties.entries
          .map((entry) => '${entry.key}:${entry.value}')
          .join(';'),
  };
  return attributes.isEmpty ? null : attributes;
}

/// The Delta attributes of [element], a video, or null if it has none.
Map<String, dynamic>? videoAttributesOf(dom.Element element) {
  final Map<String, dynamic> size = _sizeOf(element);
  return size.isEmpty ? null : size;
}

Map<String, dynamic> _sizeOf(dom.Element element) => {
      for (final name in const ['width', 'height'])
        if (element.attributes[name] case final value?
            when value.trim().isNotEmpty)
          name: value,
    };
