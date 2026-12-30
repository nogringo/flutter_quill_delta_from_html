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
        ..insert('This is a paragraph example', {"size": "15", "font": "Tinos"})
        ..insert(
            '\n', {"align": "center", "direction": "rtl", "line-height": 1.5})
        ..insert('\n');

      expect(delta, expectedDelta);
    });

    test('Line height', () {
      const lineHeights = {
        'line-height: 1': 1.0,
        'line-height: 1.15': 1.15,
        'line-height: 1.25': 1.5,
        'line-height: 1.5': 1.5,
        'line-height: 2': 2.0,
        'line-height: 3': 2.0,
        'line-height: normal': 1.15,
        'line-height: 150%': 1.5,
        'line-height: 1.2em': 1.15,
        'line-height: 1.5px': 1.5,
        'font-size: 12px; line-height: 24px': 2.0,
        'line-height: 24px; font-size: 12px': 2.0,
        'font-size: 24px; line-height: 1.5rem': 1.0,
        'line-height: inherit': null,
      };
      lineHeights.forEach((style, lineHeight) {
        for (final tag in ['p', 'h1']) {
          final delta = HtmlToDelta().convert('<$tag style="$style">A</$tag>');

          final lineEnd = delta
              .toList()
              .firstWhere((op) => op.data.toString().endsWith('\n'));
          expect(delta.first.attributes?['line-height'], isNull, reason: style);
          expect(lineEnd.attributes?['line-height'], lineHeight, reason: style);
        }
      });
    });

    test('Line height in absolute units, with the font size of the element',
        () {
      const cases = {
        '<p style="line-height:24px">A</p>': 1.5,
        '<p style="line-height:18pt">A</p>': 1.5,
        '<p style="line-height:1.5rem">A</p>': 1.5,
        '<p style="font-size:32px;line-height:32px">A</p>': 1.0,
        '<p style="font-size:200%;line-height:32px">A</p>': 1.0,
        '<p style="font-size:1.5em;line-height:24px">A</p>': 1.0,
        '<p style="font-size:8px;line-height:16px">A</p>': 2.0,
        '<h1 style="line-height:32px">A</h1>': 1.0,
        '<h1 style="line-height:48px">A</h1>': 1.5,
        '<h1 style="line-height:24pt">A</h1>': 1.0,
        '<h1 style="line-height:3rem">A</h1>': 1.5,
        '<h1 style="line-height:1.5px">A</h1>': 1.5,
        '<h2 style="line-height:24px">A</h2>': 1.0,
        '<h1 style="font-size:medium;line-height:24px">A</h1>': 1.5,
        '<h1 style="font-size:inherit;line-height:24px">A</h1>': 1.5,
      };
      const inThirtyTwoPixels = {
        '<p style="line-height:32px">A</p>': 1.0,
        '<p style="line-height:48px">A</p>': 1.5,
        '<p style="line-height:3rem">A</p>': 1.5,
        '<p style="line-height:2">A</p>': 2.0,
        '<p style="font-size:inherit;line-height:32px">A</p>': 1.0,
        '<p style="font-size:medium;line-height:32px">A</p>': 2.0,
        '<p style="line-height:32px;font-size:50%">A</p>': 2.0,
        '<h1 style="line-height:64px">A</h1>': 1.0,
      };
      final all = {
        ...cases,
        for (final MapEntry(key: html, value: lineHeight)
            in inThirtyTwoPixels.entries)
          '<div style="font-size:32px">$html</div>': lineHeight,
      };
      all.forEach((html, lineHeight) {
        final lineEnd = HtmlToDelta()
            .convert(html)
            .toList()
            .firstWhere((op) => op.data.toString().endsWith('\n'));
        expect(lineEnd.attributes?['line-height'], lineHeight, reason: html);
      });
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

    test('Font sizes relative to the one of the parent', () {
      const cases = <String, String?>{
        '<p><span style="font-size:120%">A</span></p>': '19',
        '<p><span style="font-size:smaller">A</span></p>': '13',
        '<p><span style="font-size:larger">A</span></p>': '19',
        '<p><span style="font-size:75%">A</span></p>': '12',
        '<p><span style="font-size:50%">A</span></p>': 'small',
        '<p><span style="font-size:100%">A</span></p>': null,
        '<p><span style="font-size:1em">A</span></p>': null,
        '<p><span style="font-size:20px;font-size:1em">A</span></p>': null,
        '<p><span style="font-size:20px;font-size:x%">A</span></p>': '20',
        '<p><span style="font-size:120%"><b style="font-size:120%">A</b></span>'
            '</p>': '23',
        '<p style="font-size:120%">A</p>': '19',
        '<span style="font-size:120%">A</span>': '19',
        '<b style="font-size:120%">A</b>': '19',
        '<a style="font-size:120%">A</a>': '19',
        '<h1 style="font-size:100%">A</h1>': '16',
        '<h1 style="font-size:20px"><b style="font-size:1.5em">A</b></h1>':
            '30',
        '<h1><span style="font-size:50%">A</span></h1>': '16',
        '<h1><span style="font-size:100%">A</span></h1>': null,
        '<h2><span style="font-size:larger">A</span></h2>': '28',
        '<h3><span style="font-size:200%">A</span></h3>': '37',
        '<h4><span style="font-size:200%">A</span></h4>': '32',
        '<h5><span style="font-size:200%">A</span></h5>': '26',
        '<h6><span style="font-size:200%">A</span></h6>': '21',
        '<p style="font-size:15pt"><b style="font-size:1.5em">A</b></p>': '30',
        '<p style="font-size:large"><b style="font-size:200%">A</b></p>': '36',
        '<p style="font-size:1.5em"><b style="font-size:1.5em">A</b></p>': '36',
        '<p style="font-size:100px"><b style="font-size:57%">A</b></p>': '57',
      };
      const inTwentyPixels = <String, String?>{
        '<span style="font-size:150%">A</span>': '30',
        '<span style="font-size:1.5em">A</span>': '30',
        '<span style="font-size:0.75em">A</span>': '15',
        '<span style="font-size:1em">A</span>': '20',
        '<span style="font-size:100%">A</span>': '20',
        '<span style="font-size:smaller">A</span>': '16',
        '<span style="font-size:larger">A</span>': '24',
        '<span style="font-size:1.25rem">A</span>': '20',
        '<span style="font-size:30px;font-size:1em">A</span>': '20',
        '<i><span style="font-size:150%">A</span></i>': '30',
        '<a href="b" style="font-size:150%">A</a>': '30',
        '<span style="font-size:medium"><b style="font-size:150%">A</b></span>':
            '24',
        '<span style="font-size:medium"><b style="font-size:1.5em">A</b></span>':
            'large',
        '<span style="font-size:inherit"><b style="font-size:150%">A</b></span>':
            '30',
        '<span style="font-size:invalid"><b style="font-size:150%">A</b></span>':
            '30',
      };
      final all = {
        ...cases,
        for (final MapEntry(key: html, value: size) in inTwentyPixels.entries)
          for (final tag in ['p', 'span', 'h1'])
            '<$tag style="font-size:20px">$html</$tag>': size,
      };
      all.forEach((html, size) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes?['size'], size, reason: html);
      });
    });

    test('The sizes of Quill are kept in headings', () {
      const sizes = {'0.75em': 'small', '1.5em': 'large', '2.5em': 'huge'};
      sizes.forEach((value, size) {
        final html = '<h1><span style="font-size:$value">A</span></h1>';
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.attributes, {'size': size}, reason: html);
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
}
