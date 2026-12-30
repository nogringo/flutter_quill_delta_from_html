import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/css_wide_keywords.dart';
import 'package:html/dom.dart' as dom;

/// The Delta attributes of [element], an `<img>` in this [link], or null if it
/// has none.
Map<String, dynamic>? imageAttributesOf(dom.Element element, {String? link}) {
  final Map<String, dynamic> attributes = {
    ..._valuesOf(element, const ['alt']),
    ..._sizeAndStyleOf(element),
    if (link != null) 'link': link,
  };
  return attributes.isEmpty ? null : attributes;
}

/// The Delta attributes of [element], a video, or null if it has none.
Map<String, dynamic>? videoAttributesOf(dom.Element element) {
  final Map<String, dynamic> attributes = _sizeAndStyleOf(element);
  return attributes.isEmpty ? null : attributes;
}

Map<String, dynamic> _sizeAndStyleOf(dom.Element element) {
  final String style = element.attributes['style'] ?? '';
  final Map<String, dynamic> properties =
      parseImageStyleAttribute(style, element.attributes['align'] ?? '');
  final String ownStyle = properties.entries
      .where((entry) => !cssWideKeywords.contains(entry.value))
      .map((entry) => '${entry.key}:${entry.value}')
      .join(';');
  return {
    // Like in browsers, the size in the style wins, even `initial`
    for (final entry in _valuesOf(element, const ['width', 'height']).entries)
      if (!properties.containsKey(entry.key)) entry.key: entry.value,
    if (style.isNotEmpty && ownStyle.isNotEmpty) 'style': ownStyle,
  };
}

/// The HTML attributes of [element] with these [names], without the empty ones.
Map<String, dynamic> _valuesOf(dom.Element element, List<String> names) => {
      for (final name in names)
        if (element.attributes[name] case final value?
            when value.trim().isNotEmpty)
          name: value,
    };
