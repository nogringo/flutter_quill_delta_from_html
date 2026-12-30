import 'package:html/dom.dart' as dom;

final RegExp _whitespace = RegExp(r'[ \t\n\r\f]+');
final RegExp _invisible = RegExp('[\u2061-\u2064\u200B\uFE00-\uFE0F\uFEFF]');
final RegExp _texEncoding = RegExp(r'(^|[/-])(la)?tex$', caseSensitive: false);
final RegExp _asciiLetter = RegExp('[a-zA-Z]');
final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
final RegExp _command = RegExp(r'\\[a-zA-Z]+$');
final RegExp _startsLikeAWord = RegExp('^[a-zA-Z\u0080-\uFFFF]');
final RegExp _leadingMarks = RegExp('^[\u0300-\u036F\u20D0-\u20FF]+');
final RegExp _negation = RegExp('(.)\u0338', unicode: true);
final RegExp _single = RegExp(r'^(\\[a-zA-Z]+(\{.\})?|\\.|.)$', unicode: true);

/// What takes a script without braces around it.
final RegExp _atom = RegExp(
  r"^(\\(math[a-z]+|boldsymbol|text)\{[^{}]*\}|\\[a-zA-Z]+|\\.|[\d.]+|[^'])$",
  unicode: true,
);
final RegExp _primes = RegExp(r"^'+$");
final RegExp _zero = RegExp(r'^0*\.?0*([a-z]+|%)?$');
final RegExp _length =
    RegExp(r'^-?(\d+\.?\d*|\.\d+)(em|ex|px|pt|pc|cm|mm|in)$');

final RegExp _largeOperator = RegExp(
  r'^(\\(det|gcd|inf|lim|max|min|Pr|sup)|[∏∐∑∫∬∭∮∯∰⋀⋁⋂⋃⨀⨁⨂⨄⨆])$',
);

const Set<String> _functions = {
  ...{'arccos', 'arcsin', 'arctan', 'arg', 'cos', 'cosh', 'cot', 'coth'},
  ...{'csc', 'deg', 'det', 'dim', 'exp', 'gcd', 'hom', 'inf', 'ker', 'lg'},
  ...{'lim', 'ln', 'log', 'max', 'min', 'Pr', 'sec', 'sin', 'sinh', 'sup'},
  ...{'tan', 'tanh'},
};

/// The characters that are not the same in TeX.
///
/// KaTeX and `flutter_math_fork` read the other ones, like `α` or `≤`, as their
/// command.
const Map<String, String> _symbols = {
  r'\': r'\backslash',
  '{': r'\{',
  '}': r'\}',
  r'$': r'\$',
  '&': r'\&',
  '#': r'\#',
  '%': r'\%',
  '_': r'\_',
  '^': r'\text{\textasciicircum}',
  '~': r'\sim',
  ' ': r'\ ',
  '\u00A0': '~',
  '\u0338': r'\not',
  '\u2006': r'\,',
  '\u2009': r'\,',
  '\u2032': "'",
  '\u2033': "''",
  '\u2034': "'''",
  '\u2212': '-',
  '\u2217': '*',
  '•': r'\bullet',
  '‖': r'\|',
  '∄': r'\nexists',
  '∅': r'\emptyset',
  '∖': r'\setminus',
  '∘': r'\circ',
  '√': r'\surd',
  '⌀': r'\varnothing',
  '∥': r'\parallel',
  '⊤': r'\top',
  '⊥': r'\perp',
  '⊲': r'\lhd',
  '⊳': r'\rhd',
  '⊴': r'\unlhd',
  '⊵': r'\unrhd',
  '⋄': r'\diamond',
  '⋆': r'\star',
  '⋮': r'\vdots',
  '■': r'\blacksquare',
  '□': r'\square',
  '◻': r'\square',
  '◊': r'\lozenge',
  '★': r'\bigstar',
};

/// The fonts of the letters that start at U+1D400, `A` to `Z` then `a` to `z`.
const List<String> _letterFonts = [
  ...['mathbf', '', 'boldsymbol', 'mathcal', 'mathcal', 'mathfrak', 'mathbb'],
  ...['mathfrak', 'mathsf', 'mathsf', 'mathsf', 'mathsf', 'mathtt'],
];

/// The fonts of the Greek letters that start at U+1D6A8.
const List<String> _greekFonts = [
  ...['boldsymbol', '', 'boldsymbol', 'boldsymbol', 'boldsymbol'],
];
const String _greekLetters =
    'ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΘΣΤΥΦΧΨΩ∇αβγδεζηθικλμνξοπρςστυφχψω∂ϵϑϰϕϱϖ';

/// The fonts of the digits that start at U+1D7CE.
const List<String> _digitFonts = [
  ...['mathbf', 'mathbb', 'mathsf', 'mathsf', 'mathtt'],
];

/// The letters that have a font of their own in Unicode, like `𝐀` or `ℝ`.
///
/// `flutter_math_fork` shows most of them without their font.
final Map<String, String> _styledLetters = {
  ..._styledFrom(0x1D400, _letterFonts, _letters),
  ..._styledFrom(0x1D6A8, _greekFonts, _greekLetters),
  ..._styledFrom(0x1D7CE, _digitFonts, '0123456789'),
  for (final letter in 'ℂC ℍH ℕN ℙP ℚQ ℝR ℤZ'.split(' '))
    letter[0]: '\\mathbb{${letter[1]}}',
  for (final letter in 'ℬB ℰE ℱF ℋH ℐI ℒL ℳM ℛR ℯe ℊg ℴo'.split(' '))
    letter[0]: '\\mathcal{${letter[1]}}',
  'ℎ': 'h',
};

const String _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';

Map<String, String> _styledFrom(
        int start, List<String> fonts, String letters) =>
    {
      for (final (i, font) in fonts.indexed)
        for (int j = 0; j < letters.length; j++)
          String.fromCharCode(start + i * letters.length + j):
              font.isEmpty ? letters[j] : '\\$font{${letters[j]}}',
    };

const Map<String, String> _textSymbols = {
  r'\': r'\textbackslash{}',
  '{': r'\{',
  '}': r'\}',
  r'$': r'\$',
  '&': r'\&',
  '#': r'\#',
  '%': r'\%',
  '_': r'\_',
  '^': r'\textasciicircum{}',
  '~': r'\textasciitilde{}',
  '\u00A0': '~',
};

const Map<String, String> _fonts = {
  'normal': 'mathrm',
  'bold': 'mathbf',
  'italic': 'mathit',
  'bold-italic': 'boldsymbol',
  'double-struck': 'mathbb',
  'script': 'mathcal',
  'fraktur': 'mathfrak',
  'sans-serif': 'mathsf',
  'monospace': 'mathtt',
};

const Map<String, String> _openings = {
  '(': '(',
  '[': '[',
  '{': r'\{',
  '⟨': '⟨',
  '⌊': '⌊',
  '⌈': '⌈',
};

const Map<String, String> _closings = {
  ')': ')',
  ']': ']',
  '}': r'\}',
  '⟩': '⟩',
  '⌋': '⌋',
  '⌉': '⌉',
};

/// The delimiters that are the same on both sides.
const Map<String, String> _bars = {
  '|': '|',
  '∣': '|',
  '‖': r'\|',
  '∥': r'\|',
};

/// The elements that make the delimiters around them grow.
const Set<String> _tallTags = {
  'mfrac',
  'mover',
  'mroot',
  'msqrt',
  'mtable',
  'munder',
  'munderover',
};

/// The characters of each accent, with its command for a single character and the
/// one for a longer base.
const Map<(String, String), String> _accentsOver = {
  ('hat', 'widehat'): '^ˆ\u0302',
  ('tilde', 'widetilde'): '~˜\u0303',
  ('bar', 'overline'): '-_¯ˉ\u0304',
  ('overline', 'overline'): '―‾\u0305',
  ('vec', 'overrightarrow'): '→\u20D7',
  ('overleftarrow', 'overleftarrow'): '←\u20D6',
  ('overleftrightarrow', 'overleftrightarrow'): '↔\u20E1',
  ('dot', 'dot'): '.˙\u0307',
  ('ddot', 'ddot'): '¨\u0308',
  ('check', 'check'): 'ˇ\u030C',
  ('breve', 'breve'): '˘\u0306',
  ('acute', 'acute'): '´ˊ\u0301',
  ('grave', 'grave'): '`ˋ\u0300',
  ('mathring', 'mathring'): '˚\u030A',
  ('overbrace', 'overbrace'): '⏞',
};

const Map<(String, String), String> _accentsUnder = {
  ('underline', 'underline'): '_¯―‾\u0332',
  ('underbrace', 'underbrace'): '⏟',
};

/// Converts a `<math>` to TeX, or returns the TeX source that comes with it.
String mathToTex(dom.Element math) {
  if (math.children.isEmpty) return math.text.trim();
  return _sourceOf(math) ?? _row(math.nodes);
}

/// Whether [element] draws the `<math>` next to it.
///
/// KaTeX, MathJax and MediaWiki add both, for the screen readers.
bool isFormulaDrawing(dom.Element element) {
  if (!_isHidden(element)) return false;
  final Iterable<dom.Node> others = _contentOf(element.parent?.nodes ?? [])
      .where((node) => node is! dom.Element || !_isHidden(node));
  return others.length == 1 && _isOnlyMath(others.single);
}

bool _isHidden(dom.Element element) =>
    element.attributes['aria-hidden'] == 'true';

bool _isOnlyMath(dom.Node node) {
  if (node is! dom.Element) return false;
  if (node.localName == 'math') return true;
  final Iterable<dom.Node> content = _contentOf(node.nodes);
  return content.length == 1 && _isOnlyMath(content.single);
}

String? _sourceOf(dom.Element math) {
  final dom.Element semantics = math.children.first;
  if (semantics.localName != 'semantics') return null;
  return semantics.children
      .where((element) =>
          element.localName == 'annotation' &&
          _texEncoding.hasMatch(element.attributes['encoding']?.trim() ?? ''))
      .map((annotation) => annotation.text.trim())
      .where((source) => source.isNotEmpty)
      .firstOrNull;
}

/// The elements and the texts of [nodes], without the blank ones.
Iterable<dom.Node> _contentOf(Iterable<dom.Node> nodes) => nodes.where((node) =>
    node is dom.Element || node is dom.Text && _trim(node.data).isNotEmpty);

String _trim(String text) {
  final String line =
      text.replaceAll(_invisible, '').replaceAll(_whitespace, ' ');
  final int start = line.startsWith(' ') ? 1 : 0;
  final int end = line.endsWith(' ') ? line.length - 1 : line.length;
  return start < end ? line.substring(start, end) : '';
}

String _symbolsOf(String text) => text
    // Without a character before it, a combining mark is an error in TeX
    .replaceFirst(_leadingMarks, '')
    // TeX has the slash of `∉` first
    .replaceAllMapped(_negation, (match) => '\u0338${match[1]}')
    .runes
    .map(String.fromCharCode)
    .map((char) => _symbols[char] ?? _styledLetters[char] ?? char)
    .fold('', _join);

String _join(String left, String right) {
  if (_command.hasMatch(left) && _startsLikeAWord.hasMatch(right)) {
    return '$left $right';
  }
  // TeX refuses a prime after a superscript
  if (left.endsWith('}') && right.startsWith("'")) return '$left{}$right';
  return left + right;
}

String _row(Iterable<dom.Node> content) {
  final List<dom.Node> nodes = _contentOf(content).toList();
  String tex = '';
  for (int i = 0; i < nodes.length; i++) {
    final dom.Node node = nodes[i];
    final String opening = _operatorOf(node);
    if (_openings.containsKey(opening) || _bars.containsKey(opening)) {
      final int end = _closingOf(nodes, i);
      if (end != -1) {
        final List<dom.Node> inside = nodes.sublist(i + 1, end);
        if (_isStretchy(node) && inside.any(_isTall)) {
          tex = _join(tex, _fenced(opening, inside, _operatorOf(nodes[end])));
          i = end;
          continue;
        }
      } else if (opening == '{' && i + 1 < nodes.length) {
        final dom.Node next = _unwrap(nodes[i + 1]);
        if (next is dom.Element && next.localName == 'mtable') {
          tex = _join(tex, _table(next, 'cases'));
          i++;
          continue;
        }
      }
    }
    tex = _join(tex, _tex(node));
  }
  return tex;
}

String _tex(dom.Node node) {
  if (node is! dom.Element) {
    return _symbolsOf(_trim(node.text ?? ''));
  }
  final List<dom.Element> children = node.children;
  return switch (node.localName) {
    'mi' || 'mn' || 'mo' when children.isEmpty => _token(node),
    'mtext' => _text(_trim(node.text)),
    'ms' => _text('"${_trim(node.text)}"'),
    'mspace' => _space(node),
    'msup' when children.length == 2 =>
      _scripts(_tex(children[0]), sup: _tex(children[1])),
    'msub' when children.length == 2 =>
      _scripts(_tex(children[0]), sub: _tex(children[1])),
    'msubsup' when children.length == 3 => _scripts(
        _tex(children[0]),
        sub: _tex(children[1]),
        sup: _tex(children[2]),
      ),
    'munder' when children.length == 2 =>
      _withLimits(children[0], under: children[1]),
    'mover' when children.length == 2 =>
      _withLimits(children[0], over: children[1]),
    'munderover' when children.length == 3 =>
      _withLimits(children[0], under: children[1], over: children[2]),
    'mmultiscripts' when children.isNotEmpty => _multiscripts(children),
    'mfrac' when children.length == 2 => _fraction(node),
    'msqrt' => '\\sqrt{${_row(node.nodes)}}',
    'mroot' when children.length == 2 =>
      '\\sqrt[{${_tex(children[1])}}]{${_tex(children[0])}}',
    'mfenced' => _mfenced(node),
    'mtable' => _table(node, 'matrix'),
    'mphantom' => '\\phantom{${_row(node.nodes)}}',
    'semantics' || 'maction' when children.isNotEmpty => _tex(children.first),
    'annotation' || 'annotation-xml' || 'none' || 'mprescripts' => '',
    _ => _row(node.nodes),
  };
}

String _token(dom.Element token) {
  final String text = _trim(token.text);
  if (_functions.contains(text)) return '\\$text';

  String tex = _symbolsOf(text);
  // Otherwise TeX adds a space after the comma of `1,000`
  if (token.localName == 'mn') tex = tex.replaceAll(',', '{,}');

  final String? variant = token.attributes['mathvariant'];
  final String? font =
      _fonts[variant] ?? (text.length > 1 ? _fonts['normal'] : null);
  final RegExp styled =
      font == _fonts['normal'] ? _asciiLetter : _letterOrDigit;
  return font != null && styled.hasMatch(text) ? '\\$font{$tex}' : tex;
}

String _text(String text) {
  final List<String> characters = text.runes.map(String.fromCharCode).toList();
  if (characters.every(_styledLetters.containsKey)) return _symbolsOf(text);
  return '\\text{${characters.map((char) => _textSymbols[char] ?? char).join()}}';
}

String _space(dom.Element space) {
  final String width = space.attributes['width']?.trim() ?? '';
  return _length.hasMatch(width) ? '\\hspace{$width}' : '';
}

String _group(String tex) => _atom.hasMatch(tex) ? tex : '{$tex}';

String _scripts(String base, {String sub = '', String sup = ''}) => [
      _group(base),
      if (sub.isNotEmpty) '_{$sub}',
      if (_primes.hasMatch(sup)) sup else if (sup.isNotEmpty) '^{$sup}',
    ].join();

String _withLimits(dom.Element element,
    {dom.Element? under, dom.Element? over}) {
  final String base = _tex(element);
  final bool areScripts = _takesLimits(element, base);
  String tex = base;
  if (under != null) {
    tex = _accented(tex, under, _accentsUnder) ??
        (areScripts
            ? '${tex}_{${_tex(under)}}'
            : '\\underset{${_tex(under)}}{$tex}');
  }
  if (over != null) {
    tex = _accented(tex, over, _accentsOver) ??
        (areScripts
            ? '$tex^{${_tex(over)}}'
            : '\\overset{${_tex(over)}}{$tex}');
  }
  return tex;
}

/// Whether the limits of [element] are its scripts: `\sum_{i}`, not
/// `\underset{i}{\sum}`.
bool _takesLimits(dom.Element element, String tex) {
  if (_largeOperator.hasMatch(tex)) return true;
  final dom.Node only = _unwrap(element);
  return only is dom.Element &&
      const {'munder', 'mover'}.contains(only.localName) &&
      only.children.length == 2 &&
      const {'⏞', '⏟'}.contains(_operatorOf(only.children[1]));
}

/// Returns null if [accent] is not one of [accents].
String? _accented(
  String base,
  dom.Element accent,
  Map<(String, String), String> accents,
) {
  final String character = _operatorOf(accent);
  if (character.length != 1) return null;
  for (final MapEntry(key: (narrow, wide), value: characters)
      in accents.entries) {
    if (!characters.contains(character)) continue;
    return '\\${_single.hasMatch(base) ? narrow : wide}{$base}';
  }
  return null;
}

String _multiscripts(List<dom.Element> children) {
  bool isSeparator(dom.Element element) => element.localName == 'mprescripts';
  final Iterable<dom.Element> scripts = children.skip(1);
  final List<dom.Element> after =
      scripts.takeWhile((element) => !isSeparator(element)).toList();
  final List<dom.Element> before = scripts.skip(after.length + 1).toList();
  return [
    if (before.isNotEmpty) _withPairs('', before),
    _withPairs(_tex(children.first), after),
  ].fold('', _join);
}

/// Adds [scripts] to [base], a subscript then a superscript each time.
String _withPairs(String base, List<dom.Element> scripts) {
  String tex = scripts.isEmpty ? base : '';
  for (int i = 0; i < scripts.length; i += 2) {
    // TeX takes one script of each kind, the other ones go on an empty base
    tex += _scripts(
      i == 0 ? base : '',
      sub: _tex(scripts[i]),
      sup: i + 1 < scripts.length ? _tex(scripts[i + 1]) : '',
    );
  }
  return tex;
}

String _fraction(dom.Element fraction) {
  final String command =
      _hasNoLine(fraction) ? r'\genfrac{}{}{0pt}{}' : r'\frac';
  final [top, bottom] = fraction.children.map(_tex).toList();
  return '$command{$top}{$bottom}';
}

bool _hasNoLine(dom.Element fraction) {
  final String thickness = fraction.attributes['linethickness']?.trim() ?? '';
  return thickness.isNotEmpty && _zero.hasMatch(thickness);
}

String _table(dom.Element table, String environment) {
  final String rows = table.children
      .map((row) {
        final bool hasCells =
            row.localName == 'mtr' || row.localName == 'mlabeledtr';
        return (hasCells ? row.children : [row]).map(_tex).join(' & ');
      })
      // TeX would read a `[` as the height of the row
      .map((row) => row.startsWith('[') ? '{}$row' : row)
      .join(r' \\ ');
  return '\\begin{$environment}$rows\\end{$environment}';
}

String _mfenced(dom.Element fenced) {
  final String opening = _trim(fenced.attributes['open'] ?? '(');
  final String closing = _trim(fenced.attributes['close'] ?? ')');
  final List<String> separators = _trim(fenced.attributes['separators'] ?? ',')
      .replaceAll(' ', '')
      .runes
      .map((rune) => _symbolsOf(String.fromCharCode(rune)))
      .toList();

  String inside = '';
  for (final (i, child) in fenced.children.indexed) {
    if (i > 0 && separators.isNotEmpty) {
      inside =
          _join(inside, separators.elementAtOrNull(i - 1) ?? separators.last);
    }
    inside = _join(inside, _tex(child));
  }
  return _delimited(opening, inside, closing);
}

/// Converts [inside] and the delimiters around it, which are as tall as it.
String _fenced(String opening, List<dom.Node> inside, String closing) {
  final dom.Node only = _unwrap(inside.first);
  final bool isBinomial = inside.length == 1 &&
      only is dom.Element &&
      only.localName == 'mfrac' &&
      only.children.length == 2 &&
      _hasNoLine(only);
  if (isBinomial && opening == '(' && closing == ')') {
    final [top, bottom] = only.children.map(_tex).toList();
    return '\\binom{$top}{$bottom}';
  }
  return _delimited(opening, _row(inside), closing);
}

String _delimited(String opening, String inside, String closing) {
  final String? left = _delimiterOf(opening);
  final String? right = _delimiterOf(closing);
  if (left == null || right == null) {
    return [_symbolsOf(opening), inside, _symbolsOf(closing)].fold('', _join);
  }
  if (left == '.' && right == '.') return inside;
  return '\\left$left$inside\\right$right';
}

String? _delimiterOf(String text) =>
    text.isEmpty ? '.' : _openings[text] ?? _closings[text] ?? _bars[text];

/// The index of the delimiter that closes the one at [start], or -1.
int _closingOf(List<dom.Node> nodes, int start) {
  final String opening = _operatorOf(nodes[start]);
  if (_bars.containsKey(opening)) {
    return nodes.indexWhere((node) => _operatorOf(node) == opening, start + 1);
  }
  int depth = 0;
  for (int i = start; i < nodes.length; i++) {
    final String operator = _operatorOf(nodes[i]);
    if (_openings.containsKey(operator)) depth++;
    if (_closings.containsKey(operator)) depth--;
    if (depth == 0) return i;
  }
  return -1;
}

bool _isStretchy(dom.Node node) {
  final dom.Node operator = _unwrap(node);
  return operator is dom.Element && operator.attributes['stretchy'] != 'false';
}

bool _isTall(dom.Node node) =>
    node is dom.Element &&
    (_tallTags.contains(node.localName) || node.children.any(_isTall));

/// The text of [node] if it is only an operator, or an empty text.
String _operatorOf(dom.Node node) {
  final dom.Node only = _unwrap(node);
  return only is dom.Element && only.localName == 'mo' && only.children.isEmpty
      ? _trim(only.text)
      : '';
}

/// The only element inside [node], however many groups are around it.
///
/// KaTeX also uses `<mi>` and `<mo>` as groups.
dom.Node _unwrap(dom.Node node) {
  if (node is! dom.Element || node.children.length != 1) return node;
  if (!const {'mi', 'mo', 'mpadded', 'mrow', 'mstyle'}
      .contains(node.localName)) {
    return node;
  }
  return _contentOf(node.nodes).length == 1
      ? _unwrap(node.children.single)
      : node;
}
