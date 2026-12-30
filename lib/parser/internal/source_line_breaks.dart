import 'package:flutter_quill_delta_from_html/parser/custom_html_part.dart';
import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/block_tags.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/mathml.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:html/dom.dart' as dom;

final RegExp _whitespace = RegExp(r'[ \t\n\r\f]+');

String _replaceLineBreaks(String text, String replacement) =>
    text.replaceAllMapped(_whitespace, (match) {
      final String spaces = match[0]!;
      return spaces.contains('\n') ? replacement : spaces;
    });

/// Removes the line breaks of the attributes that are converted.
void joinAttributeLines(dom.Document document) {
  const replacements = {'src': '', 'href': '', 'style': ' '};
  for (final element in document.querySelectorAll('*')) {
    replacements.forEach((name, replacement) {
      final String? value = element.attributes[name];
      if (value != null && value.contains('\n')) {
        element.attributes[name] = _replaceLineBreaks(value, replacement);
      }
    });
  }
}

enum _Position { blockEdge, afterBreakLine, afterSpace, afterContent }

/// Collapses the line breaks of the HTML source, like browsers do.
///
/// Inside a line of text, a line break and the whitespace around it are a single
/// space. `<pre>` is kept as is.
///
/// Spaces without a line break are kept, even repeated ones, since
/// `vsc_quill_delta_to_html` exports the ones of the text without encoding them.
class SourceLineBreaksCollapser {
  SourceLineBreaksCollapser({
    required this.customBlocks,
    required this.isBlock,
  });

  final List<CustomHtmlPart> customBlocks;

  /// Whether the converter starts a new line before a child of `<body>`.
  final bool Function(dom.Node? node) isBlock;

  _Position _position = _Position.blockEdge;

  /// A line break that is a space only if the line goes on after it.
  ({dom.Text node, bool needsSpace})? _pending;

  final Set<dom.Node> _parentsToClean = {};

  void collapse(dom.Document document) {
    _visitChildren(document);
    // An empty text node would hide the next block from the converter
    for (final parent in _parentsToClean) {
      parent.nodes.removeWhere((node) => node is dom.Text && node.data.isEmpty);
    }
  }

  void _visitChildren(dom.Node parent) {
    final bool isBody = parent is dom.Element && parent.localName == 'body';
    final List<dom.Node> nodes = parent.nodes;
    for (int i = 0; i < nodes.length; i++) {
      final dom.Node node = nodes[i];
      if (node is dom.Element) {
        _visitElement(node);
      } else if (node is dom.Text) {
        final bool isLast = i + 1 == nodes.length;
        if (isBody && _isBlank(node) && (isLast || isBlock(nodes[i + 1]))) {
          _clear(node);
        } else {
          _visitText(node);
        }
      }
    }
  }

  void _visitElement(dom.Element element) {
    if (const {'script', 'style'}.contains(element.localName)) return;

    if (element.isBreakLine) {
      _pending = null;
      _position = _Position.afterBreakLine;
    } else if (blockTags.contains(element.localName) ||
        element.isCodeBlock ||
        isQuillVideo(element)) {
      _endBlock();
      if (element.localName != 'pre') _visitChildren(element);
      _endBlock();
    } else if (element.isImg ||
        element.isVideo ||
        customBlocks.any((block) => block.matches(element))) {
      _continueLine();
      _endBlock();
      _visitChildren(element);
      _endBlock();
      _position = _Position.afterContent;
    } else if (formulaOf(element) != null) {
      _continueLine();
    } else if (!isFormulaDrawing(element)) {
      _visitChildren(element);
    }
  }

  void _visitText(dom.Text node) {
    final String text = node.data;
    if (text.isEmpty) return;

    final List<Match> breaks = _whitespace
        .allMatches(text)
        .where((match) => match[0]!.contains('\n'))
        .toList();

    if (breaks.isNotEmpty && _isBlank(node)) {
      if (_position != _Position.blockEdge) {
        _pending ??= (
          node: node,
          needsSpace: _position == _Position.afterContent,
        );
      }
      _clear(node);
      return;
    }

    final Match? leading = breaks.where((e) => e.start == 0).firstOrNull;
    final Match? trailing =
        breaks.where((e) => e.end == text.length).firstOrNull;
    final bool needsSpace = _position == _Position.afterContent &&
        leading != null &&
        _pending == null;
    final String content = _replaceLineBreaks(
      text.substring(leading?.end ?? 0, trailing?.start ?? text.length),
      ' ',
    );

    _continueLine(
        withSpace: leading != null || !content.startsWith(_whitespace));
    node.data = needsSpace ? ' $content' : content;
    if (trailing != null) {
      _pending = (node: node, needsSpace: true);
    } else if (_whitespace.hasMatch(content[content.length - 1])) {
      _position = _Position.afterSpace;
    }
  }

  void _continueLine({bool withSpace = true}) {
    if (_pending case final pending? when pending.needsSpace && withSpace) {
      pending.node.appendData(' ');
    }
    _pending = null;
    _position = _Position.afterContent;
  }

  void _endBlock() {
    _pending = null;
    _position = _Position.blockEdge;
  }

  void _clear(dom.Text node) {
    node.data = '';
    _parentsToClean.add(node.parentNode!);
  }

  bool _isBlank(dom.Text node) => node.data.replaceAll(_whitespace, '').isEmpty;
}
