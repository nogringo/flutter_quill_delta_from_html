import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';
import 'package:flutter_quill_delta_from_html/parser/default_html_to_ops.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/source_line_breaks.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as dparser;

final RegExp _notASpace = RegExp(r'[^ \t\r\f]');

/// Default converter for html to Delta
class HtmlToDelta {
  /// List of custom HTML parts to handle non-common HTML tags.
  ///
  /// These custom blocks define how to convert specific HTML tags into Delta operations.
  ///
  /// Example:
  /// ```dart
  /// final converter = HtmlToDelta(customBlocks: [
  ///   MyCustomHtmlPart(
  ///     matches: (element) => element.localName == 'my-custom-tag',
  ///     convert: (element) {
  ///       return [
  ///         Operation.insert({"custom-tag": element.text})
  ///       ];
  ///     },
  ///   ),
  /// ]);
  /// ```
  final List<CustomHtmlPart>? customBlocks;

  /// When a variable of CSS is detected, this is called
  /// to avoid just putting a default unwanted value.
  final CSSVarible? onDetectLineheightCssVariable;

  /// Converts HTML tags to Delta operations based on defined rules.
  late HtmlOperations htmlToOp;

  /// This is a list that must contains only the tag name
  /// of the all HTML Nodes (`<p>`, `<div>` or `<h1>`) that will be
  /// ignored and inserted as plain text
  ///
  /// # Example
  /// Assume that you want to ignore just HTML containers. Then just need
  /// to do something like this:
  /// __
  /// ```dart
  /// final List containerBlackList = ['div', 'section', 'article'];
  ///
  /// final converter = HtmlToDelta(blackNodesList: containerBlackList);
  /// final delta = converter.convert(<your_html>);
  /// ```
  final List<String> blackNodesList;

  /// Replace all new lines (\n) to `<br>`
  ///
  /// You will need to ensure of your html content **has not**
  /// wrapped into a `<html>` or `<body>` tags
  /// because this will replace all ones, without
  /// ensure if the tag to the left of the new line
  /// is a common tags (`<p>`,`<li>`,`<h1>`,etc) or a body tags
  final bool replaceNormalNewLinesToBr;

  /// Function to determine if a new line should be inserted after a node.
  final bool Function(String localName)? shouldInsertANewLine;

  /// Function to determine if a node is a block element.
  final bool Function(String localName)? isBlockValidator;

  /// Creates a new instance of HtmlToDelta.
  ///
  /// [htmlToOperations] defines how common HTML tags are converted to Delta operations.
  /// [customBlocks] allows adding custom rules for handling specific HTML tags.
  HtmlToDelta({
    HtmlOperations? htmlToOperations,
    this.blackNodesList = const [],
    this.customBlocks,
    this.shouldInsertANewLine,
    this.isBlockValidator,
    this.replaceNormalNewLinesToBr = false,
    this.onDetectLineheightCssVariable,
  }) {
    htmlToOp = htmlToOperations ??
        DefaultHtmlToOperations(onDetectLineheightCssVariable);
    //this part ensure to set the customBlocks passed at the constructor
    htmlToOp.setCustomBlocks(customBlocks ?? []);
  }

  /// Converts an HTML string into Delta operations.
  ///
  /// Converts the HTML string [htmlText] into Delta operations using QuillJS-compatible attributes.
  /// Custom blocks can be applied based on registered [customBlocks].
  ///
  /// Parameters:
  /// - [htmlText]: The HTML string to convert into Delta operations.
  /// - [transformTableAsEmbed]: Determine if the table will be inserted as an embed, or as text with one line per row and a tab between the cells.
  ///
  /// Returns:
  /// A Delta object representing the formatted content from HTML.
  ///
  /// Example:
  /// ```dart
  /// final delta = converter.convert('<p>Hello <strong>world</strong></p>');
  /// print(delta.toJson()); // Output: [{"insert":"Hello "},{"insert":"world","attributes":{"bold":true}},{"insert":"\n"}]
  /// ```
  Delta convert(
    String htmlText, {
    bool transformTableAsEmbed = false,
  }) {
    final Delta delta = Delta();
    final dom.Document $document = dparser.parse(htmlText);
    _collapseSourceLineBreaks($document);
    final dom.Element? $body = $document.body;
    final dom.Element? $html = $document.documentElement;

    // Determine nodes to process: <body>, <html>, or document nodes if neither is present
    final List<dom.Node> nodesToProcess =
        $body?.nodes ?? $html?.nodes ?? $document.nodes;

    _insertNodes(nodesToProcess, delta, transformTableAsEmbed);
    //ensure insert a new line at the final to avoid any conflict with assertions
    if (delta.isNotEmpty) {
      final Operation lastOpdata = delta.last;
      final bool lastDataIsNotNewLine = !_endsWithNewLine(lastOpdata);
      final bool hasAttributes = lastOpdata.attributes != null;
      if (lastDataIsNotNewLine && hasAttributes ||
          lastDataIsNotNewLine ||
          !lastDataIsNotNewLine && hasAttributes) {
        delta.insert('\n');
      }
    }
    return delta;
  }

  /// Converts a full DOM document into Delta operations.
  ///
  /// Processes the entire DOM document [$document] and converts its nodes into Delta operations.
  /// Custom blocks can be applied based on registered [customBlocks].
  ///
  /// Parameters:
  /// - [$document]: The DOM document to convert into Delta operations.
  ///
  /// Returns:
  /// A Delta object representing the formatted content from the DOM document.
  ///
  /// Example:
  /// ```dart
  /// final document = dparser.parse('<p>Hello <strong>world</strong></p>');
  /// final delta = converter.convertDocument(document);
  /// print(delta.toJson()); // Output: [{"insert":"Hello "},{"insert":"world","attributes":{"bold":true}},{"insert":"\n"}]
  /// ```
  Delta convertDocument(
    dom.Document $document, {
    bool transformTableAsEmbed = false,
  }) {
    $document = $document.clone(true);
    _collapseSourceLineBreaks($document);
    final Delta delta = Delta();
    final dom.Element? $body = $document.body;
    final dom.Element? $html = $document.documentElement;

    // Determine nodes to process: <body>, <html>, or document nodes if neither is present
    final List<dom.Node> nodesToProcess =
        $body?.nodes ?? $html?.nodes ?? $document.nodes;

    _insertNodes(nodesToProcess, delta, transformTableAsEmbed);
    if (delta.isEmpty) return delta;
    //ensure insert a new line at the final to avoid any conflict with assertions
    final Operation lastOpdata = delta.last;
    final bool lastDataIsNotNewLine = !_endsWithNewLine(lastOpdata);
    final bool hasAttributes = lastOpdata.attributes != null;
    if (lastDataIsNotNewLine && hasAttributes ||
        lastDataIsNotNewLine ||
        !lastDataIsNotNewLine && hasAttributes) {
      delta.insert('\n');
    }
    return delta;
  }

  void _insertNodes(
    List<dom.Node> nodes,
    Delta delta,
    bool transformTableAsEmbed,
  ) {
    bool isAfterBlock = false;
    bool isAfterVideo = false;
    for (int i = 0; i < nodes.length; i++) {
      final dom.Node node = nodes[i];
      if (isAfterBlock && _isInterchangeNewLine(node)) continue;
      final dom.Node? nextNode = nodes.elementAtOrNull(i + 1);
      final bool shouldInsertNewLine = _shouldInsertNewLineAfter(node);
      final bool isVideo =
          isBlockValidator == null && node is dom.Element && isQuillVideo(node);
      final bool nextIsBlock =
          !isVideo && _isNextABlock(nextNode, shouldInsertNewLine);

      final List<Operation>? customOperations =
          _customBlockToOperation(node, delta, nextIsBlock);
      final List<Operation> operations = customOperations ??
          nodeToOperation(
            node,
            htmlToOp,
            nextIsBlock,
            transformTableAsEmbed,
          );

      final Object? start = _firstContentOf(operations);
      // Images, videos and custom blocks stay on the line of the previous block,
      // and a line break of the HTML source only ends it
      final bool startsNewLine = customOperations == null &&
          (start is String
              ? start != '\n' || node is dom.Element
              : start is Map && start.containsKey('formula'));
      if (isAfterBlock && startsNewLine) _endLine(delta);

      // A line break right after a video ends its line, like in the Delta of Quill
      if (isAfterVideo && start != null && start != '\n') _endLine(delta);

      for (final op in operations) {
        delta.insert(op.data, op.attributes);
      }
      if (shouldInsertNewLine) {
        delta.insert('\n');
      }
      if (nextIsBlock) _endLine(delta);

      isAfterBlock =
          !isVideo && (_endsWithBlock(node) || isAfterBlock && start == null);
      isAfterVideo = isVideo || isAfterVideo && start == null;
    }
  }

  /// Converts a single DOM node into Delta operations using [htmlToOp].
  ///
  /// Processes a single DOM [node] and converts it into Delta operations using the provided [htmlToOp] instance.
  ///
  /// Parameters:
  /// - [node]: The DOM node to convert into Delta operations.
  ///
  /// Returns:
  /// A list of Operation objects representing the formatted content of the node.
  ///
  /// Example:
  /// ```dart
  /// final node = dparser.parseFragment('<strong>Hello</strong>');
  /// final operations = converter.nodeToOperation(node.firstChild!, converter.htmlToOp);
  /// print(operations); // Output: [Operation{insert: "Hello", attributes: {bold: true}}]
  /// ```
  List<Operation> nodeToOperation(
    dom.Node node,
    HtmlOperations htmlToOp, [
    bool nextIsBlock = false,
    bool transformTableAsEmbed = false,
  ]) {
    List<Operation> operations = [];
    if (node is dom.Text) {
      operations.add(Operation.insert(node.text));
    }
    if (node is dom.Element) {
      if (blackNodesList.contains(node.localName)) {
        operations.add(Operation.insert(node.text));
        if (nextIsBlock) operations.add(Operation.insert('\n'));
        return operations;
      }
      List<Operation> ops = htmlToOp.resolveCurrentElement(
        node,
        0,
        transformTableAsEmbed,
      );
      operations.addAll(ops);
      // Check if the nextElement is a block AND if the last
      // operation already has a new line, this would otherwise
      // create a double new line
      final bool needsNewLine = operations.isEmpty
          ? node.isBlock && !node.isTable
          : !_endsWithNewLine(operations.last);
      if (nextIsBlock && needsNewLine) {
        operations.add(Operation.insert('\n'));
      }
    }

    return operations;
  }

  void _collapseSourceLineBreaks(dom.Document document) {
    joinAttributeLines(document);
    // A line break of the text is converted like a `<br>`
    if (replaceNormalNewLinesToBr) return;
    SourceLineBreaksCollapser(
      customBlocks: customBlocks ?? [],
      isBlock: (node) => _isNextABlock(node, false),
    ).collapse(document);
  }

  bool _shouldInsertNewLineAfter(dom.Node node) =>
      shouldInsertANewLine?.call(_nameOf(node)) ?? false;

  bool _isNextABlock(dom.Node? nextNode, bool shouldInsertNewLine) {
    if (isBlockValidator != null) {
      return isBlockValidator!.call(_nameOf(nextNode));
    }
    if (nextNode is! dom.Element) return false;
    // `shouldInsertANewLine` is the documented way to separate paragraphs (#17),
    // do not separate them twice
    if (nextNode.isParagraph && shouldInsertNewLine) return false;
    return _hasBlockAtEdge(nextNode, (nodes) => nodes);
  }

  bool _endsWithBlock(dom.Node node) {
    if (isBlockValidator != null) return _isNextABlock(node, false);
    return node is dom.Element &&
        _hasBlockAtEdge(node, (nodes) => nodes.reversed);
  }

  /// Whether [element] is a block, or an inline tag whose first node is one,
  /// in the order given by [ordered].
  bool _hasBlockAtEdge(
    dom.Element element,
    Iterable<dom.Node> Function(List<dom.Node> nodes) ordered,
  ) {
    if (!element.isInlineContainer) {
      return element.isBlock || element.isContainer;
    }
    final dom.Node? edge = ordered(element.nodes)
        .where((node) =>
            node is dom.Element || _notASpace.hasMatch(node.text ?? ''))
        .firstOrNull;
    return edge is dom.Element && _hasBlockAtEdge(edge, ordered);
  }

  /// Browsers add this `<br>` to the HTML they copy, for the end of its last block.
  bool _isInterchangeNewLine(dom.Node node) =>
      node is dom.Element && node.className == 'Apple-interchange-newline';

  String _nameOf(dom.Node? node) =>
      node is dom.Element ? node.localName ?? 'no-localname' : 'text-node';

  bool _endsWithNewLine(Operation operation) {
    final Object? data = operation.data;
    return data is String && data.endsWith('\n');
  }

  /// The first embed or character of [operations], spaces excluded.
  Object? _firstContentOf(List<Operation> operations) {
    for (final op in operations) {
      final Object? data = op.data;
      if (data is! String) return data;
      final String? character = _notASpace.stringMatch(data);
      if (character != null) return character;
    }
    return null;
  }

  /// Adds a line break to [delta], unless its last line is empty or blank.
  void _endLine(Delta delta) {
    for (int i = delta.length - 1; i >= 0; i--) {
      final Object? data = delta[i].data;
      if (data is! String || _notASpace.hasMatch(data.split('\n').last)) {
        delta.insert('\n');
        return;
      }
      if (data.contains('\n')) return;
    }
  }

  /// Converts [node] with the first of the [customBlocks] that matches it.
  ///
  /// Returns null if none of them does.
  List<Operation>? _customBlockToOperation(
    dom.Node node,
    Delta delta,
    bool nextIsBlock,
  ) {
    if (node is! dom.Element) return null;
    final CustomHtmlPart? customBlock =
        customBlocks?.where((block) => block.matches(node)).firstOrNull;
    if (customBlock == null) return null;

    final List<Operation> operations = customBlock.convert(node);
    final Operation? last =
        operations.lastOrNull ?? (delta.isEmpty ? null : delta.last);
    if (!nextIsBlock || last == null || last.data.toString().endsWith('\n')) {
      return operations;
    }
    return [...operations, Operation.insert('\n')];
  }
}
