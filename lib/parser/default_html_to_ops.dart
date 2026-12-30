import 'dart:math';

import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_quill_delta_from_html/parser/custom_html_part.dart';
import 'package:flutter_quill_delta_from_html/parser/extensions/node_ext.dart';
import 'package:flutter_quill_delta_from_html/parser/html_to_operation.dart';
import 'package:flutter_quill_delta_from_html/parser/html_utils.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/block_style.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/embed_attributes.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/element_style.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:flutter_quill_delta_from_html/parser/typedef/typedefs.dart';
import 'package:html/dom.dart' as dom;
import 'package:flutter_quill_delta_from_html/parser/node_processor.dart';

// Unlike `trim`, they keep non-breaking spaces
final RegExp _leadingWhitespace = RegExp(r'^[ \t\n\r\f]+');
final RegExp _trailingWhitespace = RegExp(r'[ \t\n\r\f]+$');
final RegExp _sourceIndentation = RegExp(r'\n[ \t]+');
final RegExp _onlySpaces = RegExp(r'^[ \t]+$');
final RegExp _quillIndent = RegExp(r'^ql-indent-([1-8])$');

typedef _Line = ({List<Operation> content, Map<String, dynamic> format});

/// The style is the one of the cell itself, without the ones of its blocks.
typedef _Cell = ({List<_Line> lines, BlockStyle style});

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
    if (_hasBlocks(element)) return _blocksToOp(element);
    final Delta delta = Delta();
    final BlockStyle style = _styleOf(element);
    //this store into all nodes into a paragraph, and
    //ensure getting all attributes or tags into a paragraph
    for (final node in element.nodes) {
      _insertInline(node, style, delta);
    }

    return style.line.isEmpty
        ? delta.toList()
        : _formatLines(delta, style.lineOf);
  }

  List<Operation> _inlineToOp(dom.Node node, BlockStyle style) {
    final Delta delta = Delta();
    _insertInline(node, style, delta);
    return delta.toList();
  }

  BlockStyle _styleOf(dom.Element element) => BlockStyle.of(
        element,
        onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      );

  /// Converts [node] as a part of a line of a block that has this [style].
  void _insertInline(dom.Node node, BlockStyle style, Delta delta) {
    processNode(
      node,
      style.text,
      delta,
      addSpanAttrs: true,
      customBlocks: customBlocks,
      onDetectLineheightCssVariable: onDetectLineheightCssVariable,
    );
  }

  @override
  List<Operation> spanToOp(dom.Element element) {
    final Delta delta = Delta();
    final Map<String, dynamic> inlineAttributes = parseStyleAttribute(
      element.localName!,
      styleOf(element),
      onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      elementFontSize: fontSizeOf(element),
    );
    inlineAttributes.remove('align');
    inlineAttributes.remove('direction');
    inlineAttributes.remove('indent');
    final List<dom.Node> nodes =
        formulaOf(element) == null ? element.nodes : [element];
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
      styleOf(element),
      onDetectLineheightCssVariable: onDetectLineheightCssVariable,
      elementFontSize: fontSizeOf(element),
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
    final String headerLevel = element.localName ?? 'h1';
    return _formattedBlockToOp(
      element,
      {'header': int.parse(headerLevel.substring(1))},
    );
  }

  /// Converts [element], and sets [attributes] on each of its lines.
  List<Operation> _formattedBlockToOp(
    dom.Element element,
    Map<String, dynamic> attributes,
  ) {
    if (_hasBlocks(element)) {
      final List<Operation> ops = _blocksToOp(element);
      if (ops.isNotEmpty) {
        return _formatLines(Delta.fromOperations(ops), (_) => attributes);
      }
    }

    final Delta delta = Delta();
    final BlockStyle style = _styleOf(element);
    for (final node in element.nodes) {
      _insertInline(node, style, delta);
    }
    return _formatLines(
      delta,
      (line) => {...style.lineOf(line), ...attributes},
    );
  }

  @override
  List<Operation> divToOp(dom.Element element) => _blocksToOp(element);

  bool _hasBlocks(dom.Element element) => element.children.any((child) =>
      _customBlockFor(child) == null ? _isBlock(child) : child.isBlock);

  /// Converts the content of [element], with each block inside on its own lines.
  List<Operation> _blocksToOp(dom.Element element) {
    final Delta delta = Delta();
    final BlockStyle style = _styleOf(element);
    final bool hasLineStyle = style.line.isNotEmpty;

    Delta line = Delta();
    bool isBlankLine = true;
    bool hasBlock = false;
    bool isAfterVideo = false;
    void insertLines(List<Operation> ops) {
      // A line break right after a video ends its line, like in the Delta of Quill
      final Object? start = ops.first.data;
      if (!isAfterVideo || start is! String || !start.startsWith('\n')) {
        _startNewLine(delta);
      }
      isAfterVideo = false;
      for (final op in ops) {
        delta.insert(op.data, op.attributes);
      }
    }

    void endLine() {
      List<Operation> ops = line.toList();
      if (hasLineStyle) {
        ops = isBlankLine ? [] : _formatLines(line, style.lineOf);
      } else if (hasBlock && ops.every(_isOnlySpaces)) {
        ops = [];
      }
      if (ops.isNotEmpty) insertLines(ops);
      line = Delta();
      isBlankLine = true;
    }

    for (final node in _contentOf(element, (e) => e.isInlineContainer)) {
      if (node == null) continue;
      final dom.Element parent = node.parent ?? element;
      final BlockStyle nodeStyle =
          identical(parent, element) ? style : _styleOf(parent);
      final customOps =
          node is dom.Element ? _customBlockToOp(node, nodeStyle) : null;
      final bool isBlock = node is dom.Element &&
          (customOps == null ? _isBlock(node) : node.isBlock);
      if (!isBlock) {
        for (final op in customOps ?? _inlineToOp(node, nodeStyle)) {
          line.insert(op.data, op.attributes);
          final bool isLineBreak =
              node is dom.Element && op.data.toString().contains('\n');
          if (isLineBreak || !_isBlank(op)) isBlankLine = false;
        }
        continue;
      }
      hasBlock = true;
      endLine();
      List<Operation> ops = customOps ?? resolveCurrentElement(node);
      if (customOps == null && ops.every(_isOnlySpaces)) {
        ops = [if (node.isParagraph) Operation.insert('\n')];
      }
      if (ops.isEmpty) continue;
      insertLines(ops);
      isAfterVideo = isQuillVideo(node);
      if (!_endsWithNewLine(ops.last) &&
          (customOps != null || node.isParagraph || hasLineStyle)) {
        delta.insert('\n');
      }
    }
    endLine();

    return delta.toList();
  }

  /// Whether [element] is converted on its own, instead of as a part of a line.
  bool _isBlock(dom.Element element) =>
      element.isDivBlock ||
      element.isContainer ||
      _hasItsOwnLine(element) ||
      const {'ul', 'ol', 'li'}.contains(element.localName);

  /// Converts [element] with the first of the [customBlocks] that matches it.
  ///
  /// Returns null if none of them does.
  List<Operation>? _customBlockToOp(dom.Element element, [BlockStyle? style]) {
    final Map<String, dynamic> attributes = {...?style?.text};
    return _customBlockFor(element)?.convert(
      element,
      currentAttributes: attributes.isEmpty ? null : attributes,
    );
  }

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
    return _dataCheckedOf(item);
  }

  /// The state in the `data-checked` of [element], which Quill 1 sets on the list.
  String? _dataCheckedOf(dom.Element element) => parseStyleAttribute(
        element.localName!,
        element.getSafeAttribute('data-checked'),
      )['list'];

  /// Finds the first checkbox in [element], ignoring the ones of nested lists.
  dom.Element? _findCheckbox(dom.Element element) {
    for (final child in element.children) {
      if (const {'ul', 'ol', 'li'}.contains(child.localName)) continue;
      if (child.localName == 'input' &&
          child.attributes['type']?.toLowerCase() == 'checkbox') {
        return child;
      }
      final dom.Element? checkbox = _findCheckbox(child);
      if (checkbox != null) return checkbox;
    }
    return null;
  }

  /// The type that Quill 2 gives to [item], whatever the tag of its list.
  String? _quillListType(dom.Element item) {
    final String? type = item.attributes['data-list'];
    return const {'ordered', 'bullet', 'checked', 'unchecked'}.contains(type)
        ? type
        : null;
  }

  /// The level that Quill gives to [item], as it does not nest its lists.
  int? _quillIndentOf(dom.Element item) {
    for (final name in item.classes) {
      final String? level = _quillIndent.firstMatch(name)?.group(1);
      if (level != null) return int.parse(level);
    }
    return null;
  }

  @override
  List<Operation> listToOp(dom.Element element, [int indentLevel = 0]) {
    final Delta delta = Delta();
    final tagName = element.localName ?? 'ul';
    final List<dom.Node> nodes = tagName == 'li' ? [element] : element.nodes;
    final String listType =
        _dataCheckedOf(element) ?? (tagName == 'ol' ? 'ordered' : 'bullet');
    bool ignoreBlockAttributesInsertion = false;
    for (final item in nodes) {
      if (item is! dom.Element || item.localName != 'li') {
        _insertNonItem(item, delta, indentLevel);
        continue;
      }
      _startNewLine(delta);
      ignoreBlockAttributesInsertion = false;
      // force always the max level indentation to be five
      final int level = min(_quillIndentOf(item) ?? indentLevel, 5);
      final String? ownType = _quillListType(item) ?? _checkState(item);
      final Map<String, dynamic> marker = {
        'list': ownType ?? listType,
        if (level > 0) 'indent': level,
      };
      BlockStyle style = _styleOf(item);

      // Otherwise it is only a level that the list skips
      bool isKeptIfEmpty = ownType != null;
      bool hasOtherLine = false;
      Map<String, dynamic> lineFormat() =>
          _withoutIndent(style.lineOf(_lastLineOf(delta)));
      void endLine() {
        if (ignoreBlockAttributesInsertion ||
            hasOtherLine && _isAtLineStart(delta)) {
          return _startNewLine(delta, lineFormat());
        }
        ignoreBlockAttributesInsertion = true;
        delta.insert('\n', {...lineFormat(), ...marker});
      }

      // The first line break of the content ends the line of the item
      void insert(Object? data, [Map<String, dynamic>? format]) {
        final int end = data is String ? data.indexOf('\n') : -1;
        // The marker would split a code block
        final bool isCode = format?.containsKey('code-block') ?? false;
        if (end != -1 && isCode) hasOtherLine = true;
        if (end == -1 || isCode || ignoreBlockAttributesInsertion) {
          return delta.insert(data, format);
        }
        final String text = data as String;
        // Otherwise it is the format of the text
        final bool isLineEnd = text.replaceAll('\n', '').isEmpty;
        ignoreBlockAttributesInsertion = true;
        delta.insert(text.substring(0, end), format);
        delta.insert('\n', {
          ...lineFormat(),
          ...marker,
          if (isLineEnd) ..._withoutIndent(format),
        });
        delta.insert(text.substring(end + 1), format);
      }

      bool isAfterBlock = false;
      for (final node in _contentOf(
        item,
        (element) => element.isDivBlock || element.isContainer,
      )) {
        if (node == null) {
          isAfterBlock = true;
        } else if (node.nodeType == dom.Node.TEXT_NODE) {
          final String text = node.text!.replaceAll(_sourceIndentation, '\n');
          if (isAfterBlock) {
            if (text.replaceFirst(_leadingWhitespace, '').isEmpty) continue;
            if (!_isAtLineStart(delta)) endLine();
          }
          final bool isAtLineStart = _isAtLineStart(delta);
          if (isAtLineStart && _onlySpaces.hasMatch(text)) continue;
          // Line breaks of the HTML source before the text do not end its line
          final int start =
              isAtLineStart ? text.length - text.trimLeft().length : 0;
          delta.insert(text.substring(0, start));
          if (text.trim().isNotEmpty) style = _styleOf(node.parent!);
          insert(
            text.substring(start),
            style.text.isEmpty ? null : style.text,
          );
          isAfterBlock = false;
        } else if (node.nodeType == dom.Node.ELEMENT_NODE) {
          final element = node as dom.Element;
          List<Operation> ops = [];
          final bool isNestedList = element.isList;
          // if found, a element list, into another list, then this is a nested and must insert first the block attributes
          // to separate the current element from the nested list elements
          if (isNestedList && (isKeptIfEmpty || !_isAtLineStart(delta))) {
            endLine();
          }
          final bool isBlock = _hasItsOwnLine(element);
          final BlockStyle elementStyle =
              _styleOf(isBlock ? element : element.parent!);
          ops.addAll(
            _customBlockToOp(element, elementStyle) ??
                (_isBlock(element)
                    ? resolveCurrentElement(element, indentLevel + 1)
                    : _inlineToOp(element, elementStyle)),
          );
          if (ops.isNotEmpty) {
            if ((isAfterBlock || isBlock) && !_isAtLineStart(delta)) endLine();
            isAfterBlock = false;
            style = elementStyle;
          }
          for (final op in ops) {
            isNestedList
                ? delta.insert(op.data, op.attributes)
                : insert(op.data, op.attributes);
          }
          if (isNestedList && ops.isNotEmpty) hasOtherLine = true;
          if (element.isParagraph) isKeptIfEmpty = true;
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

  /// The nodes of [element], with the content of the ones that [isOpened] accepts
  /// in their place.
  ///
  /// A null is the edge of a block that was opened.
  Iterable<dom.Node?> _contentOf(
    dom.Element element,
    bool Function(dom.Element element) isOpened,
  ) sync* {
    for (final node in element.nodes) {
      if (node is dom.Element &&
          isOpened(node) &&
          _customBlockFor(node) == null) {
        if (!node.isInlineContainer) yield null;
        yield* _contentOf(node, isOpened);
        if (!node.isInlineContainer) yield null;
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
      element.isTable ||
      isQuillVideo(element);

  void _startNewLine(Delta delta, [Map<String, dynamic>? attributes]) {
    if (_isAtLineStart(delta)) return;
    final bool hasFormat = attributes != null && attributes.isNotEmpty;
    delta.insert('\n', hasFormat ? attributes : null);
  }

  /// The indentation of a list item is its level, not its padding.
  Map<String, dynamic> _withoutIndent(Map<String, dynamic>? attributes) =>
      {...?attributes}..remove('indent');

  /// Whether the last line of [delta] is empty or blank.
  bool _isAtLineStart(Delta delta) {
    for (int i = delta.length - 1; i >= 0; i--) {
      final Object? data = delta[i].data;
      if (data is! String) return false;
      if (!_isSpaces(data.split('\n').last)) return false;
      if (data.contains('\n')) return true;
    }
    return true;
  }

  /// The operations of [delta] after its last line break.
  List<Operation> _lastLineOf(Delta delta) {
    final List<Operation> line = [];
    for (int i = delta.length - 1; i >= 0; i--) {
      final Object? data = delta[i].data;
      if (data is String && data.endsWith('\n')) break;
      line.add(delta[i]);
      if (data is String && data.contains('\n')) break;
    }
    return line;
  }

  bool _isSpaces(String text) => text.isEmpty || _onlySpaces.hasMatch(text);

  bool _isOnlySpaces(Operation op) {
    final Object? data = op.data;
    return data is String && _isSpaces(data);
  }

  bool _isSpacing(Operation op) {
    final Object? data = op.data;
    return op.attributes == null && data is String && data.trim().isEmpty;
  }

  @override
  List<Operation> imgToOp(dom.Element element) {
    final String src = element.getSafeAttribute('src');
    if (src.isNotEmpty) {
      return [
        Operation.insert({'image': src}, imageAttributesOf(element))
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
      final Map<String, dynamic> format =
          isQuillVideo(element) ? _styleOf(element).line : const {};
      return [
        Operation.insert(
          {'video': src ?? sourceSrc},
          videoAttributesOf(element),
        ),
        if (format.isNotEmpty) Operation.insert('\n', format),
      ];
    }
    return [];
  }

  @override
  List<Operation> blockquoteToOp(dom.Element element) =>
      _formattedBlockToOp(element, {'blockquote': true});

  /// Sets the attributes that [formatOf] gives on every line of [content], and
  /// ends the last one.
  List<Operation> _formatLines(
    Delta content,
    Map<String, dynamic> Function(List<Operation> line) formatOf,
  ) {
    final Delta delta = Delta();
    for (final op in content.toList()) {
      final Object? data = op.data;
      if (data is! String) {
        delta.insert(data, op.attributes);
        continue;
      }
      // Only custom blocks give a format to a line break on its own
      final bool isLineEnd = data.replaceAll('\n', '').isEmpty;
      final List<String> lines = data.split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (i > 0) {
          delta.insert('\n', {
            ...formatOf(_lastLineOf(delta)),
            if (isLineEnd) ...?op.attributes,
          });
        }
        delta.insert(lines[i], op.attributes);
      }
    }
    // Like in browsers, a line break at the very end does not add a line
    final Object? lastData = content.isEmpty ? null : content.last.data;
    if (lastData is! String || !lastData.endsWith('\n')) {
      delta.insert('\n', formatOf(_lastLineOf(delta)));
    }

    return delta.toList();
  }

  @override
  List<Operation> codeblockToOp(dom.Element element) {
    final Delta content = Delta();
    Map<String, dynamic> blockAttributes = {'code-block': true};

    void endLine() {
      if (content.isNotEmpty && !_endsWithNewLine(content.last)) {
        content.insert('\n');
      }
    }

    for (final node in _contentOf(
      element,
      // A `<code>` is a block of its own only when it is not in a `<pre>`
      (e) => e.localName == 'code' ? _hasBlocks(e) : _isBlock(e),
    )) {
      if (node == null) {
        endLine();
        continue;
      }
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
              table['rows']['$rowIndex'] = <String>[
                ...?table['rows']['$rowIndex'],
                ..._cellToText(cellNodes),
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
        _ => _joinLines(_cellToLines(child).lines),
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

  /// Converts a `<tr>` to a line, with a tab between its cells.
  ///
  /// The first line of a cell goes on after the last one of the previous cell.
  List<Operation> _rowToOp(dom.Element row) {
    final List<_Cell> cells = row.children.map(_cellToLines).toList();
    if (cells.every((cell) => cell.lines.isEmpty)) return <Operation>[];

    // The cells share a line, which can only have the format they agree on
    final Map<String, dynamic> rowFormat =
        cells.map((cell) => cell.style.line).reduce(_commonFormat);
    final List<_Line> lines = [];
    List<Operation> content = [];
    Map<String, dynamic>? format;
    void endLine() {
      lines.add((content: content, format: format ?? {}));
      content = [];
      format = null;
    }

    for (int i = 0; i < cells.length; i++) {
      final _Cell cell = cells[i];
      if (i > 0) content.add(Operation.insert('\t'));
      for (int j = 0; j < cell.lines.length; j++) {
        if (j > 0) endLine();
        final _Line line = cell.lines[j];
        content.addAll(line.content);
        final cellFormat = cell.style.lineOf(line.content);
        final lineFormat = {...line.format}..removeWhere((name, value) =>
            cellFormat[name] == value &&
            rowFormat[name] != cell.style.line[name]);
        format =
            format == null ? lineFormat : _commonFormat(format!, lineFormat);
      }
    }
    endLine();

    return _joinLines(lines);
  }

  Map<String, dynamic> _commonFormat(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) =>
      {...a}..removeWhere((name, value) => b[name] != value);

  /// The last line is only ended if it has a format.
  List<Operation> _joinLines(List<_Line> lines) {
    final Delta delta = Delta();
    for (int i = 0; i < lines.length; i++) {
      final _Line line = lines[i];
      for (final Operation op in line.content) {
        delta.insert(op.data, op.attributes);
      }
      if (line.format.isNotEmpty) {
        delta.insert('\n', line.format);
      } else if (i + 1 < lines.length) {
        delta.insert('\n');
      }
    }
    return delta.toList();
  }

  List<Operation> _cellContent(dom.Element cell) =>
      cell.localName == 'td' ? paragraphToOp(cell) : divToOp(cell);

  /// The text of [cell] in a single string, or nothing if it is empty.
  List<String> _cellToText(dom.Element cell) {
    final List<Operation> ops = _cellContent(cell);
    // The line break that only holds the format of the cell
    final Operation? last = ops.lastOrNull;
    if (last?.data == '\n' && last?.attributes != null) ops.removeLast();
    if (ops.isEmpty) return [];
    final String text = ops.map((op) => op.data.toString()).join();
    // The one that ends its last block
    final bool isEnded = _hasBlocks(cell) && text.endsWith('\n');
    return [isEnded ? text.substring(0, text.length - 1) : text];
  }

  /// The lines of [cell], without the blank ones around its content.
  _Cell _cellToLines(dom.Element cell) {
    final List<_Line> lines = [];
    List<Operation> content = [];
    void endLine(Map<String, dynamic>? format) {
      lines.add((content: _trim(content), format: format ?? {}));
      content = [];
    }

    for (final Operation op in _cellContent(cell)) {
      final Object? data = op.data;
      if (data is! String) {
        content.add(op);
        continue;
      }
      final bool isLineEnd = data.replaceAll('\n', '').isEmpty;
      final List<String> parts = data.split('\n');
      for (int i = 0; i < parts.length; i++) {
        if (i > 0) endLine(isLineEnd ? op.attributes : null);
        if (parts[i].isEmpty) continue;
        content.add(Operation.insert(parts[i], op.attributes));
      }
    }
    endLine(null);

    final int start = lines.indexWhere((line) => line.content.isNotEmpty);
    final int end = lines.lastIndexWhere((line) => line.content.isNotEmpty) + 1;
    return (
      lines: start == -1 ? [] : lines.sublist(start, end),
      style: _styleOf(cell),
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
