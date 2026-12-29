import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_quill_delta_from_html/parser/custom_html_part.dart';
import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/html_to_operation.dart';
import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/typedef/typedefs.dart';
import 'package:html/dom.dart' as dom;
import 'package:flutter_quill_delta_from_html/parser/node_processor.dart';

// Unlike `trim`, they keep non-breaking spaces
final RegExp _leadingWhitespace = RegExp(r'^[ \t\n\r\f]+');
final RegExp _trailingWhitespace = RegExp(r'[ \t\n\r\f]+$');
final RegExp _sourceIndentation = RegExp(r'\n[ \t]+');
final RegExp _onlySpaces = RegExp(r'^[ \t]+$');

typedef _Cell = ({List<Operation> content, Operation? lineEnd});

/// Default implementation of `HtmlOperations` for converting common HTML to Delta operations.
///
/// This class provides default implementations for converting common HTML elements
/// like paragraphs, headers, lists, links, images, videos, code blocks, and blockquotes
/// into Delta operations.
class DefaultHtmlToOperations extends HtmlOperations {
  final CSSVarible? onDetectLineheightCssVariable;

  DefaultHtmlToOperations(
    this.onDetectLineheightCssVariable,
  );

  @override
  List<Operation> paragraphToOp(dom.Element element) {
    final Delta delta = Delta();
    final attributes = element.attributes;
    Map<String, dynamic> inlineAttributes = {};
    Map<String, dynamic> blockAttributes = {};
    // Process the style attribute
    if (attributes.containsKey('style') ||
        attributes.containsKey('align') ||
        attributes.containsKey('dir')) {
      final String style = attributes['style'] ?? '';
      final String? styles2 = attributes['align'];
      final String? styles3 = attributes['dir'];
      final styleAttributes = parseStyleAttribute(
        element.localName!,
        style,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      final alignAttribute = parseStyleAttribute(
        element.localName!,
        styles2 ?? '',
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      final dirAttribute = parseStyleAttribute(
        element.localName!,
        styles3 ?? '',
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      styleAttributes.addAll({...alignAttribute, ...dirAttribute});
      if (styleAttributes.containsKey('align') ||
          styleAttributes.containsKey('direction') ||
          styleAttributes.containsKey('indent') ||
          styleAttributes.containsKey('line-height')) {
        blockAttributes['align'] = styleAttributes['align'];
        blockAttributes['direction'] = styleAttributes['direction'];
        blockAttributes['indent'] = styleAttributes['indent'];
        blockAttributes['line-height'] = styleAttributes['line-height'];
        styleAttributes.remove('align');
        styleAttributes.remove('direction');
        styleAttributes.remove('indent');
        styleAttributes.remove('line-height');
      }
      inlineAttributes.addAll(styleAttributes);
    }
    final nodes = element.nodes;
    //this store into all nodes into a paragraph, and
    //ensure getting all attributes or tags into a paragraph
    for (final node in nodes) {
      processNode(
        node,
        inlineAttributes,
        delta,
        addSpanAttrs: true,
        customBlocks: customBlocks,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }
    if (blockAttributes.isNotEmpty) {
      blockAttributes.removeWhere((key, value) => value == null);
      return _formatLines(delta, blockAttributes);
    }

    return delta.toList();
  }

  @override
  List<Operation> spanToOp(dom.Element element) {
    final Delta delta = Delta();
    final attributes = element.attributes;
    Map<String, dynamic> inlineAttributes = {};
    // Process the style attribute
    if (attributes.containsKey('style')) {
      final String? style = attributes['style'];
      final styleAttributes = parseStyleAttribute(
        element.localName!,
        style ?? '',
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      styleAttributes.remove('align');
      styleAttributes.remove('direction');
      styleAttributes.remove('indent');
      inlineAttributes.addAll(styleAttributes);
    }
    final nodes = element.nodes;
    //this store into all nodes into a paragraph, and
    //ensure getting all attributes or tags into a paragraph
    for (final node in nodes) {
      processNode(
        node,
        inlineAttributes,
        delta,
        addSpanAttrs: true,
        customBlocks: customBlocks,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }

    return delta.toList();
  }

  @override
  List<Operation> linkToOp(dom.Element element) {
    final Delta delta = Delta();
    final Map<String, dynamic> attributes = parseStyleAttribute(
      element.localName!,
      element.getSafeAttribute('style'),
      onDetectLineheightCssVariable: onDetectLineheightCssVariable,
    );
    attributes.remove('align');
    attributes.remove('direction');
    attributes.remove('indent');

    if (element.attributes.containsKey('href')) {
      attributes['link'] = element.attributes['href'];
    }

    final nodes = element.nodes;
    for (final node in nodes) {
      processNode(
        node,
        attributes,
        delta,
        addSpanAttrs: true,
        customBlocks: customBlocks,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }

    return delta.toList();
  }

  @override
  List<Operation> headerToOp(dom.Element element) {
    final Delta delta = Delta();
    Map<String, dynamic> attributes = {};
    Map<String, dynamic> blockAttributes = {};

    if (element.attributes.containsKey('style') ||
        element.attributes.containsKey('align') ||
        element.attributes.containsKey('dir')) {
      final String style = element.getSafeAttribute('style');
      final String styles2 = element.getSafeAttribute('align');
      final String styles3 = element.getSafeAttribute('dir');
      final styleAttributes = parseStyleAttribute(
        element.localName!,
        style,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      final alignAttribute = parseStyleAttribute(
        element.localName!,
        styles2,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      final dirAttribute = parseStyleAttribute(
        element.localName!,
        styles3,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      styleAttributes.addAll({...alignAttribute, ...dirAttribute});
      if (styleAttributes.containsKey('align') ||
          styleAttributes.containsKey('direction') ||
          styleAttributes.containsKey('indent') ||
          styleAttributes.containsKey('line-height')) {
        blockAttributes['align'] = styleAttributes['align'];
        blockAttributes['direction'] = styleAttributes['direction'];
        blockAttributes['indent'] = styleAttributes['indent'];
        blockAttributes['line-height'] = styleAttributes['line-height'];
        styleAttributes.remove('align');
        styleAttributes.remove('direction');
        styleAttributes.remove('indent');
        styleAttributes.remove('line-height');
      }
      attributes.addAll(styleAttributes);
    }

    final headerLevel = element.localName ?? 'h1';
    blockAttributes['header'] = int.parse(headerLevel.substring(1));

    final nodes = element.nodes;
    for (final node in nodes) {
      processNode(
        node,
        attributes,
        delta,
        addSpanAttrs: true,
        customBlocks: customBlocks,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }
    blockAttributes.removeWhere((key, value) => value == null);
    return _formatLines(delta, blockAttributes);
  }

  @override
  List<Operation> divToOp(dom.Element element) {
    final Delta delta = Delta();
    Map<String, dynamic> attributes = {};

    if (element.attributes.containsKey('style')) {
      final String style = element.attributes['style']!;
      final styleAttributes = parseStyleAttribute(
        element.localName!,
        style,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
      attributes.addAll(styleAttributes);
    }
    for (final node in element.nodes) {
      if (node.nodeType == dom.Node.TEXT_NODE) {
        delta.insert(node.text);
      } else if (node is dom.Element) {
        final customOps = _customBlockToOp(node);
        final ops = customOps ?? resolveCurrentElement(node);
        for (final op in ops) {
          delta.insert(op.data, op.attributes);
        }
        final bool needsNewLine = customOps == null
            ? node.isParagraph
            : (node.isParagraph || node.isBlock) &&
                customOps.isNotEmpty &&
                !customOps.last.data.toString().endsWith('\n');
        if (needsNewLine) {
          delta.insert('\n');
        }
      }
    }

    return delta.toList();
  }

  /// Converts [element] with the first of the [customBlocks] that matches it.
  ///
  /// Returns null if none of them does.
  List<Operation>? _customBlockToOp(dom.Element element) =>
      _customBlockFor(element)?.convert(element);

  CustomHtmlPart? _customBlockFor(dom.Element element) =>
      customBlocks?.where((block) => block.matches(element)).firstOrNull;

  /// Returns `checked` or `unchecked`, or `null` if [item] is not a task.
  String? _checkState(dom.Element item) {
    final dom.Element? checkbox = _findCheckbox(item);
    if (checkbox != null) {
      return checkbox.attributes.containsKey('checked')
          ? 'checked'
          : 'unchecked';
    }
    return parseStyleAttribute(
      item.localName!,
      item.getSafeAttribute('data-checked'),
    )['list'];
  }

  /// Finds the first checkbox in [element], ignoring the ones of nested lists.
  dom.Element? _findCheckbox(dom.Element element) {
    for (final child in element.children) {
      if (const {'ul', 'ol', 'li'}.contains(child.localName)) continue;
      if (child.localName == 'input' &&
          child.attributes['type'] == 'checkbox') {
        return child;
      }
      final dom.Element? checkbox = _findCheckbox(child);
      if (checkbox != null) return checkbox;
    }
    return null;
  }

  @override
  List<Operation> listToOp(dom.Element element, [int indentLevel = 0]) {
    final Delta delta = Delta();
    final tagName = element.localName ?? 'ul';
    // `isList` is also true for any element that contains a checkbox
    if (!const {'ul', 'ol', 'li'}.contains(tagName)) return [];

    final Map<String, dynamic> attributes = {};
    final List<dom.Node> nodes = tagName == 'li' ? [element] : element.nodes;
    final String listType = tagName == 'ol' ? 'ordered' : 'bullet';
    bool ignoreBlockAttributesInsertion = false;
    for (final item in nodes) {
      if (item is! dom.Element || item.localName != 'li') {
        _insertNonItem(item, delta, indentLevel);
        continue;
      }
      _startNewLine(delta);
      ignoreBlockAttributesInsertion = false;
      attributes['list'] = _checkState(item) ?? listType;
      // force always the max level indentation to be five
      if (indentLevel > 5) indentLevel = 5;
      if (indentLevel > 0) attributes['indent'] = indentLevel;

      bool hasCodeLine = false;
      void endLine() {
        if (ignoreBlockAttributesInsertion ||
            hasCodeLine && _isAtLineStart(delta)) {
          return _startNewLine(delta);
        }
        ignoreBlockAttributesInsertion = true;
        delta.insert('\n', attributes);
      }

      // The first line break of the content ends the line of the item
      void insert(Object? data, [Map<String, dynamic>? format]) {
        final int end = data is String ? data.indexOf('\n') : -1;
        // The marker would split a code block
        final bool isCode = format?.containsKey('code-block') ?? false;
        if (end != -1 && isCode) hasCodeLine = true;
        if (end == -1 || isCode || ignoreBlockAttributesInsertion) {
          return delta.insert(data, format);
        }
        final String text = data as String;
        final lineFormat = {...?format}..remove('indent');
        ignoreBlockAttributesInsertion = true;
        delta.insert(text.substring(0, end), format);
        delta.insert('\n', {...attributes, ...lineFormat});
        delta.insert(text.substring(end + 1), format);
      }

      bool isAfterBlock = false;
      for (final node in _contentOf(item)) {
        if (node.nodeType == dom.Node.TEXT_NODE) {
          final String text = node.text!.replaceAll(_sourceIndentation, '\n');
          if (isAfterBlock) {
            if (text.trim().isEmpty) continue;
            if (!_isAtLineStart(delta)) endLine();
          }
          final bool isAtLineStart = _isAtLineStart(delta);
          if (ignoreBlockAttributesInsertion &&
              isAtLineStart &&
              _onlySpaces.hasMatch(text)) {
            continue;
          }
          // Line breaks of the HTML source before the text do not end its line
          final int start =
              isAtLineStart ? text.length - text.trimLeft().length : 0;
          delta.insert(text.substring(0, start));
          insert(text.substring(start));
          isAfterBlock = false;
        } else if (node.nodeType == dom.Node.ELEMENT_NODE) {
          final element = node as dom.Element;
          List<Operation> ops = [];
          // `isList` is also true for any element that contains a checkbox
          final bool hasList = element.isList &&
              (const {'ul', 'ol', 'li'}.contains(element.localName) ||
                  element.querySelector('ul, ol, li') != null);
          // if found, a element list, into another list, then this is a nested and must insert first the block attributes
          // to separate the current element from the nested list elements
          if (hasList) endLine();
          ops.addAll(
            _customBlockToOp(element) ??
                resolveCurrentElement(element, indentLevel + 1),
          );
          final bool isBlock = _hasItsOwnLine(element);
          if (ops.isNotEmpty) {
            if ((isAfterBlock || isBlock) && !_isAtLineStart(delta)) endLine();
            isAfterBlock = false;
          }
          for (final op in ops) {
            insert(op.data, op.attributes);
          }
          if (isBlock) isAfterBlock = true;
        }
      }
      endLine();
    }
    _startNewLine(delta);

    return delta.toList();
  }

  /// Converts a child of a list that is not an item, such as text or another list.
  void _insertNonItem(dom.Node node, Delta delta, int indentLevel) {
    final List<Operation> ops = switch (node) {
      dom.Text() => [Operation.insert(node.text)],
      dom.Element() =>
        _customBlockToOp(node) ?? resolveCurrentElement(node, indentLevel + 1),
      _ => [],
    };
    if (_isAtLineStart(delta) && ops.every(_isSpacing)) return;

    final bool isBlock = node is dom.Element && node.isBlock;
    if (isBlock) _startNewLine(delta);
    for (final op in ops) {
      delta.insert(op.data, op.attributes);
    }
    if (isBlock) _startNewLine(delta);
  }

  /// The nodes of [element], with the content of each container in its place.
  Iterable<dom.Node> _contentOf(dom.Element element) sync* {
    for (final node in element.nodes) {
      if (node is dom.Element &&
          (node.isDivBlock || node.isContainer) &&
          _customBlockFor(node) == null) {
        yield* _contentOf(node);
      } else {
        yield node;
      }
    }
  }

  /// Unlike `isBlock`, ignores the lists, which end the line of the item themselves.
  bool _hasItsOwnLine(dom.Element element) =>
      element.isParagraph ||
      element.isHeader ||
      element.isBlockquote ||
      element.isCodeBlock ||
      element.isTable;

  void _startNewLine(Delta delta) {
    if (!_isAtLineStart(delta)) delta.insert('\n');
  }

  /// Whether the last line of [delta] is empty or blank.
  bool _isAtLineStart(Delta delta) {
    for (final op in delta.toList().reversed) {
      final Object? data = op.data;
      if (data is! String) return false;
      if (data.split('\n').last.trim().isNotEmpty) return false;
      if (data.contains('\n')) return true;
    }
    return true;
  }

  bool _isSpacing(Operation op) {
    final Object? data = op.data;
    return op.attributes == null && data is String && data.trim().isEmpty;
  }

  @override
  List<Operation> imgToOp(dom.Element element) {
    final String src = element.getSafeAttribute('src');
    final String styles = element.getSafeAttribute('style');
    final attributes = parseImageStyleAttribute(
      styles,
      element.getSafeAttribute('align'),
    );
    if (src.isNotEmpty) {
      return [
        Operation.insert(
          {'image': src},
          styles.isEmpty
              ? null
              : {
                  'style': attributes.entries
                      .map((entry) => '${entry.key}:${entry.value}')
                      .toList()
                      .join(';'),
                },
        )
      ];
    }
    return [];
  }

  @override
  List<Operation> videoToOp(dom.Element element) {
    final String? src = element.getAttribute('src');
    final String? sourceSrc = element.nodes
        .where((node) => node.nodeType == dom.Node.ELEMENT_NODE)
        .firstOrNull
        ?.attributes['src'];
    if (src != null && src.isNotEmpty ||
        sourceSrc != null && sourceSrc.isNotEmpty) {
      return [
        Operation.insert({'video': src ?? sourceSrc})
      ];
    }
    return [];
  }

  @override
  List<Operation> blockquoteToOp(dom.Element element) {
    final Delta delta = Delta();
    Map<String, dynamic> blockAttributes = {'blockquote': true};

    for (final node in element.nodes) {
      processNode(
        node,
        {},
        delta,
        addSpanAttrs: true,
        customBlocks: customBlocks,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }

    return _formatLines(delta, blockAttributes);
  }

  /// Sets [attributes] on every line of [content], and ends the last one.
  List<Operation> _formatLines(Delta content, Map<String, dynamic> attributes) {
    final Delta delta = Delta();
    for (final op in content.toList()) {
      final Object? data = op.data;
      if (data is! String) {
        delta.insert(data, op.attributes);
        continue;
      }
      // Only custom blocks give a format to a line break on its own
      final bool isLineEnd = data.replaceAll('\n', '').isEmpty;
      final lineAttributes = {...attributes, if (isLineEnd) ...?op.attributes};
      final List<String> lines = data.split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (i > 0) delta.insert('\n', lineAttributes);
        delta.insert(lines[i], op.attributes);
      }
    }
    // Like in browsers, a line break at the very end does not add a line
    final Object? lastData = content.isEmpty ? null : content.last.data;
    if (lastData is! String || !lastData.endsWith('\n')) {
      delta.insert('\n', attributes);
    }

    return delta.toList();
  }

  @override
  List<Operation> codeblockToOp(dom.Element element) {
    final Delta content = Delta();
    Map<String, dynamic> blockAttributes = {'code-block': true};

    for (final node in element.nodes) {
      processNode(
        node,
        {},
        content,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );
    }

    final Delta delta = Delta();
    for (final op in content.toList()) {
      final Object? data = op.data;
      if (data is! String) {
        delta.insert(data, op.attributes);
        continue;
      }
      final List<String> lines = data.split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (i > 0) delta.insert('\n', blockAttributes);
        delta.insert(lines[i], op.attributes);
      }
    }
    // Like in browsers, a line break at the very end does not add a line
    final Object? lastData = content.isEmpty ? null : content.last.data;
    if (lastData is! String || !lastData.endsWith('\n')) {
      delta.insert('\n', blockAttributes);
    }

    return delta.toList();
  }

  @override
  List<Operation> brToOp(dom.Element element) {
    return [Operation.insert('\n')];
  }

  @override
  List<Operation> tableToOp(
    dom.Element element, [
    bool transformTableAsEmbed = false,
  ]) {
    final Map<String, dynamic> table = <String, dynamic>{
      'headers': <String, dynamic>{},
      'rows': <String, dynamic>{},
    };
    final dom.Element? tBody = element.children.firstOrNull;
    if (transformTableAsEmbed) {
      int rowIndex = 0;
      for (final dom.Node node in (tBody ?? element).nodes) {
        final List<Operation> ops = <Operation>[];
        final bool isHeaderRow = node is dom.Element &&
            node.localName == 'tr' &&
            node.children.isNotEmpty &&
            node.children.firstOrNull?.localName == 'th';
        if (isHeaderRow) {
          int index = 0;
          final Map<String, dynamic> header = <String, dynamic>{};
          for (final dom.Element hNode in node.children) {
            if (hNode.text.isNotEmpty) {
              header['$index'] = hNode.text;
              index++;
            }
          }
          if (header.isNotEmpty) {
            table['headers'] = <String, dynamic>{
              ...header,
            };
          }
          continue;
        }
        if (node is! dom.Element && node.text != null) {
          ops.add(Operation.insert(node.text!));
          table['rows']['$rowIndex'] = <String>[
            ...ops.map<String>((
              Operation e,
            ) =>
                e.data!.toString()),
          ];
          rowIndex++;
        } else {
          final dom.Element nodeEl = node as dom.Element;
          if (nodeEl.localName == 'tr') {
            for (final dom.Element cellNodes in nodeEl.children) {
              final List<Operation> cellOps = cellNodes.localName == 'td'
                  ? paragraphToOp(cellNodes)
                  : divToOp(cellNodes);
              if (table['rows']['$rowIndex'] != null) {
                table['rows']['$rowIndex'].addAll(
                  cellOps
                      .map<String>((
                        Operation e,
                      ) =>
                          e.data!.toString())
                      .toList(),
                );
                continue;
              }
              table['rows']['$rowIndex'] = <String>[
                ...cellOps.map<String>((
                  Operation e,
                ) =>
                    e.data!.toString()),
              ];
            }
            rowIndex++;
          }
        }
      }
      return <Operation>[
        Operation.insert(<String, Map<String, dynamic>>{
          'table': table,
        })
      ];
    }

    if (element.localName == 'tr') return _rowToOp(element);

    final Delta delta = Delta();
    for (final dom.Element child in element.children) {
      final List<Operation> ops = switch (child.localName) {
        'tr' || 'thead' || 'tbody' || 'tfoot' => tableToOp(child),
        _ => _cellToOp(child).content,
      };
      if (ops.isEmpty) continue;
      if (delta.isNotEmpty && !_endsWithNewLine(delta.last)) {
        delta.insert('\n');
      }
      for (final Operation op in ops) {
        delta.insert(op.data, op.attributes);
      }
    }

    return delta.toList();
  }

  /// Converts a `<tr>` to a single line, with a tab between its cells.
  List<Operation> _rowToOp(dom.Element row) {
    final List<_Cell> cells = row.children.map(_cellToOp).toList();
    if (cells.every((cell) => cell.content.isEmpty)) return <Operation>[];

    final Delta delta = Delta();
    for (int i = 0; i < cells.length; i++) {
      if (i > 0) delta.insert('\t');
      for (final Operation op in cells[i].content) {
        delta.insert(op.data, op.attributes);
      }
    }
    // The cells share one line, which can only have the format they agree on
    final Operation? lineEnd = cells.first.lineEnd;
    if (lineEnd != null && cells.every((cell) => cell.lineEnd == lineEnd)) {
      return _formatLines(delta, lineEnd.attributes!);
    }

    return delta.toList();
  }

  _Cell _cellToOp(dom.Element cell) {
    final List<Operation> ops =
        cell.localName == 'td' ? paragraphToOp(cell) : divToOp(cell);
    final Operation? last = ops.lastOrNull;
    final bool hasLineFormat = last != null &&
        last.attributes != null &&
        _isBlank(last) &&
        _endsWithNewLine(last);
    final Operation? lineEnd =
        hasLineFormat ? Operation.insert('\n', last.attributes) : null;
    return (
      content: [
        for (final Operation op in _trim(ops))
          Operation.insert('\n', op.attributes) == lineEnd
              ? Operation.insert(op.data)
              : op,
      ],
      lineEnd: lineEnd,
    );
  }

  /// Removes the whitespace around [ops], line breaks included.
  List<Operation> _trim(List<Operation> ops) {
    final int start = ops.indexWhere((op) => !_isBlank(op));
    if (start == -1) return <Operation>[];
    final int end = ops.lastIndexWhere((op) => !_isBlank(op)) + 1;
    final List<Operation> trimmed = ops.sublist(start, end);
    trimmed.first = _remove(_leadingWhitespace, trimmed.first);
    trimmed.last = _remove(_trailingWhitespace, trimmed.last);
    return trimmed;
  }

  Operation _remove(RegExp pattern, Operation op) {
    final Object? data = op.data;
    if (data is! String) return op;
    return Operation.insert(data.replaceFirst(pattern, ''), op.attributes);
  }

  bool _isBlank(Operation op) => _remove(_leadingWhitespace, op).data == '';

  bool _endsWithNewLine(Operation op) {
    final Object? data = op.data;
    return data is String && data.endsWith('\n');
  }
}
