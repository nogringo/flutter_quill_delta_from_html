import 'font_size_parser.dart';

/// constant common line-height multiplier
const normalLineHeightMultiplier = 1.2;
final RegExp _cssVariables =
    RegExp(r'var\(\s*--([a-zA-Z0-9_-]+)\s*\)|^var\(.+');

// `em` and `rem` are left out, they do not have a size in pixels of their own
final RegExp _absoluteSize = RegExp(r'^\d*\.?\d+(px|pt|pc|cm|mm|in)$');

/// Parses a CSS `line-height` value to a multiplier of the font size.
///
/// Supports unitless values, percentages, ems (`em`), rems (`rem`), absolute units such as pixels (`px`)
/// or points (`pt`), and the keyword `normal`.
/// Adjusts the parsed value to one of the supported line heights: 1.0, 1.15, 1.5, and 2.0.
///
/// Parameters:
/// - [lineHeight]: The CSS `line-height` value to parse.
/// - [fontSize]: The font size in pixels, used to convert absolute units and `rem`. Defaults to 16.
/// - [rootFontSize]: The root font size in pixels, used for `rem` conversions. Defaults to 16.
/// - [emFontSize]: The font size in pixels of the element that declares the line height, used for `em` and
///   percentages. Defaults to [fontSize], and differs from it if the line height is inherited.
///
/// Returns:
/// The parsed `line-height` value as a multiplier of the font size.
///
/// Throws a [FormatException] if the value is negative or not supported, like `calc(1em + 10px)`.
///
/// Examples:
/// ```dart
/// print(parseLineHeight('0.8'));   // 1.0
/// print(parseLineHeight('1.1'));   // 1.0
/// print(parseLineHeight('1.2'));   // 1.15
/// print(parseLineHeight('1.3'));   // 1.5
/// print(parseLineHeight('1.7'));   // 1.5
/// print(parseLineHeight('2.2'));   // 2.0
///
/// // Example with different units
/// print(parseLineHeight('120%'));   // 1.15
/// print(parseLineHeight('1.5em'));  // 1.5
/// print(parseLineHeight('1.2rem')); // 1.15 (16 * 1.2 / 16)
/// print(parseLineHeight('24px'));   // 1.5 (24 / 16)
/// ```
double parseLineHeight(
  String lineHeight, {
  double fontSize = 16,
  double rootFontSize = 16,
  double? emFontSize,
}) {
  // Not divided if they are the same, as both can be 0
  final double emRatio =
      emFontSize == null || emFontSize == fontSize ? 1 : emFontSize / fontSize;
  final double multiplier;
  if (_absoluteSize.hasMatch(lineHeight)) {
    final double pixels = parseSizeToPx(lineHeight);
    // No text has lines of 2px: like in the README, `1.5px` means `1.5`
    multiplier = pixels <= 2 ? pixels : pixels / fontSize;
  } else if (lineHeight.endsWith('%')) {
    multiplier = double.parse(lineHeight.replaceAll('%', '')) / 100 * emRatio;
  } else if (lineHeight.endsWith('rem')) {
    multiplier = double.parse(lineHeight.replaceAll('rem', '')) *
        rootFontSize /
        fontSize;
  } else if (lineHeight.endsWith('em')) {
    multiplier = double.parse(lineHeight.replaceAll('em', '')) * emRatio;
  } else if (lineHeight == 'normal') {
    multiplier = normalLineHeightMultiplier;
  } else if (lineHeight.startsWith(_cssVariables)) {
    multiplier = 1.0;
  } else {
    multiplier = double.parse(lineHeight);
  }
  if (multiplier < 0) {
    throw FormatException('Negative line height', lineHeight);
  }

  if (multiplier < 1.15) return 1.0;
  if (multiplier < 1.25) return 1.15;
  if (multiplier < 2.0) return 1.5;
  return 2.0;
}
