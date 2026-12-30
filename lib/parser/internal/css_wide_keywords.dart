/// The keywords that every CSS property accepts.
const Set<String> cssWideKeywords = {
  'inherit',
  'initial',
  'unset',
  'revert',
  'revert-layer',
};

/// The CSS properties that an element takes from its parent, with their
/// attribute.
const Map<String, String> inheritedProperties = {
  'color': 'color',
  'direction': 'direction',
  'font-family': 'font',
  'font-size': 'size',
  'font-style': 'italic',
  'font-weight': 'bold',
  'line-height': 'line-height',
  'text-align': 'align',
};
