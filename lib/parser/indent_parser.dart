/// Converts a CSS `padding-left` || 'padding-right' value to a standardized indentation level.
///
/// The method supports various units such as `px`, `pt`, `pc`, `em`, `rem`, and `%`.
/// The conversion is based on the following assumptions, `3em` being the size
/// of a level in Quill and in the HTML exported by `vsc_quill_delta_to_html`:
/// - `48px` equals 1 indentation level
/// - `36pt` equals 1 indentation level
/// - `3pc` equals 1 indentation level
/// - `3em` or `3rem` equals 1 indentation level
/// - `100%` equals 1 indentation level
///
/// If the unit is not recognized, the indentation level defaults to 0.
///
/// [value] The CSS `padding-left` value as a string (e.g., "96px", "6em").
///
/// Returns the corresponding indentation level as an integer.
int parseToIndent(String value) {
  // Extract numeric part from the value and parse it to double
  double indentValue =
      double.tryParse(value.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0;

  // Extract the unit part from the value
  String unit = value.replaceAll(RegExp(r'[\d.]'), '').trim();

  // Convert the value to an indentation level based on the unit
  switch (unit) {
    case 'px':
      indentValue /= 48; // Assume 48px = 1 indent level
      break;
    case 'pt':
      indentValue /= 36; // Assume 36pt = 1 indent level
      break;
    case 'pc':
      indentValue /= 3; // Assume 3pc = 1 indent level
      break;
    case 'em':
    case 'rem':
      indentValue /= 3; // Assume 3em or 3rem = 1 indent level
      break;
    case '%':
      indentValue /= 100; // Assume 100% = 1 indent level
      break;
    default:
      indentValue = 0; // If unit is not recognized, set indent level to 0
      break;
  }
  // Round to the nearest whole number for the indent level
  int indentLevel = indentValue.round();
  return indentLevel < 1
      ? 0
      : indentLevel > 5
          ? 5
          : indentLevel;
}
