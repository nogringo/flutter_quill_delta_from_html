import 'package:html/dom.dart' as dom;

final RegExp _color =
    RegExp(r'^(?:#[\da-f]{3}|#?[\da-f]{6}|[a-z]+)$', caseSensitive: false);
final RegExp _sixDigits = RegExp(r'^[\da-f]{6}$', caseSensitive: false);

// Anything else could add declarations to the style
final RegExp _face = RegExp(r'^[^;:!()]+$');

final RegExp _size = RegExp(r'^\s*([+-]?)(\d+)');

/// The keywords of `font-size` for the sizes from 1 to 7.
const List<String> _sizes = [
  'x-small',
  'small',
  'medium',
  'large',
  'x-large',
  'xx-large',
  'xxx-large',
];

/// The CSS declarations for the `color`, `face` and `size` of [font], a `<font>`.
List<String> fontTagDeclarationsOf(dom.Element font) {
  final String color = font.attributes['color']?.trim() ?? '';
  final String face = font.attributes['face']?.trim() ?? '';
  final String? size = _sizeOf(font.attributes['size'] ?? '');
  return [
    // Browsers also read the colors that miss their `#`
    if (_color.hasMatch(color))
      'color: ${_sixDigits.hasMatch(color) ? '#' : ''}$color',
    if (_face.hasMatch(face)) 'font-family: $face',
    if (size != null) 'font-size: $size',
  ];
}

String? _sizeOf(String value) {
  final RegExpMatch? match = _size.firstMatch(value);
  final int? number = int.tryParse(match?[2] ?? '');
  if (number == null) return null;
  // The sizes with a sign are relative to 3, not to the size of the parent
  final int size = switch (match![1]) {
    '+' => 3 + number,
    '-' => 3 - number,
    _ => number,
  };
  return _sizes[size.clamp(1, 7) - 1];
}
