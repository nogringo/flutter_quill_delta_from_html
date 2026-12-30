import 'package:flutter_quill_delta_from_html/parser/internal/block_tags.dart';
import 'package:flutter_quill_delta_from_html/parser/internal/quill_classes.dart';
import 'package:html/dom.dart';

///DOM Node extension to make more easy call certain operations or validations
extension NodeExt on Element {
  ///Ensure to detect italic html tags
  bool get isItalic => localName == 'em' || localName == 'i';

  ///Ensure to detect bold html tags
  bool get isStrong => localName == 'strong' || localName == 'b';

  ///Ensure to detect underline html tags
  bool get isUnderline => localName == 'ins' || localName == 'u';

  ///Ensure to detect strikethrough html tags
  bool get isStrike =>
      localName == 's' || localName == 'del' || localName == 'strike';

  ///Ensure to detect p html tags
  bool get isParagraph => localName == 'p';

  ///Ensure to detect sub html tags
  bool get isSubscript => localName == 'sub';

  ///Ensure to detect sup html tags
  bool get isSuperscript => localName == 'sup';

  ///Ensure to detect br html tags
  bool get isBreakLine => localName == 'br';

  ///Ensure to detect span html tags
  bool get isSpan => localName == 'span';
  bool get isBlock =>
      isParagraph ||
      isList ||
      isHeader ||
      isDivBlock ||
      isBlockquote ||
      isCodeBlock ||
      isTable ||
      isQuillVideo(this);
  bool get isInline =>
      isSpan ||
      isLink ||
      isStrong ||
      isStrike ||
      isItalic ||
      isUnderline ||
      isSubscript;

  ///Ensure to detect h(1-6) html tags
  bool get isHeader =>
      localName != null && localName!.contains(RegExp('h[1-6]'));

  ///Ensure to detect img html tags
  bool get isImg => localName == 'img';

  ///Ensure to detect li,ul,ol,<input type=checkbox> html tags
  bool get isList =>
      localName == 'li' ||
      localName == 'ul' ||
      localName == 'ol' ||
      querySelector('input[type="checkbox"]') != null;

  ///Ensure to detect video html tags, and the videos of Quill
  bool get isVideo => localName == 'video' || isQuillVideo(this);

  ///Ensure to detect a html tags
  bool get isLink => localName == 'a';

  ///Ensure to detect blockquote html tags
  bool get isBlockquote => localName == 'blockquote';

  ///Ensure to detect code html tags, except the ones inside a pre tag
  bool get isCode => localName == 'code' && !_isInsidePre;

  ///Ensure to detect pre html tags, the code blocks of Quill, and code html tags that are not in a line of text
  bool get isCodeBlock =>
      _isPreformatted || localName == 'code' && !(isCode && _isInsideALine);

  bool get _isPreformatted => localName == 'pre' || isQuillCodeBlock(this);

  bool get _isInsidePre {
    for (Element? e = parent; e != null; e = e.parent) {
      if (e._isPreformatted) return true;
    }
    return false;
  }

  bool get _isInsideALine {
    final Node? container = parentNode;
    if (container == null) return false;
    if (container is Element &&
        !container.isDivBlock &&
        container.localName != 'body') {
      return true;
    }
    return container.nodes.any((node) =>
        node is Text && node.text.trim().isNotEmpty ||
        node is Element && (node.isInline || node._isOtherInline));
  }

  bool get _isOtherInline =>
      isImg || isSuperscript || isUnsupported && !isContainer;

  ///Ensure to detect div html tags, except the code blocks of Quill
  bool get isDivBlock => localName == 'div' && !isQuillCodeBlock(this);

  ///Ensure to detect table html tags
  bool get isTable =>
      ['table', 'tbody', 'thead', 'tfoot', 'tr', 'td'].contains(localName);

  ///Ensure to detect html tags whose text is not shown, or is only a fallback
  bool get hasHiddenText => _hiddenTextTags.contains(localName);

  ///Ensure to detect html tags without a conversion of their own
  bool get isUnsupported =>
      !_supportedTags.contains(localName) && !hasHiddenText;

  ///Ensure to detect html tags without a line format of their own that contain blocks, or are made to
  bool get isContainer =>
      _containerTags.contains(localName) || isInlineContainer;

  ///Ensure to detect html tags of a line of text that contain blocks, like a link around paragraphs
  bool get isInlineContainer =>
      !blockTags.contains(localName) &&
      localName != 'code' &&
      !hasHiddenText &&
      _containsBlock;

  bool get _containsBlock => children.any((element) =>
      blockTags.contains(element.localName) || element._containsBlock);

  String getSafeAttribute(String attr) {
    return attributes[attr] ?? '';
  }

  String? getAttribute(String attr) {
    return attributes[attr];
  }
}

const Set<String> _supportedTags = {
  'a',
  'b',
  'blockquote',
  'br',
  'code',
  'del',
  'div',
  'em',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'i',
  'img',
  'ins',
  'li',
  'ol',
  'p',
  'pre',
  's',
  'span',
  'strike',
  'strong',
  'sub',
  'sup',
  'table',
  'tbody',
  'td',
  'tfoot',
  'thead',
  'tr',
  'u',
  'ul',
  'video',
};

const Set<String> _containerTags = {
  'address',
  'article',
  'aside',
  'center',
  'dd',
  'details',
  'dialog',
  'dl',
  'dt',
  'fieldset',
  'figcaption',
  'figure',
  'footer',
  'form',
  'header',
  'hr',
  'legend',
  'main',
  'nav',
  'section',
  'summary',
};

const Set<String> _hiddenTextTags = {
  'audio',
  'canvas',
  'datalist',
  'iframe',
  'noembed',
  'noframes',
  'noscript',
  'object',
  'script',
  'select',
  'style',
  'svg',
  'template',
  'title',
  'video',
};
