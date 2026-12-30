import 'dart:math';

import 'internal/raw_css_colors.dart';

/// Validates and retrieves the color string in hexadecimal format.
///
/// If [colorString] starts with '#', it's converted to `#RRGGBB`, or to `#AARRGGBB` if it has an opacity.
/// Otherwise, attempts to convert [colorString] to hexadecimal format using supported color formats.
///
/// Parameters:
/// - [colorString]: The input color string to validate and convert.
///
/// Returns:
/// The validated color string in hexadecimal format, or `null` if it is not a supported color.
///
/// Example:
/// ```dart
/// print(validateAndGetColor('#ff0000')); // Output: #ff0000
/// print(validateAndGetColor('#f00')); // Output: #ff0000
/// print(validateAndGetColor('#ff000080')); // Output: #80ff0000
/// print(validateAndGetColor('rgb(255, 0, 0)')); // Output: #ff0000
/// print(validateAndGetColor('hsl(0, 100%, 50%)')); // Output: #ff0000
/// print(validateAndGetColor('red')); // Output: #ff0000
/// ```
String? validateAndGetColor(String colorString) {
  if (colorString.startsWith('#')) return _parseHex(colorString);
  try {
    return colorToHex(colorString);
  } catch (_) {
    return null;
  }
}

final RegExp _hexColor =
    RegExp(r'^#([\da-f]{3,4}|[\da-f]{6}|[\da-f]{8})$', caseSensitive: false);

String? _parseHex(String color) {
  if (!_hexColor.hasMatch(color)) return null;
  String digits = color.substring(1);
  if (digits.length < 6) {
    digits = digits.split('').map((digit) => digit * 2).join();
  }
  // CSS has the opacity last, Quill has it first
  return '#${digits.substring(6)}${digits.substring(0, 6)}';
}

/// Decides the color format type and converts it to hexadecimal format.
///
/// Detects the type of color from [color] and calls the corresponding conversion function:
/// - If [color] starts with 'rgb(', converts it using [rgbToHex].
/// - If [color] starts with 'rgba(', converts it using [rgbaToHex].
/// - If [color] starts with 'hsl(', converts it using [hslToHex].
/// - If [color] starts with 'hsla(', converts it using [hslaToHex].
/// - Otherwise, treats it as a color name and converts it using [colorNameToHex].
///
/// Throws [ArgumentError] if the color format is not supported.
///
/// Parameters:
/// - [color]: The input color string to convert to hexadecimal format.
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(colorToHex('rgb(255, 0, 0)')); // Output: #ff0000
/// print(colorToHex('hsla(0, 100%, 50%, 0.5)')); // Output: #ff0000
/// print(colorToHex('red')); // Output: #ff0000
/// ```
String? colorToHex(String color) {
  color = color.toLowerCase();
  // Detectar el tipo de color y llamar a la función correspondiente
  if (color.startsWith('rgb(')) {
    return rgbToHex(color);
  } else if (color.startsWith('rgba(')) {
    return rgbaToHex(color);
  } else if (color.startsWith('hsl(')) {
    return hslToHex(color);
  } else if (color.startsWith('hsla(')) {
    return hslaToHex(color);
  } else {
    return colorNameToHex(color);
  }
}

/// Parses an RGB color string to a valid hexadecimal color string.
///
/// Converts the RGB color format string [rgb] (e.g., 'rgb(255, 0, 0)') to its hexadecimal representation.
///
/// Parameters:
/// - [rgb]: The RGB color string to convert to hexadecimal format.
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(rgbToHex('rgb(255, 0, 0)')); // Output: #ff0000
/// ```
String rgbToHex(String rgb) {
  final [r, g, b, a] = _splitValues(rgb);
  return _toHex(
    _toByte(r, _channelUnits),
    _toByte(g, _channelUnits),
    _toByte(b, _channelUnits),
    _toByte(a, _opacityUnits),
  );
}

/// Parses an RGBA color string to a valid hexadecimal color string.
///
/// Converts the RGBA color format string [rgba] (e.g., 'rgba(255, 0, 0, 0.5)') to its hexadecimal representation.
///
/// Parameters:
/// - [rgba]: The RGBA color string to convert to hexadecimal format.
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(rgbaToHex('rgba(255, 0, 0, 0.5)')); // Output: #ff000080
/// ```
String rgbaToHex(String rgba) => rgbToHex(rgba);

/// Parses an HSL color string to a valid hexadecimal color string.
///
/// Converts the HSL color format string [hsl] (e.g., 'hsl(0, 100%, 50%)') to its hexadecimal representation.
///
/// Parameters:
/// - [hsl]: The HSL color string to convert to hexadecimal format.
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(hslToHex('hsl(0, 100%, 50%)')); // Output: #ff0000
/// ```
String hslToHex(String hsl) {
  final [h, s, l, a] = _splitValues(hsl);
  final [r, g, b] = _hslToRgb(
    _parseValue(h, _hueUnits) % 360,
    _parseValue(s, _percentageUnits).clamp(0.0, 1.0),
    _parseValue(l, _percentageUnits).clamp(0.0, 1.0),
  );
  return _toHex(r, g, b, _toByte(a, _opacityUnits));
}

/// Parses an HSLA color string to a valid hexadecimal color string.
///
/// Converts the HSLA color format string [hsla] (e.g., 'hsla(0, 100%, 50%, 0.5)') to its hexadecimal representation.
///
/// Parameters:
/// - [hsla]: The HSLA color string to convert to hexadecimal format.
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(hslaToHex('hsla(0, 100%, 50%, 0.5)')); // Output: #ff000080
/// ```
String hslaToHex(String hsla) => hslToHex(hsla);

final RegExp _colorFunction =
    RegExp(r'^(?:rgb|hsl)a?\(([^()]*)\)?$', caseSensitive: false);

// `255, 0, 0, 0.5` and `255 0 0 / 0.5`
final RegExp _commaSyntax = RegExp(r'^([^,]+),([^,]+),([^,]+)(?:,([^,]+))?$');
final RegExp _spaceSyntax =
    RegExp(r'^([^\s/]+)\s+([^\s/]+)\s+([^\s/]+)(?:\s*/\s*([^\s/]+))?$');

/// Returns the three values of an RGB or HSL [color], then its opacity (`1` if it has none).
List<String> _splitValues(String color) {
  final values = _colorFunction.firstMatch(color.trim())?[1]?.trim() ?? '';
  final match =
      _commaSyntax.firstMatch(values) ?? _spaceSyntax.firstMatch(values);
  if (match == null) throw ArgumentError('Color "$color" is not supported.');
  return [match[1]!, match[2]!, match[3]!, match[4] ?? '1'];
}

// How much of each unit makes 100%, or one degree for the hue
const Map<String, num> _channelUnits = {'': 255, '%': 100};
const Map<String, num> _percentageUnits = {'': 100, '%': 100};
const Map<String, num> _opacityUnits = {'': 1, '%': 100};
const Map<String, num> _hueUnits = {
  '': 1,
  'deg': 1,
  'grad': 10 / 9,
  'rad': pi / 180,
  'turn': 1 / 360,
};

final RegExp _number = RegExp(r'^([+-]?(?:\d*\.)?\d+(?:e[+-]?\d+)?)(%|[a-z]*)$',
    caseSensitive: false);

double _parseValue(String value, Map<String, num> units) {
  final match = _number.firstMatch(value.trim());
  final unit = units[match?[2]?.toLowerCase()];
  if (unit == null) {
    throw ArgumentError('Color value "$value" is not supported.');
  }
  return double.parse(match![1]!) / unit;
}

int _toByte(String value, Map<String, num> units) =>
    (_parseValue(value, units).clamp(0.0, 1.0) * 255).round();

/// Converts HSL (Hue, Saturation, Lightness) values to RGB (Red, Green, Blue) values.
///
/// Converts the HSL color values [h], [s], and [l] to RGB values.
///
/// Parameters:
/// - [h]: Hue value (0-360).
/// - [s]: Saturation value (0-1).
/// - [l]: Lightness value (0-1).
///
/// Returns:
/// A list of integers representing the RGB values ([red, green, blue]).
///
/// Example:
/// ```dart
/// print(_hslToRgb(0, 1.0, 0.5)); // Output: [255, 0, 0] (Equivalent to #ff0000)
/// ```
List<int> _hslToRgb(double h, double s, double l) {
  double c = (1 - (2 * l - 1).abs()) * s;
  double x = c * (1 - ((h / 60) % 2 - 1).abs());
  double m = l - c / 2;
  double r = 0, g = 0, b = 0;

  if (h >= 0 && h < 60) {
    r = c;
    g = x;
  } else if (h >= 60 && h < 120) {
    r = x;
    g = c;
  } else if (h >= 120 && h < 180) {
    g = c;
    b = x;
  } else if (h >= 180 && h < 240) {
    g = x;
    b = c;
  } else if (h >= 240 && h < 300) {
    r = x;
    b = c;
  } else {
    r = c;
    b = x;
  }

  int red = ((r + m) * 255).round();
  int green = ((g + m) * 255).round();
  int blue = ((b + m) * 255).round();

  return [red, green, blue];
}

/// Converts RGB (Red, Green, Blue) values to a hexadecimal color string.
///
/// Converts the RGB values [r], [g], [b], and optional [a] (alpha) to a hexadecimal color string.
///
/// Parameters:
/// - [r]: Red value (0-255).
/// - [g]: Green value (0-255).
/// - [b]: Blue value (0-255).
/// - [a]: Alpha value (0-255), optional. Defaults to 255 (fully opaque).
///
/// Returns:
/// The converted color string in hexadecimal format.
///
/// Example:
/// ```dart
/// print(_toHex(255, 0, 0, 255)); // Output: #ff0000
/// ```
String _toHex(int r, int g, int b, int a) {
  String hexR = r.toRadixString(16).padLeft(2, '0');
  String hexG = g.toRadixString(16).padLeft(2, '0');
  String hexB = b.toRadixString(16).padLeft(2, '0');
  String hexA = a.toRadixString(16).padLeft(2, '0');
  return '#$hexA$hexR$hexG$hexB'.toUpperCase();
}

/// Converts a color name to its hexadecimal representation.
///
/// If the color name is not found in the predefined map, it throws an [ArgumentError].
///
/// Parameters:
/// - [colorName]: The name of the color to convert to hexadecimal format.
///
/// Returns:
/// The hexadecimal representation of the color name.
///
/// Example:
/// ```dart
/// print(colorNameToHex('red')); // Output: #FF0000
/// print(colorNameToHex('blue')); // Output: #0000FF
/// ```
String colorNameToHex(String colorName) {
  // Normalize the color name to lowercase
  String normalizedColorName = colorName.toLowerCase();

  // Check if the color name exists in the map
  if (colorNameToHexMap.containsKey(normalizedColorName)) {
    return colorNameToHexMap[normalizedColorName]!;
  } else {
    throw ArgumentError('Color name "$colorName" is not supported.');
  }
}
