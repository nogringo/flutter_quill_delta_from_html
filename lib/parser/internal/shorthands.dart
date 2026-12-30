import 'package:flutter_quill_delta_from_html/parser/colors.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/css_wide_keywords.dart';

// A word, or a function like `url(a.png)`, which can contain other functions
final RegExp _backgroundPart =
    RegExp(r'[^\s,/()]+(?:\((?:[^()]|\([^()]*\))*\))?');

// The order is fixed: the size and the family are required, and come last
final RegExp _font = RegExp(
  r'^((?:(?:normal|italic|oblique|small-caps|bold|bolder|lighter|\d+|[a-z-]*(?:condensed|expanded))\s+)*)'
  r'([\d.]+(?:[a-z]+|%)|0|[a-z-]*(?:small|large)|medium|smaller|larger|[a-z]+\([^()]*\))'
  r'''(?:\s*/\s*([^\s"']+))?'''
  r'''(?:\s+|(?=["']))([^\d\s/].*)$''',
  caseSensitive: false,
  dotAll: true,
);
final RegExp _fontStyle = RegExp('italic|oblique', caseSensitive: false);
final RegExp _fontWeight =
    RegExp(r'\b(?:bold|bolder|lighter|\d+)\b', caseSensitive: false);

// `all` leaves the direction out
final List<String> _propertiesOfAll = [
  ...inheritedProperties.keys.where((property) => property != 'direction'),
  'background-color',
  'bottom',
  'height',
  'margin',
  'padding-left',
  'padding-right',
  'position',
  'text-decoration-line',
  'top',
  'vertical-align',
  'width',
];

/// The declarations that [declaration] stands for if it is a shorthand (`all`,
/// `background`, `font` or `text-decoration`), or else [declaration] itself.
///
/// The properties that a `font` leaves out get their default value.
List<String> longhandsOf(String declaration) {
  final int colon = declaration.indexOf(':');
  if (colon == -1) return [declaration];
  final String value = declaration.substring(colon + 1).trim();
  return switch (declaration.substring(0, colon).trim().toLowerCase()) {
    'all' when cssWideKeywords.contains(value.toLowerCase()) => [
        for (final property in _propertiesOfAll) '$property:$value',
      ],
    'background' => _backgroundLonghands(value),
    'font' => _fontLonghands(value),
    'text-decoration' => ['text-decoration-line:$value'],
    _ => [declaration],
  };
}

List<String> _backgroundLonghands(String value) {
  final List<String> parts =
      _backgroundPart.allMatches(value).map((match) => match[0]!).toList();
  final String? color = parts
      .where((part) => validateAndGetColor(part) != null)
      .followedBy(parts.where(_isKeywordWithoutColor))
      .firstOrNull;
  return switch (color?.toLowerCase()) {
    // An image or a gradient keeps the color declared before it, which is
    // usually its fallback
    null => const [],
    'none' => const ['background-color:transparent'],
    _ => ['background-color:$color'],
  };
}

bool _isKeywordWithoutColor(String part) => const {
      'none',
      'transparent',
      ...cssWideKeywords
    }.contains(part.toLowerCase());

List<String> _fontLonghands(String value) {
  if (cssWideKeywords.contains(value.toLowerCase())) {
    return [
      'font-style:$value',
      'font-weight:$value',
      'font-size:$value',
      'line-height:$value',
      'font-family:$value',
    ];
  }
  final RegExpMatch? font = _font.firstMatch(value);
  if (font == null) return const [];
  return [
    'font-style:${_fontStyle.stringMatch(font[1]!) ?? 'normal'}',
    'font-weight:${_fontWeight.stringMatch(font[1]!) ?? 'normal'}',
    'font-size:${font[2]}',
    'line-height:${font[3] ?? 'initial'}',
    'font-family:${font[4]}',
  ];
}
