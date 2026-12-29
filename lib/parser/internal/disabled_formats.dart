/// Removes the formats that [style] turns off from [attributes], like `bold`
/// for `font-weight: normal`.
void removeDisabledFormats(Map<String, dynamic> attributes, String style) {
  for (final declaration in style.split(';')) {
    final List<String> parts = declaration.split(':');
    if (parts.length != 2) continue;
    final String value = parts[1].trim();

    switch (parts[0].trim()) {
      case 'font-weight':
        final double? weight = double.tryParse(value);
        // Browsers show the weights from 600 as bold
        if (value == 'normal' ||
            value == 'lighter' ||
            weight != null && weight < 600) {
          attributes.remove('bold');
        }
      case 'font-style':
        if (value == 'normal') attributes.remove('italic');
    }
  }
}
