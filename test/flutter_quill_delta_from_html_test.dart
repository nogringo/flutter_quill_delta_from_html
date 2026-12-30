import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill_delta_from_html/parser/pullquote_block_example.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';

void main() {
  group('HtmlToDelta tests', () {
    test('Paragraph with css variable', () {
      const html =
          '<p>This is a paragraph with a <span style="line-height: var(--custom-var)">CSS custom var</span> example</p>';
      final converter = HtmlToDelta(onDetectLineheightCssVariable: (
        String tag,
        String keyProperty,
        String value,
      ) {
        if (tag == 'span' && value == 'var(--custom-var)') {
          return 2.0;
        }
        return null;
      });
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a paragraph with a ')
        ..insert('CSS custom var', {'line-height': 2.0})
        ..insert(' example')
        ..insert('\n');

      expect(delta, expectedDelta);
    });
    test('Header with styles', () {
      const html =
          '<h3 style="text-align:right">Header example 3 <span style="background-color: var(--fgColor-muted, var(--color-fg-muted));color: rgb(255,255,255);"><i>with</i> a spanned italic text</span></h3>';
      final converter = HtmlToDelta();
      // this Delta wont have background color attribute since that type syntax is not supported
      // so, just rgb will be passed between the other attributes
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('Header example 3 ')
        ..insert('with', {'color': '#FFFFFFFF', 'italic': true})
        ..insert(' a spanned italic text', {'color': '#FFFFFFFF'})
        ..insert('\n', {'align': 'right', 'header': 3})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph with link', () {
      const html =
          '<p>This is a <a href="https://example.com">link</a> to example.com</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a ')
        ..insert('link', {'link': 'https://example.com'})
        ..insert(' to example.com')
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph alignment', () {
      const html = '<p align="center">This is a paragraph example</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a paragraph example')
        ..insert('\n', {"align": "center"})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph with different font-size unit type', () {
      const htmlSmall =
          '<p style="font-size: 0.75em">This is a paragraph example</p>';
      const htmlHuge =
          '<p style="font-size: 2.5em">This is a paragraph example 2</p>';
      const htmlLarge =
          '<p style="font-size: 1.5em">This is a paragraph example 3</p>';
      const htmlCustomSize =
          '<p style="font-size: 12pt">This is a paragraph example 4</p>';
      final converter = HtmlToDelta();
      final deltaSmall = converter.convert(htmlSmall);
      final deltaLarge = converter.convert(htmlLarge);
      final deltaHuge = converter.convert(htmlHuge);
      final deltaCustom = converter.convert(htmlCustomSize);

      final expectedDeltaSmall = Delta()
        ..insert('This is a paragraph example', {"size": "small"})
        ..insert('\n');

      final expectedDeltaHuge = Delta()
        ..insert('This is a paragraph example 2', {"size": "huge"})
        ..insert('\n');

      final expectedDeltaLarge = Delta()
        ..insert('This is a paragraph example 3', {"size": "large"})
        ..insert('\n');

      final expectedDeltaCustom = Delta()
        ..insert('This is a paragraph example 4', {"size": "15"})
        ..insert('\n');

      expect(deltaSmall, expectedDeltaSmall);
      expect(deltaLarge, expectedDeltaLarge);
      expect(deltaHuge, expectedDeltaHuge);
      expect(deltaCustom, expectedDeltaCustom);
    });

    test('Paragraph to RTL', () {
      const html = '<p dir="rtl">This is a RTL paragraph example</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a RTL paragraph example')
        ..insert('\n', {"direction": "rtl"})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph alignment RTL with inline styles', () {
      const html =
          '<p align="center" dir="rtl" style="line-height: 1.5px;font-size: 15px;font-family: Tinos">This is a paragraph example</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a paragraph example',
            {"line-height": 1.5, "size": "15", "font": "Tinos"})
        ..insert('\n', {"align": "center", "direction": "rtl"})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph with spanned red text', () {
      const html =
          '<p>This is a <span style="background-color:rgb(255,255,255)">red text</span></p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a ')
        ..insert('red text', {'background': '#FFFFFFFF'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph with subscript and superscript', () {
      const html =
          '<p>This is a paragraph that contains <sub>subscript</sub> and <sup>superscript</sup></p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a paragraph that contains ')
        ..insert('subscript', {'script': 'sub'})
        ..insert(' and ')
        ..insert('superscript', {'script': 'super'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Paragraph with a image child', () {
      const html =
          '<p>This is an image: <img align="center" style="width: 50px;height: 250px;margin: 5px;" src="https://example.com/image.png"/> example</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is an image: ')
        ..insert({'image': 'https://example.com/image.png'},
            {"style": "width:50px;height:250px;margin:5px;alignment:center"})
        ..insert(' example')
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Style of a tag inside a line is kept', () {
      const style = 'style="color:#ff0000"';
      const red = {'color': '#ff0000'};
      const link = {'link': 'https://x.y'};
      final cases = <String, Map<String, dynamic>>{
        '<p><strong $style>A</strong></p>': {'bold': true, ...red},
        '<h1><strong $style>A</strong></h1>': {'bold': true, ...red},
        '<blockquote><em $style>A</em></blockquote>': {'italic': true, ...red},
        '<blockquote><span $style>A</span></blockquote>': red,
        '<p><a href="https://x.y" $style>A</a></p>': {...link, ...red},
        '<a href="https://x.y" $style>A</a>': {...link, ...red},
        '<a href="https://x.y"><span $style>A</span></a>': {...link, ...red},
        '<strong><span $style>A</span></strong>': {'bold': true, ...red},
        '<span><strong $style>A</strong></span>': {'bold': true, ...red},
        '<ul><li><strong><u $style>A</u></strong></li></ul>': {
          'bold': true,
          'underline': true,
          ...red,
        },
      };

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data, 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('Style of the innermost tag wins', () {
      const outer = 'style="color:#ff0000;font-size:12px"';
      const inner = 'style="color:#0000ff"';

      for (final html in [
        '<p $outer><span $inner>A</span></p>',
        '<h1 $outer><span $inner>A</span></h1>',
        '<p><span $outer><span $inner>A</span></span></p>',
        '<span $outer><span $inner>A</span></span>',
      ]) {
        expect(
          HtmlToDelta().convert(html).first.attributes,
          {'color': '#0000ff', 'size': '12'},
          reason: html,
        );
      }
      expect(
        HtmlToDelta()
            .convert('<p><strong $outer><span $inner>A</span>B</strong>C</p>'),
        Delta()
          ..insert('A', {'bold': true, 'color': '#0000ff', 'size': '12'})
          ..insert('B', {'bold': true, 'color': '#ff0000', 'size': '12'})
          ..insert('C\n'),
      );
    });

    test('Style of a tag turns off bold and italic', () {
      const normal = 'style="font-weight:normal;font-style:normal"';
      const bold = {'bold': true};
      const italic = {'italic': true};
      final cases = <String, Map<String, dynamic>?>{
        '<p><b $normal>A</b></p>': null,
        '<p><i $normal>A</i></p>': null,
        '<b $normal>A</b>': null,
        '<i $normal>A</i>': null,
        '<ul><li><b $normal>A</b></li></ul>': null,
        '<b><span $normal>A</span></b>': null,
        '<p style="font-weight:bold"><span $normal>A</span></p>': null,
        '<b style="font-weight:400">A</b>': null,
        '<b style="font-weight:lighter">A</b>': null,
        '<b $normal><b>A</b></b>': bold,
        '<b $normal><span style="font-weight:bold">A</span></b>': bold,
        '<b style="font-weight:700">A</b>': bold,
        '<b style="font-weight:inherit">A</b>': null,
        '<b style="font-weight:var(--weight)">A</b>': bold,
        '<b style="font-style:normal">A</b>': bold,
        '<i style="font-weight:normal">A</i>': italic,
        '<i style="font-style:oblique">A</i>': italic,
      };

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
      expect(
        HtmlToDelta().convert('<p><b>A<span $normal>B</span>C</b></p>'),
        Delta()
          ..insert('A', bold)
          ..insert('B')
          ..insert('C', bold)
          ..insert('\n'),
      );
    });

    test('Style of a tag replaces its underline or strikethrough', () {
      const none = 'style="text-decoration:none"';
      const underline = {'underline': true};
      const strike = {'strike': true};
      final cases = <String, Map<String, dynamic>?>{
        for (final tag in ['u', 'ins', 's', 'del']) ...{
          '<p><$tag $none>A</$tag></p>': null,
          '<$tag $none>A</$tag>': null,
          '<ul><li><$tag $none>A</$tag></li></ul>': null,
        },
        '<p><u style="text-decoration:line-through">A</u></p>': strike,
        '<u style="text-decoration:line-through">A</u>': strike,
        '<p><s style="text-decoration:underline">A</s></p>': underline,
        '<p><u style="text-decoration:underline dotted">A</u></p>': underline,
        '<p><u style="text-decoration:invalid">A</u></p>': underline,
        '<p><u style="text-decoration-skip-ink:none">A</u></p>': underline,
        '<p><u style="font-weight:normal">A</u></p>': underline,
        '<p><u $none><u>A</u></u></p>': underline,
        // The ones of a parent stay
        '<p><u><span $none>A</span></u></p>': underline,
        '<p><u><u $none>A</u></u></p>': underline,
        '<u><u $none>A</u></u>': underline,
        '<p><s><u $none>A</u></s></p>': strike,
        '<p style="text-decoration:underline"><u $none>A</u></p>': underline,
      };

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('Last value of a repeated style property wins', () {
      const bold = {'bold': true};
      const italic = {'italic': true};
      const underline = {'underline': true};
      const strike = {'strike': true};
      const cases = <String, Map<String, dynamic>?>{
        'font-weight:bold;font-weight:normal': null,
        'font-weight:bold;font-weight:400': null,
        'font-weight:normal;font-weight:bold': bold,
        'font-weight:bold;font-weight:invalid': bold,
        'font-style:italic;font-style:normal': null,
        'font-style:normal;font-style:italic': italic,
        'font-style:italic;font-style:invalid': italic,
        'text-decoration:underline;text-decoration:none': null,
        'text-decoration:none;text-decoration:underline': underline,
        'text-decoration:underline;text-decoration:line-through': strike,
        'text-decoration:line-through;text-decoration:underline': underline,
        'text-decoration:underline;text-decoration:invalid': underline,
        'font-weight:bold;font-style:normal;text-decoration:none': bold,
      };

      cases.forEach((style, attributes) {
        for (final html in [
          '<p><span style="$style">A</span></p>',
          '<span style="$style">A</span>',
          '<p style="$style">A</p>',
        ]) {
          final operation = HtmlToDelta().convert(html).first;
          expect(operation.data.toString().trim(), 'A', reason: html);
          expect(operation.attributes, attributes, reason: html);
        }
      });
      // The underline of a parent stays
      expect(
        HtmlToDelta().convert(
          '<p><u><span style="text-decoration:underline;text-decoration:none">'
          'A</span></u></p>',
        ),
        Delta()
          ..insert('A', underline)
          ..insert('\n'),
      );
    });

    test('inherit gives the value of the parent', () {
      const styles = {
        'color:#ff0000': {'color': '#ff0000'},
        'background-color:#ff0000': {'background': '#ff0000'},
        'font-family:Arial': {'font': 'Arial'},
        'font-size:20px': {'size': '20'},
        'font-weight:bold': {'bold': true},
        'font-style:italic': {'italic': true},
        'text-decoration:underline': {'underline': true},
      };
      const boldInherit = 'style="font-weight:inherit"';
      final cases = <String, Map<String, dynamic>?>{
        '<p><b $boldInherit>A</b></p>': null,
        '<p><b><b $boldInherit>A</b></b></p>': {'bold': true},
        '<p><b><span style="font-weight:normal;font-weight:inherit">A</span>'
            '</b></p>': {'bold': true},
        '<p><i style="font-style:inherit">A</i></p>': null,
        '<p><i><i style="font-style:inherit">A</i></i></p>': {'italic': true},
        '<p><u style="text-decoration:inherit">A</u></p>': null,
        '<p><u><u style="text-decoration:inherit">A</u></u></p>': {
          'underline': true,
        },
      };
      styles.forEach((style, attributes) {
        final inherit = '${style.split(':').first}:inherit';
        cases.addAll({
          '<p><span style="$inherit">A</span></p>': null,
          '<span style="$inherit">A</span>': null,
          '<p style="$inherit">A</p>': null,
          '<p><span style="$style;$inherit">A</span></p>': null,
          '<p style="$style;$inherit">A</p>': null,
          '<p><span style="$inherit;$style">A</span></p>': attributes,
          '<p><span style="$style"><span style="$inherit">A</span></span></p>':
              attributes,
        });
      });

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
      expect(
        parseStyleAttribute('p', 'line-height:2;line-height:inherit'),
        isEmpty,
      );
    });

    test('Keywords of font-size', () {
      const cases = <String, Map<String, dynamic>?>{
        'font-size:xx-small': {'size': 'small'},
        'font-size:x-small': {'size': 'small'},
        'font-size:small': {'size': '13'},
        'font-size:medium': null,
        'font-size:large': {'size': '18'},
        'font-size:x-large': {'size': '24'},
        'font-size:xx-large': {'size': '32'},
        'font-size:xxx-large': {'size': '48'},
        'font-size:-webkit-xxx-large': {'size': '48'},
        'font-size:30px;font-size:large': {'size': '18'},
        'font-size:30px;font-size:medium': null,
        'font-size:medium;font-size:30px': {'size': '30'},
        'font-size:large;font-size:inherit': null,
        'font-size:large;font-size:invalid': {'size': '18'},
      };
      cases.forEach((style, attributes) {
        for (final html in [
          '<p><span style="$style">A</span></p>',
          '<span style="$style">A</span>',
          '<p style="$style">A</p>',
        ]) {
          final operation = HtmlToDelta().convert(html).first;
          expect(operation.data.toString().trim(), 'A', reason: html);
          expect(operation.attributes, attributes, reason: html);
        }
      });

      const nested = <String, Map<String, dynamic>?>{
        'font-size:large': {'size': '18'},
        'font-size:medium': null,
        'font-size:medium;font-size:inherit': {'size': '30'},
      };
      nested.forEach((style, attributes) {
        for (final html in [
          '<p style="font-size:30px"><span style="$style">A</span></p>',
          '<span style="font-size:30px"><b style="font-weight:normal;$style">A'
              '</b></span>',
        ]) {
          final operation = HtmlToDelta().convert(html).first;
          expect(operation.attributes, attributes, reason: html);
        }
      });
    });

    test('font-style: oblique is italic', () {
      const italic = {'italic': true};
      const cases = <String, Map<String, dynamic>?>{
        '<p><span style="font-style:oblique">A</span></p>': italic,
        '<p><span style="font-style:oblique 10deg">A</span></p>': italic,
        '<span style="font-style:oblique">A</span>': italic,
        '<p style="font-style:oblique">A</p>': italic,
        '<p><span style="font-style:normal;font-style:oblique">A</span></p>':
            italic,
        '<p><span style="font-style:oblique;font-style:normal">A</span></p>':
            null,
      };
      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('Style is ignored inside a code block', () {
      const html = '<pre><span style="color:#ff0000">A</span></pre>';

      expect(HtmlToDelta().convert(html).first.attributes, isNull);
    });

    test('Ordered list', () {
      const html = '<ol><li>First item</li><li>Second item</li></ol>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('First item')
        ..insert('\n', {'list': 'ordered'})
        ..insert('Second item')
        ..insert('\n', {'list': 'ordered'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Nested list', () {
      const html =
          '<ol><li>First <strong>item</strong><ul><li>SubItem <a href="https://www.google.com">1</a><ol><li>Sub 1.5</li></ol></li><li>SubItem 2</li></ul></li><li>Second item</li></ol>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('First ')
        ..insert('item', {"bold": true})
        ..insert('\n', {'list': 'ordered'})
        ..insert('SubItem ')
        ..insert('1', {'link': 'https://www.google.com'})
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('Sub 1.5')
        ..insert('\n', {'list': 'ordered', 'indent': 2})
        ..insert('SubItem 2')
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('Second item')
        ..insert('\n', {'list': 'ordered'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Complex Nested list', () {
      const html =
          """<ul><li>List item one </li><li>List item two with subitems: <ul><li>Subitem 1</li><li>Subitem 2</li></ul></li><li>Final list item</li></ul>""";
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('List item one ')
        ..insert('\n', {'list': 'bullet'})
        ..insert('List item two with subitems: ')
        ..insert('\n', {'list': 'bullet'})
        ..insert('Subitem 1')
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('Subitem 2')
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('Final list item')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Checklist', () {
      const html =
          '<ul><li data-checked="true">First item</li><li data-checked="false">Second item</li></ul>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('First item')
        ..insert('\n', {'list': 'checked'})
        ..insert('Second item')
        ..insert('\n', {'list': 'unchecked'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Image', () {
      const html =
          '<p>This is an image:</p><img src="https://example.com/image.png" />';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is an image:')
        ..insert({'image': 'https://example.com/image.png'})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Image with styles', () {
      const html =
          '<p>This is an image:</p><img align="center" style="width: 50px;height: 250px;margin: 5px;" src="https://example.com/image.png" />';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is an image:')
        ..insert({'image': 'https://example.com/image.png'},
            {"style": "width:50px;height:250px;margin:5px;alignment:center"})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Code block', () {
      const html = '<pre><code>console.log(\'Hello, world!\');</code></pre>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert("console.log('Hello, world!');")
        ..insert('\n', {'code-block': true})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Blockquote', () {
      const html = '<blockquote>This is a blockquote</blockquote>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a blockquote')
        ..insert('\n', {'blockquote': true})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Text with different styles', () {
      const html =
          '<p>This is <strong>bold</strong>, <em>italic</em>, and <u>underlined</u> text.</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is ')
        ..insert('bold', {'bold': true})
        ..insert(', ')
        ..insert('italic', {'italic': true})
        ..insert(', and ')
        ..insert('underlined', {'underline': true})
        ..insert(' text.')
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Combined styles and link', () {
      const html =
          '<p>This is a <strong><a href="https://example.com">bold link</a></strong> with text.</p>';
      final converter = HtmlToDelta();
      final delta = converter.convert(html);

      final expectedDelta = Delta()
        ..insert('This is a ')
        ..insert('bold link', {'bold': true, 'link': 'https://example.com'})
        ..insert(' with text.')
        ..insert('\n');

      expect(delta, expectedDelta);
    });
  });

  test(
      'should convert custom <pullquote> block to Delta with custom attributes',
      () {
    const htmlText = '''
        <html>
          <body>
            <p>Regular paragraph before the custom block</p>
            <pullquote data-author="John Doe" data-style="italic">This is a custom pullquote</pullquote>
            <p>Regular paragraph after the custom block</p>
          </body>
        </html>
      ''';

    final customBlocks = [PullquoteBlock()];

    final converter = HtmlToDelta(customBlocks: customBlocks);
    final delta = converter.convert(htmlText);

    final expectedDelta = Delta()
      ..insert('Regular paragraph before the custom block')
      ..insert('Pullquote: "This is a custom pullquote" by John Doe',
          {'italic': true})
      ..insert('\n')
      ..insert('Regular paragraph after the custom block\n');

    expect(delta, equals(expectedDelta));
  });

  test('Div with mixed content', () {
    const html =
        '<div><p>Paragraph inside div.</p><h1>Header inside div</h1><ul><li>List item 1</li><li data-checked="false">List item 2</li></ul></div>';

    const htmlReversed =
        '<div><h1>Paragraph inside div.</h1><p>Header inside div</p><ul><li>List item 1</li><li data-checked="false">List item 2</li></ul></div>';
    final converter = HtmlToDelta();
    final delta = converter.convert(html);
    final deltaReversed = converter.convert(htmlReversed);

    final expectedDelta = Delta()
      ..insert('Paragraph inside div.\nHeader inside div')
      ..insert('\n', {'header': 1})
      ..insert('List item 1')
      ..insert('\n', {'list': 'bullet'})
      ..insert('List item 2')
      ..insert('\n', {'list': 'unchecked'})
      ..insert('\n');

    final expectedDeltaRevered = Delta()
      ..insert('Paragraph inside div.')
      ..insert('\n', {'header': 1})
      ..insert('Header inside div\n')
      ..insert('List item 1')
      ..insert('\n', {'list': 'bullet'})
      ..insert('List item 2')
      ..insert('\n', {'list': 'unchecked'})
      ..insert('\n');

    expect(delta, expectedDelta);
    expect(deltaReversed, expectedDeltaRevered);
  });

  test('Basic table', () {
    const html = '''
  <table>
    <tr>
      <td>Emil</td>
      <td>Tobias</td>
      <td>Linus</td>
      </tr>
  </table>
''';

    final converter = HtmlToDelta();
    final delta = converter.convert(html);

    final expectedDelta = Delta()
      ..insert('Emil')
      ..insert('Tobias')
      ..insert('Linus')
      ..insert('\n');

    expect(delta, expectedDelta);
  });

  test('Basic embed table', () {
    const html = '''
  <table>
    <tr>
      <th>Name</th>
      <th>Lastname</th>
      <th>OS</th>
    </tr>
    <tr>
      <td>Emil</td>
      <td>Tobias</td>
      <td>Linux</td>
    </tr>
  </table>
''';

    final converter = HtmlToDelta();
    final delta = converter.convert(html, transformTableAsEmbed: true);

    final expectedDelta = Delta()
      ..insert(
        <String, Map<String, Map<String, dynamic>>>{
          'table': <String, Map<String, dynamic>>{
            'headers': <String, dynamic>{
              '0': 'Name',
              '1': 'Lastname',
              '2': 'OS',
            },
            'rows': <String, dynamic>{
              // cells are represented using list of strings
              '0': ['Emil', 'Tobias', 'Linux'],
            },
          },
        },
      )
      ..insert('\n');

    expect(delta, expectedDelta);
  });

  test('Paragraph with colors', () {
    const html =
        '<p><span style="color:#F06292FF">This is just pink </span><br/><br/><span style="color:#4DD0E1FF">This is just blue</span></p>';

    final converter = HtmlToDelta();
    final delta = converter.convert(html);

    final expectedDelta = Delta()
      ..insert('This is just pink ', {"color": "#F06292FF"})
      ..insert('\n\n')
      ..insert("This is just blue", {"color": "#4DD0E1FF"})
      ..insert('\n');

    expect(delta, expectedDelta);
  });

  group('Attributes of <font>', () {
    const red = {'color': '#ff0000'};

    void expectAttributes(Map<String, Map<String, dynamic>?> cases) =>
        cases.forEach((html, attributes) {
          final operation = HtmlToDelta().convert(html).first;
          expect(operation.data.toString().trim(), 'A', reason: html);
          expect(operation.attributes, attributes, reason: html);
        });

    test('Set the format of the text', () {
      const cases = <String, Map<String, dynamic>?>{
        'color="#ff0000"': red,
        'color="ff0000"': red,
        'color=" RED "': red,
        'face="Arial"': {'font': 'Arial'},
        'face="\'Courier New\', monospace"': {
          'font': "'Courier New', monospace",
        },
        'size="0"': {'size': 'small'},
        'size="1"': {'size': 'small'},
        'size="2"': {'size': '13'},
        'size="3"': null,
        'size="4"': {'size': '18'},
        'size="5"': {'size': '24'},
        'size="6"': {'size': '32'},
        'size="7"': {'size': '48'},
        'size="12pt"': {'size': '48'},
        'size="+1"': {'size': '18'},
        'size="-1"': {'size': '13'},
        'size="+9"': {'size': '48'},
        'size="-9"': {'size': 'small'},
        'color="red" face="Arial" size="5"': {
          ...red,
          'font': 'Arial',
          'size': '24',
        },
      };
      cases.forEach((tagAttributes, attributes) {
        final font = '<font $tagAttributes>A</font>';
        expectAttributes({
          '<p>$font</p>': attributes,
          '<p><b>$font</b></p>': {'bold': true, ...?attributes},
          '<p><span $tagAttributes>A</span></p>': null,
        });
      });
    });

    test('Are ignored with an unknown value', () {
      for (final tagAttributes in [
        'color=""',
        'color="unknown"',
        // Not the opacity of CSS
        'color="#ff00"',
        'color="#ff000080"',
        'color="rgb(255,0,0)"',
        'face=" "',
        'face="Arial;color:red"',
        'face="Arial !important"',
        'size=""',
        'size="+"',
        'size="large"',
      ]) {
        expectAttributes({'<p><font $tagAttributes>A</font></p>': null});
      }
    });

    test('Lose to the style, win over the parent', () {
      const parent = 'style="color:#0000ff;font-size:30px"';
      expectAttributes({
        '<p><font color="blue" size="5" style="color:red">A</font></p>': {
          ...red,
          'size': '24',
        },
        '<p><font size="5" style="font-size:20px">A</font></p>': {'size': '20'},
        '<p><font size="5" style="font-size:invalid">A</font></p>': {
          'size': '24',
        },
        '<p $parent><font color="red" size="3">A</font></p>': red,
        '<p $parent><font color="red" style="color:inherit">A</font></p>': {
          'color': '#0000ff',
          'size': '30',
        },
        // Relative to 3, not to the parent
        '<p><font size="6"><font size="+1">A</font></font></p>': {'size': '18'},
      });
    });
  });
}
