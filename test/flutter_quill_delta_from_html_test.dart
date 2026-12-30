import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill_delta_from_html/parser/pullquote_block_example.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as dparser;

void main() {
  group('HtmlToDelta tests', () {
    test('Hexadecimal colors', () {
      const cases = {
        'color:#ff0000': {'color': '#ff0000'},
        'color:#f0a': {'color': '#ff00aa'},
        // CSS has the opacity last, Quill has it first
        'color:#f0a8': {'color': '#88ff00aa'},
        'color:#ff00aa80': {'color': '#80ff00aa'},
        'background-color:#f0a': {'background': '#ff00aa'},
        'color:#zzz': null,
        'color:#ff000': null,
        'color:#': null,
        'color:#f0a;color:#zzz': {'color': '#ff00aa'},
      };

      cases.forEach((style, attributes) {
        expect(
          HtmlToDelta().convert('<p><span style="$style">A</span></p>'),
          Delta()
            ..insert('A', attributes)
            ..insert('\n'),
          reason: style,
        );
      });
    });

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
    test('RGB and HSL colors', () {
      const cases = {
        'rgb(255, 0, 170)': '#FFFF00AA',
        'rgb(255 0 170)': '#FFFF00AA',
        'rgb(100%, 0%, 50%)': '#FFFF0080',
        'RGB(255, 0, 170)': '#FFFF00AA',
        'rgb(300, -5, 127.5)': '#FFFF0080',
        'rgba(255, 0, 170, 0.5)': '#80FF00AA',
        'rgba(255, 0, 170, 50%)': '#80FF00AA',
        'rgba(255, 0, 170, 2)': '#FFFF00AA',
        'rgba(255, 0, 170)': '#FFFF00AA',
        'rgb(255, 0, 170, 0.5)': '#80FF00AA',
        'rgb(255 0 170 / 50%)': '#80FF00AA',
        'hsl(210, 40%, 33%)': '#FF325476',
        'hsl(210deg 40% 33%)': '#FF325476',
        'hsl(570, 40%, 33%)': '#FF325476',
        'hsl(-150, 40%, 33%)': '#FF325476',
        'hsl(360, 150%, 50%)': '#FFFF0000',
        'hsl(0.5turn 100% 50%)': '#FF00FFFF',
        'hsla(210, 40%, 33%, 0.5)': '#80325476',
        'hsl(210 40% 33% / 50%)': '#80325476',
        'rgb(255, 0)': null,
        'rgb(255 0 170 0.5)': null,
        'rgb(255px, 0, 170)': null,
        'hsl(50%, 40%, 33%)': null,
      };

      cases.forEach((color, hex) {
        expect(
          HtmlToDelta().convert('<p><span style="color:$color">A</span></p>'),
          Delta()
            ..insert('A', hex == null ? null : {'color': hex})
            ..insert('\n'),
          reason: color,
        );
      });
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

    test('Strikethrough tags', () {
      for (final tag in ['s', 'del', 'strike']) {
        for (final html in [
          '<p>a <$tag>b</$tag></p>',
          '<div>a <$tag>b</$tag></div>',
          'a <$tag>b</$tag>',
        ]) {
          final delta = HtmlToDelta().convert(html);

          final expectedDelta = Delta()
            ..insert('a ')
            ..insert('b', {'strike': true})
            ..insert('\n');

          expect(delta, expectedDelta, reason: html);
        }
      }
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

    test('Style wins over the align attribute', () {
      const cases = {
        'align="center" style="text-align:left"': 'style="text-align:left"',
        'align="center" style="text-align:start"': 'style="text-align:start"',
        'align="center" style="padding-left:3em"':
            'style="text-align:center;padding-left:3em"',
        'align="center" dir="rtl" style="text-align:right"':
            'dir="rtl" style="text-align:right"',
      };

      for (final tag in ['p', 'h1']) {
        cases.forEach((attributes, expected) {
          expect(
            HtmlToDelta().convert('<$tag $attributes>A</$tag>'),
            HtmlToDelta().convert('<$tag $expected>A</$tag>'),
            reason: '<$tag $attributes>',
          );
        });
      }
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
        ..insert('This is a paragraph example 4', {"size": "16"})
        ..insert('\n');

      expect(deltaSmall, expectedDeltaSmall);
      expect(deltaLarge, expectedDeltaLarge);
      expect(deltaHuge, expectedDeltaHuge);
      expect(deltaCustom, expectedDeltaCustom);
    });

    test('Last value of a repeated padding wins', () {
      const cases = {
        'padding-left:3em;padding-left:0': '',
        'padding-left:3em;padding-left:0px': '',
        'padding-left:3em;padding-left:0cm': '',
        'padding-left:3em;padding-left:1px': '',
        'padding-left:3em;padding-left:inherit': '',
        'padding-right:3em;padding-right:0': '',
        'padding-left:0;padding-left:3em': 'padding-left:3em',
        'padding-left:3em;padding-left:6em': 'padding-left:6em',
        'padding-left:6em;padding-left:3em': 'padding-left:3em',
        // Browsers ignore invalid values
        'padding-left:3em;padding-left:invalid': 'padding-left:3em',
        'padding-left:3em;padding-left:-3em': 'padding-left:3em',
        'padding-left:3em;padding-left:5': 'padding-left:3em',
        // The other side keeps its own value
        'padding-left:3em;padding-right:0': 'padding-left:3em',
        'padding-right:3em;padding-left:0': 'padding-right:3em',
        'padding-left:3em;padding-right:6em;padding-right:0':
            'padding-left:3em',
        'padding-left:3em;padding-right:6em;padding-left:0':
            'padding-right:6em',
      };

      cases.forEach((style, expected) {
        expect(
          parseStyleAttribute('p', style),
          parseStyleAttribute('p', expected),
          reason: style,
        );
      });
      expect(
        HtmlToDelta()
            .convert('<p style="padding-left:3em;padding-left:0">A</p>'),
        HtmlToDelta().convert('<p>A</p>'),
      );
    });

    test('Font sizes in points', () {
      const sizes = {
        '9pt': '12',
        '9.75pt': '13',
        '10pt': '13',
        '10.5pt': '14',
        '11pt': '14',
        '12pt': '16',
        '15pt': '20',
        '18pt': '24',
        '24pt': '32',
        '72pt': '96',
      };
      for (final MapEntry(key: value, value: size) in sizes.entries) {
        expect(
          HtmlToDelta()
              .convert('<p><span style="font-size:$value">A</span></p>'),
          Delta()
            ..insert('A', {'size': size})
            ..insert('\n'),
          reason: value,
        );
      }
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

    test('Direction from inline styles', () {
      for (final tag in ['p', 'h1']) {
        final html = '<$tag style="direction:rtl; text-align:inherit">A</$tag>';
        final delta = HtmlToDelta().convert(html);

        expect(
          delta.toList()[1],
          Operation.insert('\n', {
            'direction': 'rtl',
            if (tag == 'h1') 'header': 1,
          }),
          reason: html,
        );
      }
    });

    test('Direction from inline styles keeps the alignment', () {
      const html = '<p style="text-align:center;direction:rtl">A</p>';
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'align': 'center', 'direction': 'rtl'})
        ..insert('\n');

      expect(HtmlToDelta().convert(html), expectedDelta);
    });

    test('Direction and alignment values unknown to Quill are ignored', () {
      for (final style in [
        'direction:ltr',
        'direction:inherit',
        'text-align:inherit',
        'text-align:start',
      ]) {
        expect(parseStyleAttribute('p', style), isEmpty, reason: style);
      }
    });

    test('End alignment is right in both directions', () {
      const right = {'align': 'right'};
      const cases = {
        'text-align:end': right,
        'text-align:center;text-align:end': right,
        'direction:rtl;text-align:end': {...right, 'direction': 'rtl'},
      };

      cases.forEach((style, attributes) {
        expect(parseStyleAttribute('p', style), attributes, reason: style);
      });
    });

    test('Last value of a repeated direction or alignment wins', () {
      const rtl = {'direction': 'rtl'};
      const center = {'align': 'center'};
      const cases = <String, Map<String, dynamic>>{
        'direction:rtl;direction:ltr': {},
        'direction:ltr;direction:rtl': rtl,
        'direction:rtl;direction:inherit': {},
        'direction:rtl;direction:invalid': rtl,
        'text-align:center;text-align:start': {},
        'text-align:center;text-align:inherit': {},
        'text-align:end;text-align:start': {},
        'text-align:start;text-align:center': center,
        'text-align:center;text-align:invalid': center,
        'text-align:center;direction:rtl;direction:ltr': center,
      };

      cases.forEach((style, attributes) {
        expect(parseStyleAttribute('p', style), attributes, reason: style);
      });
    });

    test('Direction is never set on inline text', () {
      for (final html in [
        '<span style="direction:rtl">A</span>',
        '<strong style="direction:rtl">A</strong>',
        '<p><span style="direction:rtl">A</span></p>',
      ]) {
        final attributes = HtmlToDelta().convert(html).first.attributes ?? {};
        expect(attributes, isNot(contains('direction')), reason: html);
      }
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
        'font-size: 48px; line-height: 72px': 1.5,
        'line-height: 72px; font-size: 48px': 1.5,
        'font-size: 24px; line-height: 1.5rem': 1.0,
        'line-height: inherit': null,
        'font-size: x-large; line-height: 24px': 1.0,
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
        '<p style="font-size:1.5em;line-height:18px">A</p>': 1.0,
        '<p style="font-size:2.5em;line-height:44px">A</p>': 2.0,
        '<p style="font-size:32px;font-size:inherit;line-height:24px">A</p>':
            1.5,
        '<p style="font-size:32px;font-size:medium;line-height:24px">A</p>':
            1.5,
        '<h1 style="line-height:32px">A</h1>': 1.0,
        '<h1 style="line-height:48px">A</h1>': 1.5,
        '<h1 style="line-height:24pt">A</h1>': 1.0,
        '<h1 style="line-height:3rem">A</h1>': 1.5,
        '<h1 style="line-height:1.5px">A</h1>': 1.5,
        '<h2 style="line-height:24px">A</h2>': 1.0,
      };
      const inThirtyTwoPixels = {
        '<p style="line-height:32px">A</p>': 1.0,
        '<p style="line-height:48px">A</p>': 1.5,
        '<p style="line-height:3rem">A</p>': 1.5,
        '<p style="line-height:2">A</p>': 2.0,
        '<p style="font-size:inherit;line-height:32px">A</p>': 1.0,
        '<p style="font-size:medium;line-height:32px">A</p>': 2.0,
        '<p style="line-height:32px;font-size:50%">A</p>': 2.0,
        '<h1 style="line-height:64px">A</h1>': 2.0,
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

    test('Line height in absolute units in nested blocks, lists and tables',
        () {
      const cases = {
        '<div style="line-height:32px"><h1>A</h1></div>': 1.0,
        '<div style="line-height:2rem"><h1>A</h1></div>': 1.0,
        '<div style="line-height:2"><h1>A</h1></div>': 2.0,
        '<div style="line-height:32px"><p>A</p></div>': 2.0,
        '<div style="line-height:32px"><p style="font-size:32px">A</p></div>':
            1.0,
        '<div style="line-height:32px"><p style="font:32px Arial">A</p></div>':
            null,
        '<div style="font-size:32px;line-height:32px"><p>A</p></div>': 1.0,
        '<div style="font-size:32px;line-height:32px"><p style="font-size:16px">'
            'A</p></div>': 2.0,
        '<div style="line-height:32px"><div style="font-size:32px"><p>A</p></div>'
            '</div>': 1.0,
        '<p style="font:32px/32px Arial">A</p>': 1.0,
        '<div style="font:32px/48px Arial"><p>A</p></div>': 1.5,
        '<div style="font-size:32px"><blockquote style="line-height:32px">A'
            '</blockquote></div>': 1.0,
        '<div style="font-size:32px"><ul><li style="line-height:32px">A</li></ul>'
            '</div>': 1.0,
        '<ul style="line-height:32px"><li style="font-size:32px">A</li></ul>':
            1.0,
        '<table style="font-size:32px"><tr><td style="line-height:32px">A</td>'
            '</tr></table>': 1.0,
        '<font size="6"><p style="line-height:32px">A</p></font>': 1.0,
      };
      cases.forEach((html, lineHeight) {
        final lineEnd = HtmlToDelta()
            .convert(html)
            .toList()
            .firstWhere((op) => op.data.toString().endsWith('\n'));
        expect(lineEnd.attributes?['line-height'], lineHeight, reason: html);
      });
    });

    test('Line height in `%` or `em` is inherited in pixels', () {
      const cases = {
        '<div style="line-height:200%"><h1>A</h1></div>': 1.0,
        '<div style="line-height:2em"><h1>A</h1></div>': 1.0,
        '<div style="line-height:300%"><h1>A</h1></div>': 1.5,
        '<div style="line-height:200%"><p>A</p></div>': 2.0,
        '<div style="line-height:1.15em"><p>A</p></div>': 1.15,
        '<div style="line-height:100%"><p style="font-size:8px">A</p></div>':
            1.0,
        '<div style="font-size:32px;line-height:1em"><p style="font-size:16px">'
            'A</p></div>': 2.0,
        '<div style="line-height:1em;font-size:200%"><p style="font-size:50%">A'
            '</p></div>': 2.0,
        '<div style="font-size:32px;line-height:1.5em"><p>A</p></div>': 1.5,
        '<div style="font-size:32px"><div style="line-height:1em">'
            '<p style="font-size:16px">A</p></div></div>': 2.0,
        '<div style="line-height:200%"><div style="font-size:32px"><p>A</p></div>'
            '</div>': 1.0,
        '<div style="line-height:200%"><p style="font-size:32px;'
            'line-height:inherit">A</p></div>': 1.0,
        '<div style="line-height:200%"><p style="font-size:32px;line-height:2em">'
            'A</p></div>': 2.0,
        '<div style="line-height:200%"><h1 style="line-height:invalid">A</h1>'
            '</div>': 1.0,
        '<div style="font:32px/100% Arial"><p style="font-size:16px">A</p></div>':
            2.0,
        '<ul style="line-height:2em"><li style="font-size:32px">A</li></ul>':
            1.0,
        '<table style="line-height:200%"><tr><td style="font-size:32px">A</td>'
            '</tr></table>': 1.0,
        '<div style="line-height:2em"><blockquote style="font-size:32px">A'
            '</blockquote></div>': 1.0,
        '<p style="font-size:0px;line-height:100%">A</p>': 1.0,
      };
      cases.forEach((html, lineHeight) {
        final lineEnd = HtmlToDelta()
            .convert(html)
            .toList()
            .firstWhere((op) => op.data.toString().endsWith('\n'));
        expect(lineEnd.attributes?['line-height'], lineHeight, reason: html);
      });
    });

    test('Line height with the largest font size of the line', () {
      const large = '<span style="font-size:32px">A</span>';
      const cases = {
        '<p style="line-height:32px">$large</p>': [1.0],
        '<p style="line-height:48px">$large</p>': [1.5],
        '<p style="line-height:2rem">$large</p>': [1.0],
        '<p style="line-height:200%">$large</p>': [1.0],
        '<p style="line-height:2em">$large</p>': [1.0],
        '<p style="line-height:2">$large</p>': [2.0],
        '<p style="line-height:32px">A $large A</p>': [1.0],
        '<p style="line-height:32px"><font size="6">A</font></p>': [1.0],
        '<p style="line-height:32px"><b><i>$large</i></b></p>': [1.0],
        '<p style="font-size:32px;line-height:32px">'
            '<span style="font-size:16px">A</span></p>': [2.0],
        '<p style="line-height:44px"><span class="ql-size-huge">A</span></p>': [
          2.0
        ],
        '<p style="line-height:32px">A<br>$large<br>A</p>': [2.0, 1.0, 2.0],
        '<p style="line-height:32px">$large<br><br>A</p>': [1.0, 2.0, 2.0],
        '<div style="line-height:32px">$large<p>A</p>$large</div>': [
          1.0,
          2.0,
          1.0,
        ],
        '<div style="line-height:32px"><p>$large</p></div>': [1.0],
        '<blockquote style="line-height:32px">$large</blockquote>': [1.0],
        '<h1 style="line-height:48px">'
            '<span style="font-size:48px">A</span></h1>': [1.0],
        '<ul style="line-height:32px"><li>$large</li><li>A</li></ul>': [
          1.0,
          2.0,
        ],
        '<ul style="line-height:32px"><li>A<br>$large</li></ul>': [2.0, 1.0],
        '<ul style="line-height:32px"><li>$large<ul><li>A</li></ul></li></ul>':
            [1.0, 2.0],
        '<table style="line-height:32px"><tr><td>$large</td></tr>'
            '<tr><td>A</td></tr></table>': [1.0, 2.0],
        // The cells share a line, but only one of them has a line height
        '<table><tr><td style="line-height:32px">$large</td><td>A</td></tr>'
            '</table>': <double>[],
      };
      cases.forEach((html, lineHeights) {
        expect(_lineHeightsOf(HtmlToDelta().convert(html)), lineHeights,
            reason: html);
      });
    });

    test('Text smaller than the default size does not raise the line height',
        () {
      const cases = {
        '<p style="font-size:12px;line-height:18px">A</p>': 1.0,
        '<p style="font-size:12px;line-height:24px">A</p>': 1.5,
        '<p style="font-size:8px;line-height:16px">A</p>': 1.0,
        '<p style="font-size:12px;line-height:150%">A</p>': 1.0,
        '<p style="font-size:12px;line-height:1.5">A</p>': 1.5,
        '<p style="line-height:18px"><span style="font-size:12px">A</span></p>':
            1.0,
        '<p style="line-height:16px"><span class="ql-size-small">A</span></p>':
            1.0,
        '<h1 style="font-size:24px;line-height:32px">A</h1>': 1.0,
        '<h1 style="font-size:medium;line-height:24px">A</h1>': 1.0,
        '<h1 style="line-height:32px"><span style="font-size:16px">A</span>'
            '</h1>': 1.0,
        '<h1 style="line-height:32px"><div style="font-size:16px">A</div></h1>':
            1.0,
        '<h6 style="line-height:16px">A</h6>': 1.0,
      };
      cases.forEach((html, lineHeight) {
        expect(_lineHeightsOf(HtmlToDelta().convert(html)), [lineHeight],
            reason: html);
      });
    });

    test('Line height with the font size of a custom block', () {
      final converter = HtmlToDelta(customBlocks: [_LargeText()]);
      const cases = {
        '<p style="line-height:32px"><large>A</large></p>': [1.0],
        '<p style="line-height:32px"><large>A</large><br>A</p>': [1.0, 2.0],
        '<ul style="line-height:32px"><li><large>A</large></li></ul>': [1.0],
      };
      cases.forEach((html, lineHeights) {
        expect(_lineHeightsOf(converter.convert(html)), lineHeights,
            reason: html);
      });
    });

    test('Line heights that cannot be read are ignored', () {
      const lineHeights = [
        '',
        ' !important',
        'invalid',
        'calc(1em + 10px)',
        'calc(var(--a) * 2)',
        '5vh',
        '1.2.3',
        '1.2.3px',
        '-1',
        '-1em',
        '-50%',
        '-24px',
      ];
      for (final lineHeight in lineHeights) {
        final style = 'line-height:$lineHeight';
        final cases = {
          '<p style="$style">A</p>': '<p>A</p>',
          '<p><span style="$style">A</span></p>': '<p>A</p>',
          '<h1 style="$style">A</h1>': '<h1>A</h1>',
          '<ul><li style="$style">A</li></ul>': '<ul><li>A</li></ul>',
          '<p style="line-height:2;$style">A</p>':
              '<p style="line-height:2">A</p>',
          '<p style="$style;line-height:2">A</p>':
              '<p style="line-height:2">A</p>',
          '<p style="line-height:2;line-height:initial;$style">A</p>':
              '<p>A</p>',
          '<div style="line-height:2"><p style="$style">A</p></div>':
              '<p style="line-height:2">A</p>',
        };

        cases.forEach((html, expected) {
          expect(
            HtmlToDelta().convert(html),
            HtmlToDelta().convert(expected),
            reason: html,
          );
        });
      }
      expect(
        parseStyleAttribute('p', 'line-height:2;line-height:var(--a)'),
        {'line-height': 1.0},
      );
      expect(parseStyleAttribute('p', 'line-height:0'), {'line-height': 1.0});
      expect(
          parseStyleAttribute('p', 'line-height:.5px'), {'line-height': 1.0});
    });

    test('The callback can read the line heights that the parser cannot', () {
      final values = <String>[];
      final attributes = parseStyleAttribute(
        'p',
        'line-height:3;line-height:calc(1em + 10px);line-height:invalid',
        onDetectLineheightCssVariable: (_, __, value) {
          values.add(value);
          return value.startsWith('calc') ? 1.5 : null;
        },
      );
      expect(attributes, {'line-height': 1.5});
      expect(values, ['invalid', 'calc(1em + 10px)']);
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

    test('Alignment and indentation are never set on inline text', () {
      for (final style in ['text-align:center', 'padding-left:48px']) {
        for (final html in [
          '<span style="$style">A</span>',
          '<strong style="$style">A</strong>',
          '<p><span style="$style">A</span></p>',
          '<h1><span style="$style">A</span></h1>',
        ]) {
          final attributes = HtmlToDelta().convert(html).first.attributes ?? {};
          expect(attributes, isNot(contains('align')), reason: html);
          expect(attributes, isNot(contains('indent')), reason: html);
        }
      }
    });

    test('Inline text keeps its other styles next to block styles', () {
      const style = 'text-align:center;padding-left:48px;font-style:italic';
      for (final html in [
        '<span style="$style">A</span>',
        '<u style="$style">A</u>',
        '<p><span style="$style">A</span></p>',
      ]) {
        expect(
          HtmlToDelta().convert(html).first.attributes,
          {'italic': true, if (html.startsWith('<u')) 'underline': true},
          reason: html,
        );
      }
    });

    test('Line keeps its own alignment and indentation around a span', () {
      const html =
          '<p style="text-align:right;padding-left:48px"><span style="text-align:center;padding-left:96px">A</span></p>';
      final ops = HtmlToDelta().convert(html).toList();

      expect(ops[0], Operation.insert('A'));
      expect(ops[1].attributes, containsPair('align', 'right'));
      expect(ops[1].attributes, contains('indent'));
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
        '<p><u style="text-decoration-line:none">A</u></p>': null,
        '<p><s style="text-decoration-line:underline">A</s></p>': underline,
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
        'text-decoration:underline;text-decoration-line:none': null,
        'text-decoration-line:underline;text-decoration:none': null,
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

    test('initial, unset and revert', () {
      const styles = {
        'color:#ff0000': {'color': '#ff0000'},
        'font-family:Arial': {'font': 'Arial'},
        'font-size:20px': {'size': '20'},
        'font-weight:bold': {'bold': true},
        'font-style:italic': {'italic': true},
        'font:italic bold 20px Arial': {
          'italic': true,
          'bold': true,
          'size': '20',
          'font': 'Arial',
        },
        // Browsers show the ones of the parent behind the text
        'background-color:#ff0000': {'background': '#ff0000'},
        'background:#ff0000': {'background': '#ff0000'},
        'text-decoration:underline': {'underline': true},
        'text-decoration-line:line-through': {'strike': true},
      };
      const bold = {'bold': true};
      final cases = <String, Map<String, dynamic>?>{
        '<p><b style="font-weight:initial">A</b></p>': null,
        '<p><b style="font-weight:unset">A</b></p>': null,
        '<p><b style="font-weight:revert">A</b></p>': bold,
        '<p><b style="font-weight:normal;font-weight:revert">A</b></p>': bold,
        '<b style="font-weight:normal;font-weight:revert">A</b>': bold,
        '<p><b><b style="font-weight:unset">A</b></b></p>': bold,
        '<p><i style="font-style:unset">A</i></p>': null,
        '<p><u style="text-decoration:unset">A</u></p>': null,
        '<p><u style="text-decoration:none;text-decoration:revert">A</u></p>': {
          'underline': true,
        },
        '<p><font color="red" style="color:revert">A</font></p>': null,
        '<p><span style="font-family:Unset">A</span></p>': null,
        '<p><span style="font-family:\'initial\'">A</span></p>': {
          'font': "'initial'",
        },
        '<p><span style="color:red !important;color:revert">A</span></p>': {
          'color': '#ff0000',
        },
        '<p><span style="color:unset !important;color:red">A</span></p>': null,
      };
      styles.forEach((style, attributes) {
        final property = style.split(':').first;
        final isInherited =
            !property.startsWith('background') && !property.startsWith('text');
        for (final keyword in ['initial', 'unset', 'revert', 'revert-layer']) {
          final reset = '$property:$keyword';
          cases.addAll({
            '<p><span style="$reset">A</span></p>': null,
            '<p><span style="$style;$reset">A</span></p>': null,
            '<span style="$style;$reset">A</span>': null,
            '<p style="$style;$reset">A</p>': null,
            '<p><span style="$reset;$style">A</span></p>': attributes,
            '<p style="$style"><span style="$reset">A</span></p>':
                keyword == 'initial' && isInherited ? null : attributes,
            '<p><span style="$style"><span style="$reset">A</span></span></p>':
                keyword == 'initial' && isInherited ? null : attributes,
          });
        }
      });

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('initial, unset and revert on blocks', () {
      const styles = {
        'color:#ff0000': 'color:#0000ff',
        'font-weight:bold': 'font-weight:normal',
        'direction:rtl': 'direction:ltr',
        'line-height:2': 'line-height:1',
        'text-align:center': 'text-align:right',
      };
      final cases = {
        for (final MapEntry(key: style, value: other) in styles.entries)
          for (final keyword in ['initial', 'unset', 'revert'])
            '<div style="$style"><p style="$other;${other.split(':').first}'
                    ':$keyword">A</p></div>':
                keyword == 'initial'
                    ? '<p>A</p>'
                    : '<div style="$style"><p>A</p></div>',
        for (final keyword in ['initial', 'unset', 'revert']) ...{
          '<p style="padding-left:3em;padding-left:$keyword">A</p>': '<p>A</p>',
          '<p style="line-height:$keyword">A</p>': '<p>A</p>',
        },
        '<p align="center" style="text-align:unset">A</p>': '<p>A</p>',
        '<center style="text-align:initial">A</center>': '<p>A</p>',
        '<center style="text-align:right;text-align:revert">A</center>':
            '<center>A</center>',
        '<p style="color:red"><a href="l" style="color:unset">A</a></p>':
            '<p style="color:red"><a href="l" style="color:inherit">A</a></p>',
        '<p style="color:red"><a href="l" style="color:revert">A</a></p>':
            '<p><a href="l">A</a></p>',
      };

      cases.forEach((html, sameAs) {
        expect(
          HtmlToDelta().convert(html),
          HtmlToDelta().convert(sameAs),
          reason: html,
        );
      });
    });

    test('all resets every property', () {
      const red = {'color': '#ff0000'};
      const bold = {'bold': true};
      final cases = <String, Map<String, dynamic>?>{
        for (final keyword in ['inherit', 'initial', 'unset', 'Unset']) ...{
          '<p><b style="all:$keyword">A</b></p>': null,
          '<b style="all:$keyword">A</b>': null,
          '<p><i style="all:$keyword">A</i></p>': null,
          '<p><u style="all:$keyword">A</u></p>': null,
          '<p><s style="all:$keyword">A</s></p>': null,
          '<p><sub style="all:$keyword">A</sub></p>': null,
          '<p><sup><sub style="all:$keyword">A</sub></sup></p>': {
            'script': 'super',
          },
          '<p><u><span style="all:$keyword">A</span></u></p>': {
            'underline': true,
          },
          '<p style="color:#ff0000"><b style="all:$keyword">A</b></p>':
              keyword == 'initial' ? null : red,
        },
        for (final keyword in ['inherit', 'initial', 'unset', 'revert']) ...{
          '<p><span style="color:#ff0000;font:italic bold 20px Arial;'
              'background:#00ff00;text-decoration:underline;all:$keyword">A'
              '</span></p>': null,
          '<p style="color:#ff0000;all:$keyword">A</p>': null,
          '<p><font color="red" style="all:$keyword">A</font></p>': null,
          '<p><span style="all:$keyword;color:#ff0000">A</span></p>': red,
          '<p><span style="color:#ff0000 !important;all:$keyword">A</span></p>':
              red,
          '<p><span style="all:$keyword !important;color:#ff0000">A</span></p>':
              null,
        },
        '<p><b style="font-weight:normal;all:revert">A</b></p>': bold,
        '<p><u style="text-decoration:none;all:revert">A</u></p>': {
          'underline': true,
        },
        '<p><sub style="all:revert">A</sub></p>': {'script': 'sub'},
        '<p><b style="all:normal">A</b></p>': bold,
      };

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('all on blocks, links and images', () {
      const cases = {
        '<div style="text-align:center"><p style="text-align:right;all:unset">A'
            '</p></div>': '<div style="text-align:center"><p>A</p></div>',
        '<div style="text-align:center"><p style="all:initial">A</p></div>':
            '<p>A</p>',
        '<p style="padding-left:3em;line-height:2;all:unset">A</p>': '<p>A</p>',
        '<p align="center" style="all:unset">A</p>': '<p>A</p>',
        '<p style="direction:rtl;all:unset">A</p>':
            '<p style="direction:rtl">A</p>',
        '<p dir="rtl" style="all:initial">A</p>': '<p dir="rtl">A</p>',
        '<p style="color:red"><a href="l" style="all:unset">A</a></p>':
            '<p style="color:red"><a href="l" style="color:inherit">A</a></p>',
        '<p style="color:red"><a href="l" style="all:revert">A</a></p>':
            '<p><a href="l">A</a></p>',
        '<img src="a.png" width="50" style="all:unset">': '<img src="a.png">',
        '<img src="a.png" width="50" style="width:initial">':
            '<img src="a.png">',
        '<img src="a.png" style="width:50px;margin:5px;all:revert">':
            '<img src="a.png">',
        '<img src="a.png" style="all:unset;width:50px">':
            '<img src="a.png" style="width:50px">',
      };

      cases.forEach((html, sameAs) {
        expect(
          HtmlToDelta().convert(html),
          HtmlToDelta().convert(sameAs),
          reason: html,
        );
      });
    });

    test('text-decoration and text-decoration-line replace each other', () {
      const cases = <String, Map<String, dynamic>?>{
        '<p><span style="text-decoration:underline;text-decoration-line:revert">'
            'A</span></p>': null,
        '<p><u style="text-decoration:none;text-decoration-line:revert">A</u>'
            '</p>': {'underline': true},
        '<p><u style="text-decoration-line:none;text-decoration:revert">A</u>'
            '</p>': {'underline': true},
      };

      cases.forEach((html, attributes) {
        expect(
          HtmlToDelta().convert(html).first.attributes,
          attributes,
          reason: html,
        );
      });
    });

    test('vertical-align', () {
      const sub = {'script': 'sub'};
      const superscript = {'script': 'super'};
      const cases = <String, Map<String, dynamic>?>{
        '<p><span style="vertical-align:super">A</span></p>': superscript,
        '<p><span style="vertical-align:sub">A</span></p>': sub,
        '<span style="vertical-align:super">A</span>': superscript,
        '<b style="Vertical-Align: SUB !important">A</b>': {
          'bold': true,
          'script': 'sub',
        },
        '<p><a href="l" style="vertical-align:super">A</a></p>': {
          'link': 'l',
          'script': 'super',
        },
        '<a href="l" style="vertical-align:super">A</a>': {
          'link': 'l',
          'script': 'super',
        },
        '<h1><span style="vertical-align:super">A</span></h1>': superscript,
        '<ul><li><span style="vertical-align:super">A</span></li></ul>':
            superscript,
        '<span style="vertical-align:super"><p>A</p></span>': superscript,
        '<p><span style="vertical-align:super"><i>A</i></span></p>': {
          'script': 'super',
          'italic': true,
        },
        '<p><span style="vertical-align:super">'
                '<span style="vertical-align:baseline">A</span></span></p>':
            superscript,
        '<p><sup><span style="vertical-align:sub">A</span></sup></p>': sub,
        '<p><sup style="vertical-align:sub">A</sup></p>': sub,
        '<p><sup style="vertical-align:baseline">A</sup></p>': null,
        '<p><sup style="vertical-align:invalid">A</sup></p>': superscript,
        '<p><span style="vertical-align:super;vertical-align:sub">A</span></p>':
            sub,
        '<p><span style="vertical-align:super;vertical-align:baseline">A'
            '</span></p>': null,
        '<p><span style="vertical-align:super;vertical-align:unset">A</span>'
            '</p>': null,
        '<p><span style="vertical-align:middle">A</span></p>': null,
        // These do not raise their text in browsers
        '<p style="vertical-align:super">A</p>': null,
        '<div style="vertical-align:super">A</div>': null,
        '<h1 style="vertical-align:super">A</h1>': null,
        '<ul><li style="vertical-align:super">A</li></ul>': null,
        '<table><tr><td style="vertical-align:super">A</td></tr></table>': null,
        '<table><tr><th style="vertical-align:sub">A</th></tr></table>': null,
      };

      cases.forEach((html, attributes) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('Position of <sup> and <sub> in reset style sheets', () {
      const sub = {'script': 'sub'};
      const superscript = {'script': 'super'};
      const cases = <String, Map<String, dynamic>?>{
        '<sup style="position:relative;vertical-align:baseline;top:-0.5em">A'
            '</sup>': superscript,
        '<sub style="position:relative;vertical-align:baseline;bottom:-0.25em">'
            'A</sub>': sub,
        '<sup style="VERTICAL-ALIGN:BASELINE;TOP:-5PX;POSITION:RELATIVE">A'
            '</sup>': superscript,
        '<sup style="vertical-align:unset;position:relative;top:-0.5em">A'
            '</sup>': superscript,
        '<sup style="vertical-align:baseline;position:relative;top:auto;'
            'bottom:0.5em">A</sup>': superscript,
        '<sup style="vertical-align:baseline;position:relative;top:-0.5em">'
            '<i>A</i></sup>': {'script': 'super', 'italic': true},
        '<sup style="vertical-align:baseline;position:relative;top:-0.5em;'
            'all:revert">A</sup>': superscript,
        // These are on the baseline in browsers
        '<sup style="vertical-align:baseline;position:relative">A</sup>': null,
        '<sup style="vertical-align:baseline;top:-0.5em">A</sup>': null,
        '<sup style="vertical-align:baseline;position:relative;top:0px">A'
            '</sup>': null,
        '<sup style="vertical-align:baseline;position:relative;top:0;'
            'bottom:0.5em">A</sup>': null,
        '<sup style="vertical-align:baseline;position:relative;top:-0.5em;'
            'top:0">A</sup>': null,
        '<sup style="vertical-align:baseline;position:relative;top:-0.5em;'
            'position:static">A</sup>': null,
        '<sup style="vertical-align:baseline;position:relative;top:-0.5em;'
            'all:unset">A</sup>': null,
      };

      cases.forEach((inline, attributes) {
        for (final html in [inline, '<p>$inline</p>', '<h1>$inline</h1>']) {
          final operation = HtmlToDelta().convert(html).first;
          expect(operation.data.toString().trim(), 'A', reason: html);
          expect(operation.attributes, attributes, reason: html);
        }
      });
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

    test('Relative font sizes in blocks, shorthands, classes and tags', () {
      const parent = 'style="font-size:20px"';
      const cases = <String, String?>{
        '<div $parent><p style="font-size:150%">A</p></div>': '30',
        '<div $parent><p style="font-size:1em">A</p></div>': '20',
        '<div $parent><div style="font-size:150%"><p style="font-size:50%">A'
            '</p></div></div>': '15',
        '<div $parent><h1 style="font-size:1em">A</h1></div>': '20',
        '<div $parent><h1><b style="font-size:50%">A</b></h1></div>': '20',
        '<ul $parent><li style="font-size:120%">A</li></ul>': '24',
        '<table $parent><tr><td style="font-size:150%">A</td></tr></table>':
            '30',
        '<p $parent><b style="font:150%/2 Arial">A</b></p>': '30',
        '<p $parent><b style="FONT-SIZE:1.5EM !important;font-size:10px">A</b>'
            '</p>': '30',
        '<p $parent><b style="font-size:initial"><i style="font-size:150%">A'
            '</i></b></p>': '24',
        '<p $parent><b style="font-size:unset"><i style="font-size:150%">A</i>'
            '</b></p>': '30',
        '<p><b class="ql-size-large"><i style="font-size:50%">A</i></b></p>':
            '12',
        '<p><font size="5"><b style="font-size:50%">A</b></font></p>': '12',
        '<h1><b class="ql-size-large">A</b></h1>': 'large',
        '<body $parent><p style="font-size:150%">A</p></body>': '24',
      };
      cases.forEach((html, size) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes?['size'], size, reason: html);
      });

      expect(
        HtmlToDelta().convert(
            '<div $parent><p style="font-size:160%;line-height:32px">A</p></div>'),
        Delta()
          ..insert('A', {'size': '32'})
          ..insert('\n', {'line-height': 1.0})
          ..insert('\n'),
      );
    });

    test('The default font size replaces the one of a heading', () {
      const cases = <String, String?>{
        '<h1 style="font-size:medium">A</h1>': '16',
        '<h1 style="font-size:initial">A</h1>': '16',
        '<h1 style="font-size:inherit">A</h1>': '16',
        '<h6 style="font-size:medium">A</h6>': '16',
        '<h1 style="font-size:20px;font-size:medium">A</h1>': '16',
        '<h1 style="font-size:medium;font-size:20px">A</h1>': '20',
        '<h1><span style="font-size:medium">A</span></h1>': '16',
        '<h1><span style="font-size:initial">A</span></h1>': '16',
        '<h1><span style="font-size:inherit">A</span></h1>': null,
        '<h1><i><span style="font-size:medium">A</span></i></h1>': '16',
        '<h1><a href="b" style="font-size:medium">A</a></h1>': '16',
        '<h1><span style="font-size:medium"><b style="font-size:100%">A</b>'
            '</span></h1>': '16',
        '<h1 style="font-size:20px"><b style="font-size:medium">A</b></h1>':
            '16',
        '<h1 style="font-size:20px"><b style="font-size:inherit">A</b></h1>':
            '20',
        '<h1 style="font-size:medium"><b style="font-size:inherit">A</b></h1>':
            '16',
        '<h1 style="font-size:medium"><b style="font-size:150%">A</b></h1>':
            '24',
        '<h1 style="font-size:initial"><b style="font-size:150%">A</b></h1>':
            '24',
        '<h1 style="font-size:inherit"><b style="font-size:150%">A</b></h1>':
            '24',
        '<p style="font-size:medium">A</p>': null,
        '<p><span style="font-size:medium">A</span></p>': null,
      };
      cases.forEach((html, size) {
        final operation = HtmlToDelta().convert(html).first;
        expect(operation.data.toString().trim(), 'A', reason: html);
        expect(operation.attributes?['size'], size, reason: html);
      });
    });

    test('The default font size in headings with blocks, shorthands and tags',
        () {
      const parent = 'style="font-size:20px"';
      const cases = <String, String?>{
        '<div $parent><h1 style="font-size:medium">A</h1></div>': '16',
        '<div $parent><h1 style="font-size:inherit">A</h1></div>': '20',
        '<div style="font-size:0.75em"><h1 style="font-size:inherit">A</h1>'
            '</div>': '12',
        '<h1><div style="font-size:medium">A</div></h1>': '16',
        '<ul><li><h1 style="font-size:medium">A</h1></li></ul>': '16',
        '<table><tr><td><h1 style="font-size:medium">A</h1></td></tr></table>':
            '16',
        '<h1 style="font-size:unset">A</h1>': '16',
        '<h1 style="font-size:revert">A</h1>': null,
        '<h1 style="all:unset">A</h1>': '16',
        '<h1 style="font:initial">A</h1>': '16',
        '<h1 style="font:medium Arial">A</h1>': '16',
        '<h1 style="FONT-SIZE:MEDIUM !important;font-size:20px">A</h1>': '16',
        '<h1><span style="font-size:unset">A</span></h1>': null,
        '<h1><font size="3">A</font></h1>': '16',
        '<span style="font-size:medium"><h1>A</h1></span>': null,
      };
      cases.forEach((html, size) {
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

    test('background and font shorthands', () {
      const red = {'background': '#ff0000'};
      const green = {'background': '#00ff00'};
      const arial = {'size': '20', 'font': 'Arial'};
      const boldArial = {...arial, 'bold': true};
      const cases = <String, Map<String, dynamic>?>{
        'background:#ff0000': red,
        'background:yellow;mso-highlight:yellow': {'background': '#ffff00'},
        'background:none repeat scroll 0% 0% rgb(255, 0, 0)': {
          'background': '#FFFF0000',
        },
        'background:#ff0000 url(a.png)': red,
        'background:url(https://a.b/c.png) center/cover #ff0000': red,
        "background:url('blue (1).png'), #ff0000": red,
        'background:url(blue)#ff0000': red,
        'background:linear-gradient(blue, rgb(0, 255, 0))': null,
        'background:none': null,
        'background-color:#00ff00;background:#ff0000': red,
        'background:#00ff00;background-color:#ff0000': red,
        'background:#ff0000;background:none': null,
        'background:#ff0000;background:transparent': null,
        'background:#ff0000;background:inherit': null,
        'background:#ff0000;background-color:transparent': null,
        'background:#ff0000;background:invalid': red,
        // The color is the fallback of the gradient
        'background:#00ff00;background:linear-gradient(blue, red)': green,
        'font:bold 20px Arial': boldArial,
        'font:italic small-caps bold condensed 20px Arial': {
          ...boldArial,
          'italic': true,
        },
        'font:400 20px Arial': arial,
        'font:oblique large Arial': {
          'size': '18',
          'font': 'Arial',
          'italic': true,
        },
        'font-size:30px;font:medium Arial': {'font': 'Arial'},
        "font:20px'Courier New', monospace": {
          'size': '20',
          'font': "'Courier New', monospace",
        },
        'font:20px 宋体': {'size': '20', 'font': '宋体'},
        'font:20px/2 Arial': {...arial, 'line-height': 2.0},
        'font:20px / 2 Arial': {...arial, 'line-height': 2.0},
        // The properties that it leaves out get their default value
        'font-weight:bold;font-style:italic;line-height:2;font:20px Arial':
            arial,
        'font:20px Arial;font-weight:bold': boldArial,
        'font:bold 20px/2 Arial;font:inherit': null,
        'font:bold': null,
        'font:20px': null,
        'font:Arial 20px': null,
        'font:20px / Arial': null,
        'font:caption': null,
      };

      cases.forEach((style, attributes) {
        final delta =
            HtmlToDelta().convert('<p><span style="$style">A</span></p>');
        expect(
          delta,
          Delta()
            ..insert('A', attributes)
            ..insert('\n'),
          reason: style,
        );
      });

      const nested = <String, Map<String, dynamic>?>{
        '<b style="font:20px Arial">A</b>': arial,
        '<b><b style="font:inherit">A</b></b>': {'bold': true},
        '<i><span style="font:bold 20px Arial">A</span></i>': boldArial,
        '<span style="background:#ff0000"><b style="background:none">A</b></span>':
            {...red, 'bold': true},
      };
      nested.forEach((html, attributes) {
        final operation = HtmlToDelta().convert('<p>$html</p>').first;
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('background and font shorthands in uppercase or with !important', () {
      const red = {'background': '#ff0000'};
      const boldArial = {'bold': true, 'size': '20', 'font': 'Arial'};
      const cases = {
        'BACKGROUND : RED': red,
        'FONT:BOLD 20PX Arial': boldArial,
        'FONT-SIZE: Large !important;font-size:30px': {'size': '18'},
        'font:600 20px Arial': boldArial,
        'background:#ff0000 !important;background:#0000ff': red,
        'background:#ff0000 !important;background-color:#0000ff': red,
        'font:bold 20px Arial !important;font-weight:normal': boldArial,
      };

      cases.forEach((style, attributes) {
        expect(
          HtmlToDelta().convert('<p><span style="$style">A</span></p>'),
          Delta()
            ..insert('A', attributes)
            ..insert('\n'),
          reason: style,
        );
      });
    });

    test('background and font shorthands of blocks', () {
      const parent = 'style="font:italic bold 30px/2 Courier"';
      const cases = {
        '<p style="background:#ff0000">A</p>':
            '<p style="background-color:#ff0000">A</p>',
        '<ul><li style="background:#ff0000">A</li></ul>':
            '<ul><li style="background-color:#ff0000">A</li></ul>',
        '<p style="font:bold 20px/1.5 Arial">A</p>':
            '<p style="font-weight:bold;font-size:20px;line-height:1.5;'
                'font-family:Arial">A</p>',
        '<div style="font:oblique large Arial"><p>A</p></div>':
            '<p style="font-style:italic;font-size:18px;font-family:Arial">A'
                '</p>',
        '<div style="font-size:30px"><p style="font-size:medium">A</p></div>':
            '<p>A</p>',
        '<div $parent><p>A</p></div>':
            '<p style="font-style:italic;font-weight:bold;font-size:30px;'
                'line-height:2;font-family:Courier">A</p>',
        '<div $parent><p style="font:20px Arial">A</p></div>':
            '<p style="font-size:20px;font-family:Arial">A</p>',
        '<div $parent><p style="font:20px Arial;font:inherit">A</p></div>':
            '<div $parent><p>A</p></div>',
      };

      cases.forEach((html, sameAs) {
        expect(
          HtmlToDelta().convert(html).toJson(),
          HtmlToDelta().convert(sameAs).toJson(),
          reason: html,
        );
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

    test('Content of a div in an item stays in the item', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li><div>A</div></li><li><div>B</div></li></ul>',
        '<ul><li><div><p>A</p></div></li><li><div><p>B</p></div></li></ul>',
        '<ul><li><div><div><p>A</p></div></div></li><li>B</li></ul>',
        '<ul><li><section><p>A</p></section></li><li>B</li></ul>',
        '<ul><li><div><p>A</p><p></p></div></li><li>B</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('List in a div of an item is nested', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'ordered', 'indent': 1})
        ..insert('C')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li>A<div><ol><li>B</li></ol></div></li><li>C</li></ul>',
        '<ul><li><div>A<ol><li>B</li></ol></div></li><li>C</li></ul>',
        '<ul><li><div><p>A</p><ol><li>B</li></ol></div></li><li>C</li></ul>',
        '<ul><li><p>A</p><div><div><ol><li>B</li></ol></div></div></li><li>C</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Only the first paragraph of an item is in the list', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B\nC')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li><div><p>A</p><p>B</p></div></li><li>C</li></ul>',
        '<ul><li><div><p>A</p></div><div><p>B</p></div></li><li>C</li></ul>',
        '<ul><li><p>A</p><p>B</p></li><li>C</li></ul>',
        '<ul><li><p>A</p> <p>B</p></li><li>C</li></ul>',
        '<ul><li><p>A</p>B</li><li>C</li></ul>',
        '<ul><li><div>A<p></p></div>B</li><li>C</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Only the first line of an item is in the list', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B\nC')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li>A<br>B</li><li>C</li></ul>',
        '<ul><li>A<br>B<br></li><li>C</li></ul>',
        '<ul><li>A<br>B<br> </li><li>C</li></ul>',
        '<ul><li><p>A<br>B</p></li><li>C</li></ul>',
        '<ul><li><p>A<br></p><p>B</p></li><li>C</li></ul>',
        '<ul><li><div>A<br>B</div></li><li>C</li></ul>',
        '<ul><li><span>A<br>B</span></li><li>C<br></li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
      expect(
        HtmlToDelta(replaceNormalNewLinesToBr: true)
            .convert('<ul><li>A\nB</li><li>C</li></ul>'),
        expectedDelta,
      );
    });

    test('Item with only a line break is empty', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li>A</li><li></li><li>B</li></ul>',
        '<ul><li>A</li><li><br></li><li>B</li></ul>',
        '<ul><li>A</li><li><p><br></p></li><li>B</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Line break before a nested list does not add a line', () {
      expect(
        HtmlToDelta().convert(
          '<ul><li>A<br><ul><li>B<br>C</li></ul></li><li>D</li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'bullet'})
          ..insert('B')
          ..insert('\n', {'list': 'bullet', 'indent': 1})
          ..insert('C\nD')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Text of an item in an indented document is in the list', () {
      const html = '''
<ul>
  <li>A
    <ul>
      <li>B</li>
    </ul>
  </li>
</ul>''';

      expect(
        HtmlToDelta().convertDocument(dparser.parse(html)).toList().take(4),
        (Delta()
              ..insert('A')
              ..insert('\n', {'list': 'bullet'})
              ..insert('B')
              ..insert('\n', {'list': 'bullet', 'indent': 1}))
            .toList(),
      );
    });

    test('Block styles of an item are on the line of the item', () {
      void expectLine(String content, Map<String, dynamic> attributes) {
        expect(
          HtmlToDelta().convert('<ul><li>$content</li></ul>'),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': 'bullet', ...attributes})
            ..insert('\n'),
          reason: content,
        );
      }

      expectLine('<p style="text-align:center">A</p>', {'align': 'center'});
      expectLine('<p dir="rtl">A</p>', {'direction': 'rtl'});
      expectLine('<p style="padding-left:3em">A</p>', {});
      expectLine('<h1>A</h1>', {'header': 1});
      expectLine('<h2 align="right">A</h2>', {'header': 2, 'align': 'right'});
      expectLine('<blockquote>A</blockquote>', {'blockquote': true});
    });

    test('Block after the text of an item is on its own line', () {
      void expectBlock(String block, [Map<String, dynamic>? attributes]) {
        expect(
          HtmlToDelta().convert('<ul><li>A$block</li><li>C</li></ul>'),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': 'bullet'})
            ..insert('B')
            ..insert('\n', attributes)
            ..insert('C')
            ..insert('\n', {'list': 'bullet'})
            ..insert('\n'),
          reason: block,
        );
      }

      expectBlock('<p>B</p>');
      expectBlock('<p style="text-align:center">B</p>', {'align': 'center'});
      expectBlock('<h1>B</h1>', {'header': 1});
      expectBlock('<blockquote>B</blockquote>', {'blockquote': true});
      expectBlock('<pre>B</pre>', {'code-block': true});
    });

    test('Code block of an item does not get the marker', () {
      expect(
        HtmlToDelta().convert(
          '<ul><li><pre>A</pre></li><li><pre>B</pre>C</li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'code-block': true})
          ..insert('B')
          ..insert('\n', {'code-block': true})
          ..insert('C')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Paragraphs around a list nested in an item are on their own line',
        () {
      expect(
        HtmlToDelta().convert(
          '<ul><li><div><p>A</p><p>B</p><ul><li>C</li></ul><p>D</p></div></li><li>E</li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'bullet'})
          ..insert('B\nC')
          ..insert('\n', {'list': 'bullet', 'indent': 1})
          ..insert('D\nE')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Lists nested in the same item have the same level', () {
      final nested = {'list': 'bullet', 'indent': 1};
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', nested)
        ..insert('C')
        ..insert('\n', nested)
        ..insert('D')
        ..insert('\n', nested)
        ..insert('E')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li>A<ul><li>B</li><li>C</li><li>D</li></ul></li><li>E</li></ul>',
        '<ul><li>A<ul><li>B</li></ul><ul><li>C</li></ul><ul><li>D</li></ul></li><li>E</li></ul>',
        '<ul><li>A<div><ul><li>B</li></ul></div><ul><li>C</li><li>D</li></ul></li><li>E</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Second list nested in an item keeps its type and its own levels', () {
      expect(
        HtmlToDelta().convert(
          '<ul><li>A<ul><li>B</li></ul>C<ol><li>D<ul><li>E</li></ul><ul><li>F</li></ul></li></ol></li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'bullet'})
          ..insert('B')
          ..insert('\n', {'list': 'bullet', 'indent': 1})
          ..insert('C\nD')
          ..insert('\n', {'list': 'ordered', 'indent': 1})
          ..insert('E')
          ..insert('\n', {'list': 'bullet', 'indent': 2})
          ..insert('F')
          ..insert('\n', {'list': 'bullet', 'indent': 2})
          ..insert('\n'),
      );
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

    test('The type of a checkbox is case-insensitive', () {
      for (final type in ['checkbox', 'CHECKBOX', 'Checkbox']) {
        expect(
          HtmlToDelta().convert(
            '<ul><li><input type="$type" checked>A</li><li><input type="$type">B</li></ul>',
          ),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': 'checked'})
            ..insert('B')
            ..insert('\n', {'list': 'unchecked'})
            ..insert('\n'),
          reason: type,
        );
      }
    });

    test('Each item of a checklist has its own state', () {
      const checked = '<input type="checkbox" checked>';
      const unchecked = '<input type="checkbox">';
      final cases = {
        '<ul><li>${checked}A</li><li>${unchecked}B</li><li>C</li></ul>': [
          'checked',
          'unchecked',
          'bullet',
        ],
        '<ol><li>A</li><li>${unchecked}B</li><li>${checked}C</li></ol>': [
          'ordered',
          'unchecked',
          'checked',
        ],
        '<ul><li data-checked="true">A</li><li>B</li><li data-checked="false">C</li></ul>':
            ['checked', 'bullet', 'unchecked'],
        '<ul><li data-checked="true">A</li><li>${unchecked}B</li><li>C</li></ul>':
            ['checked', 'unchecked', 'bullet'],
      };

      cases.forEach((html, states) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': states[0]})
            ..insert('B')
            ..insert('\n', {'list': states[1]})
            ..insert('C')
            ..insert('\n', {'list': states[2]})
            ..insert('\n'),
          reason: html,
        );
      });
    });

    test('Items of the lists of Quill keep their type and level', () {
      const ui = '<span class="ql-ui" contenteditable="false"></span>';
      final cases = <String, List<Map<String, dynamic>>>{
        '<ol><li data-list="ordered">${ui}A</li><li data-list="bullet" class="ql-indent-1">${ui}B</li><li data-list="checked">${ui}C</li></ol>':
            [
          {'list': 'ordered'},
          {'list': 'bullet', 'indent': 1},
          {'list': 'checked'},
        ],
        '<ul><li data-list="checked">A</li><li data-list="unchecked">B</li><li>C</li></ul>':
            [
          {'list': 'checked'},
          {'list': 'unchecked'},
          {'list': 'bullet'},
        ],
        '<ul><li>A</li><li class="ql-align-center ql-indent-2">B</li><li class="ql-indent-8">C</li></ul>':
            [
          {'list': 'bullet'},
          {'list': 'bullet', 'indent': 2, 'align': 'center'},
          {'list': 'bullet', 'indent': 5},
        ],
        '<ul><li data-list="checked">A<ul><li data-list="unchecked">B</li><li class="ql-indent-3">C</li></ul></li></ul>':
            [
          {'list': 'checked'},
          {'list': 'unchecked', 'indent': 1},
          {'list': 'bullet', 'indent': 3},
        ],
        '<ol><li data-list="other">A</li><li data-list="" class="ql-indent-0">B</li><li class="ql-indent-10">C</li></ol>':
            [
          {'list': 'ordered'},
          {'list': 'ordered'},
          {'list': 'ordered'},
        ],
      };

      cases.forEach((html, attributes) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A')
            ..insert('\n', attributes[0])
            ..insert('B')
            ..insert('\n', attributes[1])
            ..insert('C')
            ..insert('\n', attributes[2])
            ..insert('\n'),
          reason: html,
        );
      });
    });

    test('Items of the checklists of Quill 1 get the state of their list', () {
      final cases = <String, List<Map<String, dynamic>>>{
        '<ul data-checked="true"><li>A</li><li>B</li></ul><ul data-checked="false"><li class="ql-indent-1">C</li></ul>':
            [
          {'list': 'checked'},
          {'list': 'checked'},
          {'list': 'unchecked', 'indent': 1},
        ],
        '<ul data-checked="true"><li>A<ul><li>B</li></ul></li><li>C</li></ul>':
            [
          {'list': 'checked'},
          {'list': 'bullet', 'indent': 1},
          {'list': 'checked'},
        ],
        '<ul data-checked="true"><li data-checked="false">A</li><li><input type="checkbox">B</li><li data-list="bullet">C</li></ul>':
            [
          {'list': 'unchecked'},
          {'list': 'unchecked'},
          {'list': 'bullet'},
        ],
        '<ol data-checked="true"><li>A</li></ol><ol data-checked=""><li>B</li></ol><ul data-checked="other"><li>C</li></ul>':
            [
          {'list': 'checked'},
          {'list': 'ordered'},
          {'list': 'bullet'},
        ],
      };

      cases.forEach((html, attributes) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A')
            ..insert('\n', attributes[0])
            ..insert('B')
            ..insert('\n', attributes[1])
            ..insert('C')
            ..insert('\n', attributes[2])
            ..insert('\n'),
          reason: html,
        );
      });
    });

    test('Checkbox of a nested list does not change the parent item', () {
      const checked = '<input type="checkbox" checked>';
      const unchecked = '<input type="checkbox">';
      final cases = {
        '<ul><li>A<ul><li>${checked}B</li></ul></li><li>C</li></ul>': [
          'bullet',
          'checked',
          'bullet',
        ],
        '<ul><li>A<ul><li>${checked}B</li></ul></li><li>${unchecked}C</li></ul>':
            ['bullet', 'checked', 'unchecked'],
        '<ol><li>${checked}A<ul><li>B</li></ul></li><li>C</li></ol>': [
          'checked',
          'bullet',
          'ordered',
        ],
      };

      cases.forEach((html, states) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': states[0]})
            ..insert('B')
            ..insert('\n', {'list': states[1], 'indent': 1})
            ..insert('C')
            ..insert('\n', {'list': states[2]})
            ..insert('\n'),
          reason: html,
        );
      });
    });

    test('Item that only holds a nested list does not add a line', () {
      final cases = <String, List<Map<String, dynamic>>>{
        '<ul><li><ul><li>B</li></ul></li></ul>': [
          {'insert': 'B'},
          {
            'insert': '\n',
            'attributes': {'list': 'bullet', 'indent': 1}
          },
        ],
        '<ul><li>A</li><li> <!-- --> <ul><li>B</li></ul> </li></ul>': [
          {'insert': 'A'},
          {
            'insert': '\n',
            'attributes': {'list': 'bullet'}
          },
          {'insert': 'B'},
          {
            'insert': '\n',
            'attributes': {'list': 'bullet', 'indent': 1}
          },
        ],
        '<ul><li><ol><li><ul><li>C</li></ul></li><li>B</li></ol></li></ul>': [
          {'insert': 'C'},
          {
            'insert': '\n',
            'attributes': {'list': 'bullet', 'indent': 2}
          },
          {'insert': 'B'},
          {
            'insert': '\n',
            'attributes': {'list': 'ordered', 'indent': 1}
          },
        ],
      };
      cases.forEach((html, expected) {
        expect(
          HtmlToDelta().convert(html).toJson(),
          [
            ...expected,
            {'insert': '\n'}
          ],
          reason: html,
        );
      });
    });

    test('Text after the nested list that starts an item is in the list', () {
      final delta = HtmlToDelta()
          .convert('<ol><li><ul><li>B</li></ul>A</li><li>C</li></ol>');
      expect(delta.toJson(), [
        {'insert': 'B'},
        {
          'insert': '\n',
          'attributes': {'list': 'bullet', 'indent': 1}
        },
        {'insert': 'A'},
        {
          'insert': '\n',
          'attributes': {'list': 'ordered'}
        },
        {'insert': 'C'},
        {
          'insert': '\n',
          'attributes': {'list': 'ordered'}
        },
        {'insert': '\n'}
      ]);
    });

    test('Empty item with a nested list is kept', () {
      const nested = '<ul><li>B</li></ul>';
      final cases = {
        '<ul><li><p></p>$nested</li></ul>': 'bullet',
        '<ul><li><input type="checkbox" checked>$nested</li></ul>': 'checked',
        '<ul><li data-checked="false">$nested</li></ul>': 'unchecked',
        '<ul><li data-list="checked">$nested</li></ul>': 'checked',
        '<ul><li><ul></ul></li></ul>': 'bullet',
      };
      cases.forEach((html, type) {
        expect(
          HtmlToDelta().convert(html).toJson().first,
          {
            'insert': '\n',
            'attributes': {'list': type}
          },
          reason: html,
        );
      });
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

    test('Checkbox in a child of an item keeps the text in the list', () {
      const checkbox = '<input type="checkbox" checked>';
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'checked'})
        ..insert('B')
        ..insert('\n', {'list': 'checked'})
        ..insert('\n');

      for (final html in [
        '<ul><li><p>${checkbox}A</p></li><li><p>${checkbox}B</p></li></ul>',
        '<ul><li><div>${checkbox}A</div></li><li><div>${checkbox}B</div></li></ul>',
        '<ul><li><span>${checkbox}A</span></li><li><span>${checkbox}B</span></li></ul>',
        '<ul><li><label>$checkbox</label>A</li><li><label>$checkbox</label>B</li></ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('List nested after a checkbox in a paragraph is indented once', () {
      const checkbox = '<input type="checkbox" checked>';
      expect(
        HtmlToDelta().convert(
          '<ul><li><p>${checkbox}A</p><ul><li><p>${checkbox}B</p></li></ul></li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'checked'})
          ..insert('B')
          ..insert('\n', {'list': 'checked', 'indent': 1})
          ..insert('\n'),
      );
    });

    test('Checklist in a div of an item is nested', () {
      expect(
        HtmlToDelta().convert(
          '<ul><li>A<div><ul><li><input type="checkbox" checked>B</li></ul></div></li></ul>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'bullet'})
          ..insert('B')
          ..insert('\n', {'list': 'checked', 'indent': 1})
          ..insert('\n'),
      );
    });

    test('Tiptap task list', () {
      String task(bool isChecked, String content) =>
          '<li data-checked="$isChecked" data-type="taskItem">'
          '<label><input type="checkbox"${isChecked ? ' checked="checked"' : ''}><span></span></label>'
          '<div>$content</div></li>';
      String taskList(String tasks) => '<ul data-type="taskList">$tasks</ul>';

      expect(
        HtmlToDelta().convert(taskList(
          task(true, '<p>A</p>${taskList(task(false, '<p>B</p>'))}') +
              task(false, '<p>C</p>'),
        )),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'checked'})
          ..insert('B')
          ..insert('\n', {'list': 'unchecked', 'indent': 1})
          ..insert('C')
          ..insert('\n', {'list': 'unchecked'})
          ..insert('\n'),
      );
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

    test('List placed directly in another list is nested', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'ordered', 'indent': 1})
        ..insert('C')
        ..insert('\n', {'list': 'bullet', 'indent': 2})
        ..insert('D')
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('E')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      for (final html in [
        '<ul><li>A</li><ol><li>B</li><ul><li>C</li></ul></ol>'
            '<ul><li>D</li></ul><li>E</li></ul>',
        '<ul>\n <li>A</li>\n <ol>\n <li>B</li>\n <ul>\n <li>C</li>\n </ul>\n </ol>\n'
            ' <ul>\n <li>D</li>\n </ul>\n <li>E</li>\n</ul>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Empty item of a list placed directly in another list is kept', () {
      expect(
        HtmlToDelta().convert('<ul><ul><li></li></ul></ul>'),
        Delta()
          ..insert('\n', {'list': 'bullet', 'indent': 1})
          ..insert('\n'),
      );
    });

    test('Content of a list outside of its items is kept as plain lines', () {
      expect(
        HtmlToDelta().convert(
          '<ul>A <b>B</b><li>C</li><p>D</p><h1>E</h1>F<img src="i"></ul>',
        ),
        Delta()
          ..insert('A ')
          ..insert('B', {'bold': true})
          ..insert('\nC')
          ..insert('\n', {'list': 'bullet'})
          ..insert('D\nE')
          ..insert('\n', {'header': 1})
          ..insert('F')
          ..insert({'image': 'i'})
          ..insert('\n'),
      );
    });

    test('Spacing between the items of a list does not add a line', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'ordered'})
        ..insert('B')
        ..insert('\n', {'list': 'ordered'})
        ..insert('\n');

      for (final spacing in [
        '\n  ',
        '<br>',
        '<p><br></p>',
        '<p></p>',
        '&nbsp;'
      ]) {
        final html = '<ol>$spacing<li>A</li>$spacing<li>B</li>$spacing</ol>';
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Text after a nested list is on its own line', () {
      final converter = HtmlToDelta();
      final before = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'bullet', 'indent': 1});
      final after = Delta()
        ..insert('D')
        ..insert('\n', {'list': 'bullet'})
        ..insert('\n');

      expect(
        converter.convert('<ul><li>A<ul><li>B</li></ul>C</li><li>D</li></ul>'),
        before.concat(Delta()..insert('C\n')).concat(after),
      );
      expect(
        converter.convert('<ul><li>A<ul><li>B</li></ul> </li><li>D</li></ul>'),
        before.concat(after),
      );
    });

    test('Item without a list is a bullet', () {
      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'list': 'bullet'})
        ..insert('B')
        ..insert('\n', {'list': 'bullet', 'indent': 1})
        ..insert('C')
        ..insert('\n', {'list': 'checked'})
        ..insert('\n');

      for (final html in [
        '<li>A<ul><li>B</li></ul></li><li data-checked="true">C</li>',
        '<div><li>A<ul><li>B</li></ul></li><li data-checked="true">C</li></div>',
      ]) {
        expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
      }
    });

    test('Item with a checkbox and without a list is converted once', () {
      for (final html in [
        '<li><input type="checkbox" checked>A</li>',
        '<div><li><input type="checkbox" checked>A</li></div>',
      ]) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A')
            ..insert('\n', {'list': 'checked'})
            ..insert('\n'),
          reason: html,
        );
      }
    });

    test('Checkbox without a list does not repeat its text', () {
      for (final tag in ['div', 'p', 'span']) {
        final html = '<$tag><input type="checkbox">A</$tag>';
        expect(HtmlToDelta().convert(html), Delta()..insert('A\n'),
            reason: html);
      }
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

    test('Style with !important', () {
      const red = {'color': '#ff0000'};
      const cases = <String, Map<String, dynamic>>{
        'color:#ff0000 !important': red,
        'color:#ff0000!important': red,
        'color:#ff0000 ! IMPORTANT ;': red,
        'color:red !important': red,
        'background-color:#ff0000 !important': {'background': '#ff0000'},
        'font-family:Arial !important': {'font': 'Arial'},
        'font-size:20px !important': {'size': '20'},
        'line-height:1.5 !important': {'line-height': 1.5},
        'font-weight:bold !important': {'bold': true},
        'font-style:italic !important': {'italic': true},
        'text-decoration:underline !important': {'underline': true},
        // It wins over a later value without it
        'color:red !important;color:blue': red,
        'color:blue;color:red !important': red,
        'color:blue !important;color:red !important': red,
        'color:red !important;font-weight:bold': {...red, 'bold': true},
        'text-decoration:underline !important;text-decoration:none': {
          'underline': true,
        },
      };

      cases.forEach((style, attributes) {
        expect(
          HtmlToDelta().convert('<p><span style="$style">A</span></p>'),
          Delta()
            ..insert('A', attributes)
            ..insert('\n'),
          reason: style,
        );
      });
    });

    test('Block and image with !important', () {
      const cases = {
        '<p style="text-align:center !important">A</p>':
            '<p style="text-align:center">A</p>',
        '<p style="padding-left:3em !important">A</p>':
            '<p style="padding-left:3em">A</p>',
        '<p><b style="font-weight:normal !important">A</b></p>': '<p>A</p>',
        '<div style="color:red"><p style="color:inherit !important">A</p></div>':
            '<div style="color:red"><p>A</p></div>',
        '<div style="text-align:center"><p style="text-align:left !important">'
            'A</p></div>': '<p style="text-align:left">A</p>',
        '<img src="a.png" style="width:50px !important;height:20px;width:10px">':
            '<img src="a.png" style="height:20px;width:50px">',
      };

      cases.forEach((html, expected) {
        expect(
          HtmlToDelta().convert(html),
          HtmlToDelta().convert(expected),
          reason: html,
        );
      });
    });

    test('Uppercase styles', () {
      const cases = {
        '<p style="TEXT-ALIGN: CENTER">A</p>':
            '<p style="text-align:center">A</p>',
        '<p style="PADDING-LEFT: 3EM">A</p>':
            '<p style="padding-left:3em">A</p>',
        '<p style="LINE-HEIGHT: 24PX">A</p>':
            '<p style="line-height:24px">A</p>',
        '<p align="CENTER">A</p>': '<p align="center">A</p>',
        '<p dir="RTL">A</p>': '<p dir="rtl">A</p>',
        '<p><span style="FONT-WEIGHT: BOLD">A</span></p>':
            '<p><span style="font-weight:bold">A</span></p>',
        '<p><span style="FONT-STYLE: ITALIC">A</span></p>':
            '<p><span style="font-style:italic">A</span></p>',
        '<p><span style="TEXT-DECORATION: UNDERLINE">A</span></p>':
            '<p><span style="text-decoration:underline">A</span></p>',
        '<p><span style="FONT-SIZE: 20PX">A</span></p>':
            '<p><span style="font-size:20px">A</span></p>',
        '<p><span style="FONT-SIZE: 1.5EM">A</span></p>':
            '<p><span style="font-size:1.5em">A</span></p>',
        '<p><span style="FONT-FAMILY: INHERIT">A</span></p>': '<p>A</p>',
        '<p><span style="COLOR: RED">A</span></p>':
            '<p><span style="color:red">A</span></p>',
        '<img src="a.png" style="WIDTH: 50PX">':
            '<img src="a.png" style="width:50px">',
      };

      cases.forEach((html, expected) {
        expect(
          HtmlToDelta().convert(html),
          HtmlToDelta().convert(expected),
          reason: html,
        );
      });
    });

    test('Fonts, hex colors and CSS variables keep their case', () {
      expect(
        parseStyleAttribute('span', 'FONT-FAMILY : Open Sans; COLOR: #FF00aa'),
        {'font': 'Open Sans', 'color': '#FF00aa'},
      );

      String? variable;
      parseStyleAttribute(
        'p',
        'LINE-HEIGHT: VAR(--Line-Height, 24PX)',
        onDetectLineheightCssVariable: (_, __, value) {
          variable = value;
          return null;
        },
      );
      expect(variable, 'var(--Line-Height, 24px)');
    });

    test('Fonts that are empty or a CSS variable are ignored', () {
      const fonts = [
        '',
        ' !important',
        'var(--font)',
        'VAR(--font)',
        'var(--font, Arial)',
        'var(--font), Arial',
        'Arial, var(--font)',
      ];
      for (final font in fonts) {
        final style = 'font-family:$font';
        final cases = {
          '<p><span style="$style">A</span></p>': '<p>A</p>',
          '<p style="$style">A</p>': '<p>A</p>',
          '<ul><li style="$style">A</li></ul>': '<ul><li>A</li></ul>',
          '<p style="font-family:Tinos;$style">A</p>':
              '<p style="font-family:Tinos">A</p>',
          '<p style="font-family:Tinos"><span style="$style">A</span></p>':
              '<p style="font-family:Tinos">A</p>',
          '<div style="font-family:Tinos"><p style="$style">A</p></div>':
              '<p style="font-family:Tinos">A</p>',
        };

        cases.forEach((html, expected) {
          expect(
            HtmlToDelta().convert(html),
            HtmlToDelta().convert(expected),
            reason: html,
          );
        });
      }
      expect(
        parseStyleAttribute('span', 'font:20px var(--font)'),
        {'size': '20'},
      );
      expect(
        parseStyleAttribute('span', 'font-family:Varela Round'),
        {'font': 'Varela Round'},
      );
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

    test('Inline code', () {
      const html = '<p>run <code>ls</code> now</p>';

      expect(
        HtmlToDelta().convert(html),
        Delta()
          ..insert('run ')
          ..insert('ls', {'code': true})
          ..insert(' now\n'),
      );
    });

    test('Inline code does not split the line of its container', () {
      final line = Delta()
        ..insert('run ')
        ..insert('ls', {'code': true})
        ..insert(' now');

      for (final html in [
        '<div>run <code>ls</code> now</div>',
        '<span>run <code>ls</code> now</span>',
        'run <code>ls</code> now',
      ]) {
        expect(
          HtmlToDelta().convert(html),
          Delta.from(line)..insert('\n'),
          reason: html,
        );
      }
      expect(
        HtmlToDelta().convert('<ul><li>run <code>ls</code> now</li></ul>'),
        Delta.from(line)
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Inline code is combined with other formats', () {
      const html =
          '<p><code>a<strong>b</strong></code><a href="https://example.com"><code>c</code></a></p>';

      expect(
        HtmlToDelta().convert(html),
        Delta()
          ..insert('a', {'code': true})
          ..insert('b', {'code': true, 'bold': true})
          ..insert('c', {'code': true, 'link': 'https://example.com'})
          ..insert('\n'),
      );
    });

    test('Code next to an image or any inline tag is inline', () {
      for (final html in [
        '<div><img src="i"><code>A</code></div>',
        '<div><sup>1</sup> <code>A</code></div>',
        '<div><small>B</small> <code>A</code></div>',
      ]) {
        final code = HtmlToDelta()
            .convert(html)
            .toList()
            .firstWhere((op) => op.data == 'A');
        expect(code.attributes, {'code': true}, reason: html);
      }
    });

    test('Code without text around it is a code block', () {
      expect(
        HtmlToDelta().convert('<p>a</p><code>b</code><p>c</p>'),
        Delta()
          ..insert('a\nb')
          ..insert('\n', {'code-block': true})
          ..insert('c\n'),
      );
    });

    test('Code inside a pre tag has no inline format', () {
      for (final html in [
        '<pre><code>a</code></pre>',
        '<pre><span><code>a</code></span></pre>',
        '<div>text<pre><code>a</code></pre></div>',
      ]) {
        final ops = HtmlToDelta().convert(html).toList();
        expect(
          ops.where((op) => op.attributes?.containsKey('code') ?? false),
          isEmpty,
          reason: html,
        );
        expect(ops, contains(Operation.insert('\n', {'code-block': true})));
      }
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

    test('Every line of a block has its format', () {
      void expectLines(String tag, Map<String, dynamic> attributes) {
        final String name = tag.split(' ').first;
        void expectDelta(String content, Delta expected) {
          final String html = '<$tag>$content</$name>';
          expect(
            HtmlToDelta().convert(html),
            expected..insert('\n'),
            reason: html,
          );
        }

        expectDelta(
          'A<br>B',
          Delta()
            ..insert('A')
            ..insert('\n', attributes)
            ..insert('B')
            ..insert('\n', attributes),
        );
        expectDelta(
          '<b>A<br><br>B</b>C',
          Delta()
            ..insert('A', {'bold': true})
            ..insert('\n\n', attributes)
            ..insert('B', {'bold': true})
            ..insert('C')
            ..insert('\n', attributes),
        );
      }

      expectLines('h1', {'header': 1});
      expectLines('h2 align="right"', {'header': 2, 'align': 'right'});
      expectLines('blockquote', {'blockquote': true});
      expectLines('p style="text-align:center"', {'align': 'center'});
      expectLines('p style="padding-left:100%"', {'indent': 1});
      expectLines('p dir="rtl"', {'direction': 'rtl'});
    });

    test('Line break at the end of a block does not add a line', () {
      void expectLine(String html, String text, Map<String, dynamic> format) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert(text)
            ..insert('\n', format)
            ..insert('\n'),
          reason: html,
        );
      }

      expectLine('<h1>A<br></h1>', 'A', {'header': 1});
      expectLine('<h1><br></h1>', '', {'header': 1});
      expectLine('<h1></h1>', '', {'header': 1});
      expectLine('<blockquote>A<br></blockquote>', 'A', {'blockquote': true});
      expectLine('<p align="center">A<br></p>', 'A', {'align': 'center'});
      expectLine('<p align="center"><br></p>', '', {'align': 'center'});
    });

    test('Line break of the text does not get the inline format', () {
      expect(
        HtmlToDelta(replaceNormalNewLinesToBr: true)
            .convert('<h1><b>A\nB</b></h1>'),
        Delta()
          ..insert('A', {'bold': true})
          ..insert('\n', {'header': 1})
          ..insert('B', {'bold': true})
          ..insert('\n', {'header': 1})
          ..insert('\n'),
      );
    });

    test('Custom block keeps the format of its line in an aligned paragraph',
        () {
      expect(
        HtmlToDelta(customBlocks: [_CustomLine()])
            .convert('<p align="center"><custom text="A"></custom>B</p>'),
        Delta()
          ..insert('A')
          ..insert('\n', {'align': 'center', 'custom': true})
          ..insert('B')
          ..insert('\n', {'align': 'center'})
          ..insert('\n'),
      );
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

    test('Font weight', () {
      const fontWeights = {
        'bold': true,
        'bolder': true,
        '600': true,
        '700': true,
        '900': true,
        'normal': null,
        'lighter': null,
        '100': null,
        '400': null,
        '500': null,
        'var(--weight)': null,
      };
      fontWeights.forEach((weight, bold) {
        for (final html in [
          '<p style="font-weight:$weight">A</p>',
          '<p><span style="font-weight: $weight;">A</span></p>',
        ]) {
          final delta = HtmlToDelta().convert(html);

          expect(delta.first.attributes?['bold'], bold, reason: html);
        }
      });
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

    test('text-decoration-line', () {
      const underline = {'underline': true};
      const strike = {'strike': true};
      const cases = <String, Map<String, dynamic>?>{
        'underline': underline,
        'line-through': strike,
        'underline line-through': {...underline, ...strike},
        'overline': null,
        'none': null,
      };

      cases.forEach((value, attributes) {
        for (final html in [
          '<p><span style="text-decoration-line: $value;">A</span></p>',
          '<p style="text-decoration-line: $value;">A</p>',
        ]) {
          expect(
            HtmlToDelta().convert(html),
            Delta()
              ..insert('A', attributes)
              ..insert('\n'),
            reason: html,
          );
        }
      });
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
      ..insert('Emil\tTobias\tLinus')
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

  group('Tables', () {
    void expectDelta(
      String html,
      Delta expected, {
      bool transformTableAsEmbed = false,
    }) {
      final converter = HtmlToDelta();

      expect(
        converter.convert(html, transformTableAsEmbed: transformTableAsEmbed),
        expected,
        reason: html,
      );
      expect(
        converter.convertDocument(
          dparser.parse(html),
          transformTableAsEmbed: transformTableAsEmbed,
        ),
        expected,
        reason: 'convertDocument: $html',
      );
    }

    void expectText(String html, String expected) =>
        expectDelta(html, Delta()..insert(expected));

    test('Each row is on its own line, with a tab between its cells', () {
      expectText(
        '<table><tr><td>A</td><td>B</td></tr><tr><td>C</td><td>D</td></tr></table>',
        'A\tB\nC\tD\n',
      );
      expectText(
        '<table><caption>T</caption><colgroup><col><col></colgroup>'
            '<thead><tr><th>A</th><th>B</th></tr></thead>'
            '<tbody><tr><td>C</td><td>D</td></tr></tbody>'
            '<tfoot><tr><td>E</td><td>F</td></tr></tfoot></table>',
        'T\nA\tB\nC\tD\nE\tF\n',
      );
    });

    test('Whitespace of the source is not in the cells', () {
      expectText(
        '<table>\n  <tr>\n    <td>\n      A\n    </td>\n    <td>B</td>\n  </tr>\n'
            '  <tr>\n    <td>C</td>\n    <td>D</td>\n  </tr>\n</table>',
        'A\tB\nC\tD\n',
      );
    });

    test('Table is separated from what is next to it', () {
      const table = '<table><tr><td>B</td></tr></table>';

      expectText('<p>A</p>$table<p>C</p>', 'A\nB\nC\n');
      expectText('A${table}C', 'A\nB\nC\n');
      expectText('$table$table', 'B\nB\n');
      expectText('<p>A</p><p><br></p>$table', 'A\n\nB\n');
    });

    test('Empty cells keep their column, empty rows are skipped', () {
      expectText(
        '<table><tr><td></td><td>A</td><td><br></td></tr>'
            '<tr><td></td><td><br></td><td></td></tr>'
            '<tr><td>B</td><td></td><td>C</td></tr></table>',
        '\tA\t\nB\t\tC\n',
      );
      expectText(
        '<p>A</p><table><tr><td></td></tr></table><p>B</p>',
        'A\nB\n',
      );
    });

    test('Paragraph in a cell does not split the row', () {
      expectText(
        '<table><tr><th><p>A</p></th><th><p>B</p></th></tr>'
            '<tr><td><p>C</p></td><td><p>D</p></td></tr></table>',
        'A\tB\nC\tD\n',
      );
    });

    test('Cells keep their inline formats and images', () {
      expectDelta(
        '<table><tr><td><b>A</b></td><td><img src="i.png"></td><td><a href="l">B</a></td></tr></table>',
        Delta()
          ..insert('A', {'bold': true})
          ..insert('\t')
          ..insert({'image': 'i.png'})
          ..insert('\t')
          ..insert('B', {'link': 'l'})
          ..insert('\n'),
      );
    });

    test('Row is aligned only if all its cells are aligned alike', () {
      expectDelta(
        '<table><tr><td align="center">A</td></tr>'
        '<tr><td align="right">B</td><td align="right">C</td></tr>'
        '<tr><td align="left">D</td><td align="right">E</td></tr>'
        '<tr><td>F</td><td align="right">G</td></tr></table>',
        Delta()
          ..insert('A')
          ..insert('\n', {'align': 'center'})
          ..insert('B\tC')
          ..insert('\n', {'align': 'right'})
          ..insert('D\tE\nF\tG\n'),
      );
      expectDelta(
        '<table><tr><td align="center">A<br>B</td><td align="center">C</td></tr>'
        '<tr><td>D</td><td align="center">E<br>F</td></tr></table>',
        Delta()
          ..insert('A')
          ..insert('\n', {'align': 'center'})
          ..insert('B\tC')
          ..insert('\n', {'align': 'center'})
          ..insert('D\tE\nF\n'),
      );
    });

    test('Embed table is on its own line', () {
      expectDelta(
        '<p>A</p><table><tr><td>B</td></tr></table><p>C</p>',
        Delta()
          ..insert('A\n')
          ..insert({
            'table': {
              'headers': <String, dynamic>{},
              'rows': <String, dynamic>{
                '0': ['B'],
              },
            },
          })
          ..insert('\nC\n'),
        transformTableAsEmbed: true,
      );
    });
  });

  test('Paragraph with colors', () {
    const html =
        '<p><span style="color:#F06292FF">This is just pink </span><br/><br/><span style="color:#4DD0E1FF">This is just blue</span></p>';

    final converter = HtmlToDelta();
    final delta = converter.convert(html);

    final expectedDelta = Delta()
      ..insert('This is just pink ', {"color": "#FFF06292"})
      ..insert('\n\n')
      ..insert("This is just blue", {"color": "#FF4DD0E1"})
      ..insert('\n');

    expect(delta, expectedDelta);
  });

  group('Paragraph line breaks', () {
    void expectText(String html, String expected, {HtmlToDelta? converter}) {
      converter ??= HtmlToDelta();
      final expectedDelta = Delta()..insert(expected);

      expect(converter.convert(html), expectedDelta, reason: html);
      expect(
        converter.convertDocument(dparser.parse(html)),
        expectedDelta,
        reason: 'convertDocument: $html',
      );
    }

    test('Consecutive paragraphs are on their own line', () {
      expectText('<p>A</p><p>B</p>', 'A\nB\n');
      expectText('<div>A</div><p>B</p>', 'A\nB\n');
      expectText('<span>A</span><p>B</p>', 'A\nB\n');
    });

    test('Empty paragraph is a single blank line', () {
      expectText('<p>A</p><p><br></p><p>B</p>', 'A\n\nB\n');
      expectText('<p>A</p><p></p><p>B</p>', 'A\n\nB\n');
      expectText('<p>A</p><p><br></p>', 'A\n\n');
    });

    test('Paragraphs with inline styles', () {
      const html = '<p>A</p><p><br></p><p><b>x</b> B</p><p>C</p>';

      final expectedDelta = Delta()
        ..insert('A\n\n')
        ..insert('x', {'bold': true})
        ..insert(' B\nC\n');

      expect(HtmlToDelta().convert(html), expectedDelta);
    });

    test('Aligned paragraph keeps its own line', () {
      const html = '<p>A</p><p align="center">B</p><p>C</p>';

      final expectedDelta = Delta()
        ..insert('A\nB')
        ..insert('\n', {'align': 'center'})
        ..insert('C\n');

      expect(HtmlToDelta().convert(html), expectedDelta);
    });

    test('No extra line when the previous node already ends with one', () {
      expectText('<p>A<br></p><p>B</p>', 'A\nB\n');
      expectText('<div><p>A</p></div><p>B</p>', 'A\nB\n');
    });

    test('Ignored nodes do not add a line', () {
      expectText('<p>A</p><!-- comment --><p>B</p>', 'A\nB\n');
      expectText('<body><unknown></unknown><p>A</p></body>', 'A\n');
    });

    test('shouldInsertANewLine does not separate paragraphs twice', () {
      expectText(
        '<p>A</p><p>B</p>',
        'A\nB\n',
        converter: HtmlToDelta(shouldInsertANewLine: (name) => name == 'p'),
      );
    });

    test('blackNodesList keeps the line break after the text', () {
      expectText(
        '<p>A</p><p>B</p>',
        'A\nB\n',
        converter: HtmlToDelta(blackNodesList: ['p']),
      );
    });

    test('Text before a block is on its own line', () {
      expectText('A<div>B</div>', 'A\nB\n');
      expectText('A<p>B</p>', 'A\nB\n');
      expectText('A&nbsp;B<div>C</div>D<div>E</div>', 'A\u00a0B\nC\nD\nE\n');

      expect(
        HtmlToDelta().convert('A<h1>B</h1>'),
        Delta()
          ..insert('A\nB')
          ..insert('\n', {'header': 1})
          ..insert('\n'),
      );
      expect(
        HtmlToDelta().convert('A<ul><li>B</li></ul>'),
        Delta()
          ..insert('A\nB')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Text after a block is on its own line', () {
      expectText('<div>A</div>B', 'A\nB\n');
      expectText('<p>A</p>B', 'A\nB\n');
      expectText('<p>A</p><span>B</span>C', 'A\nBC\n');
      expectText('<p>A</p><!-- comment -->B', 'A\nB\n');

      expect(
        HtmlToDelta().convert('<div>A</div><b>B</b> C'),
        Delta()
          ..insert('A\n')
          ..insert('B', {'bold': true})
          ..insert(' C\n'),
      );
    });

    test('Text next to a block is not separated twice', () {
      expectText('A<br><div>B</div>', 'A\nB\n');
      expectText('<div>A<br></div>B', 'A\nB\n');
      expectText('A<div></div>B', 'A\nB\n');
      expectText('<div></div>A', 'A\n');
      expectText(
        'A<p>B</p>C',
        'A\nB\nC\n',
        converter: HtmlToDelta(shouldInsertANewLine: (name) => true),
      );
      expect(
        HtmlToDelta().convertDocument(
          dparser.parse('A\n  <div>B</div>\n  C'),
        ),
        Delta()..insert('A\nB\nC\n'),
      );
    });

    test('Each <br> after a block is a blank line', () {
      expectText('<p>A</p><br><p>B</p>', 'A\n\nB\n');
      expectText('<div>A</div><br><div>B</div>', 'A\n\nB\n');
      expectText('<p>A</p><br><br><p>B</p>', 'A\n\n\nB\n');
      expectText('<p>A</p><span><br></span><p>B</p>', 'A\n\nB\n');
      expectText('<p>A</p><!-- comment --><br><p>B</p>', 'A\n\nB\n');
      expectText('<p>A<br></p><br><p>B</p>', 'A\n\nB\n');
      expectText('<div>A</div><br>B', 'A\n\nB\n');
      expectText('<p>A</p><br>', 'A\n\n');

      expect(
        HtmlToDelta().convert('<h1>A</h1><br><p>B</p>'),
        Delta()
          ..insert('A')
          ..insert('\n', {'header': 1})
          ..insert('\nB\n'),
      );
    });

    test('<br> added by browsers when copying a block is not a blank line', () {
      const br = '<br class="Apple-interchange-newline">';

      expectText('<p>A</p>$br', 'A\n');
      expect(
        HtmlToDelta().convert('<b><p>A</p></b>$br'),
        Delta()
          ..insert('A', {'bold': true})
          ..insert('\n'),
      );
    });

    test('isBlockValidator decides what is separated from the text', () {
      expectText(
        'A<p>B</p>C<div>D</div>E',
        'A\nB\nCDE\n',
        converter: HtmlToDelta(isBlockValidator: (name) => name == 'p'),
      );
    });

    test('A checkbox in an inline tag does not split the line', () {
      const checkbox = '<input type="checkbox">';
      expectText('A <span>${checkbox}B</span> C', 'A B C\n');
      expectText('A <span>$checkbox</span>B', 'A B\n');
      expectText('A<p>${checkbox}B</p>C', 'A\nB\nC\n');

      expect(
        HtmlToDelta().convert('A <b>${checkbox}B</b> C'),
        Delta()
          ..insert('A ')
          ..insert('B', {'bold': true})
          ..insert(' C\n'),
      );
    });

    test('Image after a paragraph stays on its line', () {
      expect(
        HtmlToDelta().convert('<p>A</p><a href="x"><img src="i"></a>B'),
        Delta()
          ..insert('A')
          ..insert({'image': 'i'}, {'link': 'x'})
          ..insert('B\n'),
      );
    });
  });

  group('Indentation', () {
    test('Level exported by vsc_quill_delta_to_html is kept', () {
      for (var level = 1; level <= 5; level++) {
        for (final side in ['left', 'right']) {
          final html = '<p style="padding-$side:${level * 3.0}em">A</p>';
          final expectedDelta = Delta()
            ..insert('A')
            ..insert('\n', {'indent': level})
            ..insert('\n');

          expect(HtmlToDelta().convert(html), expectedDelta, reason: html);
        }
      }
    });

    test('Every unit uses the same level size', () {
      for (final value in ['6em', '6rem', '96px', '72pt', '6pc']) {
        expect(parseToIndent(value), 2, reason: value);
      }
    });

    test('Level is rounded and limited to five', () {
      expect(parseToIndent('16px'), 0);
      expect(parseToIndent('40px'), 1);
      expect(parseToIndent('30em'), 5);
    });
  });

  group('Line breaks of the HTML source', () {
    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) {
      converter ??= HtmlToDelta();

      expect(converter.convert(html), expected, reason: html);
      expect(
        converter.convertDocument(dparser.parse(html)),
        expected,
        reason: 'convertDocument: $html',
      );
    }

    test('Are a space inside a line', () {
      for (final html in [
        '<p>Hello\nworld</p>',
        '<p>Hello\r\nworld</p>',
        '<p>Hello  \n\n\t world</p>',
        '<p>Hello\n<!-- comment -->\nworld</p>',
        '<div>Hello\nworld</div>',
        'Hello\nworld',
      ]) {
        expectDelta(html, Delta()..insert('Hello world\n'));
      }
    });

    test('Are a single space around inline tags', () {
      final expected = Delta()
        ..insert('Hello ')
        ..insert('big', {'bold': true})
        ..insert(' world\n');

      for (final html in [
        '<p>Hello\n<b>big</b>\nworld</p>',
        '<p>Hello \n<b>\nbig</b>\n world</p>',
        '<p>Hello <b>\n  big</b><span>\n</span>world</p>',
      ]) {
        expectDelta(html, expected);
      }
    });

    test('Are a space around images and custom blocks', () {
      expectDelta(
        '<p>a\n<img src="x.png">\nb</p>',
        Delta()
          ..insert('a ')
          ..insert({'image': 'x.png'})
          ..insert(' b\n'),
      );
      expectDelta(
        '<p>a\n<span class="x"></span>\nb</p>',
        Delta()..insert('a @x b\n'),
        converter: HtmlToDelta(customBlocks: [_ClassBlock('x', '@x')]),
      );
    });

    test('Are ignored next to a <br> and between two blocks', () {
      expectDelta('<p>a\n<br>\nb</p>', Delta()..insert('a\nb\n'));
      expectDelta('<p>a</p>\n  <p>b</p>\n', Delta()..insert('a\nb\n'));
      expectDelta('<p>a</p> <p>b</p>', Delta()..insert('a\nb\n'));
    });

    test('Are ignored at the edges of a block', () {
      const html = '''
<ul>
  <li>
    a
    b
    <ul>
      <li><input type="checkbox">
        c</li>
    </ul>
  </li>
</ul>
<h1>
  d
</h1>
''';
      final text =
          HtmlToDelta().convert(html).toList().map((op) => op.data).join();

      expect(text, 'a b\nc\nd\n\n');
    });

    test('Other spaces are kept', () {
      expectDelta('<p>a  b </p>', Delta()..insert('a  b \n'));
      expectDelta('<p>a&nbsp;\nb</p>', Delta()..insert('a\u00A0 b\n'));
    });

    test('Are the lines of a <pre>', () {
      const codeBlock = {'code-block': true};
      final expected = Delta()
        ..insert('if x:')
        ..insert('\n', codeBlock)
        ..insert('  y')
        ..insert('\n\n', codeBlock)
        ..insert('z')
        ..insert('\n', codeBlock)
        ..insert('\n');

      for (final html in [
        '<pre>if x:\n  y\n\nz</pre>',
        '<pre><code>if x:\n  y\n\nz\n</code></pre>',
        '<pre>if x:<br>  y<br><br>z</pre>',
      ]) {
        expectDelta(html, expected);
      }
    });

    test('Are removed from the attributes', () {
      for (final replaceNormalNewLinesToBr in [false, true]) {
        final converter = HtmlToDelta(
          replaceNormalNewLinesToBr: replaceNormalNewLinesToBr,
        );
        expectDelta(
          '<img src="data:image/png;base64,AA\n  BB">',
          Delta()
            ..insert({'image': 'data:image/png;base64,AABB'})
            ..insert('\n'),
          converter: converter,
        );
        expectDelta(
          '<p style="font-family:A,\n B"><a href="https://x.y/\nz">a</a></p>',
          Delta()
            ..insert('a', {'font': 'A, B', 'link': 'https://x.y/z'})
            ..insert('\n'),
          converter: converter,
        );
      }
    });

    test('Are kept with replaceNormalNewLinesToBr', () {
      expectDelta(
        '<p>Hello\n<b>big</b>\n\nworld</p>',
        Delta()
          ..insert('Hello\n')
          ..insert('big', {'bold': true})
          ..insert('\n\nworld\n'),
        converter: HtmlToDelta(replaceNormalNewLinesToBr: true),
      );
    });

    test('convertDocument does not change the document', () {
      final document = dparser.parse(
        '<div><div>a\nb</div>\n<div>c</div></div>',
      );
      final String html = document.outerHtml;

      expect(
        HtmlToDelta().convertDocument(document),
        Delta()..insert('a b\nc\n'),
      );
      expect(document.outerHtml, html);
    });
  });

  group('Unsupported tags', () {
    void expectText(String html, String text) {
      expect(
        HtmlToDelta().convert(html),
        text.isEmpty ? Delta() : (Delta()..insert(text)),
        reason: html,
      );
    }

    test('Their content is kept', () {
      expectText('<article>A</article>', 'A\n');
      expectText('<unknown>A</unknown>', 'A\n');
      expectText('<section><p>A</p><p>B</p></section>', 'A\nB\n');
      expectText('<main><section><p>A</p></section><p>B</p></main>', 'A\nB\n');
      expectText('<unknown><p>A</p><p>B</p></unknown>', 'A\nB\n');
    });

    test('Supported tags inside them are converted', () {
      const html = '<article><h1>A</h1><p>B <b>C</b></p>'
          '<figure><img src="i"></figure></article>';

      final expectedDelta = Delta()
        ..insert('A')
        ..insert('\n', {'header': 1})
        ..insert('B ')
        ..insert('C', {'bold': true})
        ..insert('\n')
        ..insert({'image': 'i'})
        ..insert('\n');

      expect(HtmlToDelta().convert(html), expectedDelta);
    });

    test('Checklist inside them is kept', () {
      expect(
        HtmlToDelta().convert(
          '<section><ul><li><input type="checkbox" checked>A</li></ul></section>',
        ),
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'checked'})
          ..insert('\n'),
      );
    });

    test('Containers are on their own line', () {
      expectText('<p>A</p><section>B</section><p>C</p>', 'A\nB\nC\n');
      expectText('<header>A</header><footer>B</footer>', 'A\nB\n');
      expectText('<p>A</p><unknown><p>B</p></unknown><p>C</p>', 'A\nB\nC\n');
    });

    test('Containers without content do not add a line', () {
      expectText('<p>A</p><section></section><p>B</p>', 'A\nB\n');
      expectText('<p>A</p><hr><p>B</p>', 'A\nB\n');
    });

    test('Other tags stay in the line of text', () {
      expectText('A <small>B</small> C', 'A B C\n');
      expectText('<div>A <small>B</small> C</div>', 'A B C\n');

      expect(
        HtmlToDelta().convert('<mark style="color:#ff0000">A</mark> B'),
        Delta()
          ..insert('A', {'color': '#ff0000'})
          ..insert(' B\n'),
      );
      expect(
        HtmlToDelta().convert('<ul><li>A <label>B</label></li></ul>'),
        Delta()
          ..insert('A B')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Text that is not content is ignored', () {
      for (final html in [
        '<script>x</script>',
        '<style>x</style>',
        '<title>x</title>',
        '<template>x</template>',
        '<noscript><img src="x"></noscript>',
        '<iframe src="x">x</iframe>',
        '<svg><title>x</title></svg>',
        '<select><option>x</option><option>y</option></select>',
      ]) {
        expectText('<div></div>$html', '');
        expectText('<section>A$html</section>', 'A\n');
        expectText('<unknown>A$html</unknown>', 'A\n');
        expectText('<p>A$html</p>', 'A\n');
      }
      expect(
        HtmlToDelta().convert('<p><video src="v">x</video></p>'),
        Delta()
          ..insert({'video': 'v'})
          ..insert('\n'),
      );
    });
  });

  group('Custom blocks matching a supported tag', () {
    void expectDelta(
      String html,
      Delta expected, {
      required List<CustomHtmlPart> customBlocks,
    }) {
      final converter = HtmlToDelta(customBlocks: customBlocks);

      expect(converter.convert(html), expected, reason: html);
      expect(
        converter.convertDocument(dparser.parse(html)),
        expected,
        reason: 'convertDocument: $html',
      );
    }

    test('Default conversion is skipped', () {
      final customBlocks = [_ClassBlock('x', '[custom]\n')];

      expectDelta(
        '<p class="x">A</p><p>B</p>',
        Delta()..insert('[custom]\nB\n'),
        customBlocks: customBlocks,
      );
      expectDelta(
        '<h1 class="x">A</h1><p>B</p>',
        Delta()..insert('[custom]\nB\n'),
        customBlocks: customBlocks,
      );
    });

    test('Only the first matching custom block is used', () {
      expectDelta(
        '<p class="x y">A</p><p>B</p>',
        Delta()..insert('[x]\nB\n'),
        customBlocks: [_ClassBlock('x', '[x]\n'), _ClassBlock('y', '[y]\n')],
      );
    });

    test('Next block starts on its own line', () {
      final expected = Delta()
        ..insert('[custom]\nB')
        ..insert('\n', {'header': 1})
        ..insert('\n');

      for (final output in ['[custom]', '[custom]\n']) {
        expectDelta(
          '<p class="x">A</p><h1>B</h1>',
          expected,
          customBlocks: [_ClassBlock('x', output)],
        );
      }
    });

    test('Text next to a custom block starts on its own line', () {
      for (final output in ['[custom]', '[custom]\n']) {
        expectDelta(
          'A<p class="x">B</p>C',
          Delta()..insert('A\n[custom]\nC\n'),
          customBlocks: [_ClassBlock('x', output)],
        );
      }
    });

    test('A custom block can remove an element', () {
      final customBlocks = [_ClassBlock('x', '')];

      expectDelta(
        '<p class="x">A</p><p>B</p>',
        Delta()..insert('B\n'),
        customBlocks: customBlocks,
      );
      expectDelta('<p class="x">A</p>', Delta(), customBlocks: customBlocks);
    });
  });

  group('Custom blocks inside another element', () {
    void expectDelta(
      String html,
      Delta expected, {
      List<CustomHtmlPart>? customBlocks,
    }) {
      final converter = HtmlToDelta(
        customBlocks: customBlocks ?? [_TagBlock('mention')],
      );
      expect(converter.convert(html), expected, reason: html);
    }

    test('Are converted once in a line of text', () {
      const content = 'Hi <mention>Bob</mention>!';

      for (final html in [
        '<p>$content</p>',
        '<span>$content</span>',
        '<div>$content</div>',
        '<table><tr><td>$content</td></tr></table>',
      ]) {
        expectDelta(html, Delta()..insert('Hi @Bob!\n'));
      }
      expectDelta(
        '<b>$content</b>',
        Delta()
          ..insert('Hi @Bob!', {'bold': true})
          ..insert('\n'),
      );
      expectDelta(
        '<a href="https://a.b">$content</a>',
        Delta()
          ..insert('Hi @Bob!', {'link': 'https://a.b'})
          ..insert('\n'),
      );
    });

    test('Are converted in a heading, a quote and a list item', () {
      const content = 'Hi <mention>Bob</mention>!';

      void expectLine(String html, Map<String, dynamic> attributes) {
        expectDelta(
          html,
          Delta()
            ..insert('Hi @Bob!')
            ..insert('\n', attributes)
            ..insert('\n'),
        );
      }

      expectLine('<h1>$content</h1>', {'header': 1});
      expectLine('<blockquote>$content</blockquote>', {'blockquote': true});
      expectLine('<ul><li>$content</li></ul>', {'list': 'bullet'});
      expectLine('<ol><li><p>$content</p></li></ol>', {'list': 'ordered'});
    });

    test('Get the format of the tags around them', () {
      expectDelta(
        '<p>Hi <b>my <i>dear <mention>Bob</mention></i></b>!</p>',
        Delta()
          ..insert('Hi ')
          ..insert('my ', {'bold': true})
          ..insert('dear @Bob', {'bold': true, 'italic': true})
          ..insert('!\n'),
      );
    });

    test('Do not prevent the conversion of the other tags', () {
      expectDelta(
        '<p><span style="color:#ff0000">a</span> <a href="https://a.b">b</a>'
        '<br><img src="c.png"><mention>Bob</mention></p>',
        Delta()
          ..insert('a', {'color': '#ff0000'})
          ..insert(' ')
          ..insert('b', {'link': 'https://a.b'})
          ..insert('\n')
          ..insert({'image': 'c.png'})
          ..insert('@Bob\n'),
      );
    });

    test('Only the first matching custom block is used', () {
      for (final tag in ['p', 'div']) {
        expectDelta(
          '<$tag>Hi <mention>Bob</mention>!</$tag>',
          Delta()..insert('Hi @Bob!\n'),
          customBlocks: [
            _TagBlock('mention'),
            _TagBlock('mention', convertText: (text) => '#$text'),
          ],
        );
      }
    });

    test('Can remove an element', () {
      for (final html in [
        '<p>Hi<mention>Bob</mention>!</p>',
        '<div>Hi<mention>Bob</mention>!</div>',
        '<div><h1>Bob</h1>Hi!</div>',
      ]) {
        expectDelta(
          html,
          Delta()..insert('Hi!\n'),
          customBlocks: [
            _TagBlock('mention', convertText: (_) => ''),
            _TagBlock('h1', convertText: (_) => ''),
          ],
        );
      }
    });

    test('Are on their own line when they match a block of a div', () {
      for (final tag in ['p', 'h1']) {
        for (final lineEnd in ['', '\n']) {
          expectDelta(
            '<div><$tag>A</$tag>B</div>',
            Delta()..insert('@A\nB\n'),
            customBlocks: [
              _TagBlock(tag, convertText: (text) => '@$text$lineEnd'),
            ],
          );
        }
      }
    });

    test('Are converted in a container of a list item, and between items', () {
      final customBlocks = [_TagBlock('mention'), _TagBlock('section')];

      expectDelta(
        '<ul><li><div>Hi <mention>Bob</mention>!</div></li>'
        '<li>Hi <section>Bob</section>!</li></ul>',
        Delta()
          ..insert('Hi @Bob!')
          ..insert('\n', {'list': 'bullet'})
          ..insert('Hi @Bob!')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
        customBlocks: customBlocks,
      );
      expectDelta(
        '<ul><mention>Bob</mention><li>A</li></ul>',
        Delta()
          ..insert('@Bob\nA')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
        customBlocks: customBlocks,
      );
    });
  });

  group('Style of the elements that contain text or blocks (#20)', () {
    void expectDelta(String html, Delta expected) =>
        expect(HtmlToDelta().convert(html), expected, reason: html);

    test('Is set on the lines of the element', () {
      for (final (html, marker) in [
        ('<div style="text-align:center">A</div>', <String, dynamic>{}),
        ('<div align="center">A</div>', <String, dynamic>{}),
        ('<center>A</center>', <String, dynamic>{}),
        ('<section style="text-align:center">A</section>', <String, dynamic>{}),
        ('<ul><li style="text-align:center">A</li></ul>', {'list': 'bullet'}),
        ('<ul style="text-align:center"><li>A</li></ul>', {'list': 'bullet'}),
        (
          '<ul><li><div style="text-align:center">A</div></li></ul>',
          {'list': 'bullet'}
        ),
        (
          '<blockquote style="text-align:center">A</blockquote>',
          {'blockquote': true}
        ),
      ]) {
        expectDelta(
          html,
          Delta()
            ..insert('A')
            ..insert('\n', {'align': 'center', ...marker})
            ..insert('\n'),
        );
      }
    });

    test('Is set on the text of the element', () {
      expectDelta(
        '<div style="color:#ff0000;font-size:14px">A <b>B</b><br>C</div>',
        Delta()
          ..insert('A ', {'color': '#ff0000', 'size': '14'})
          ..insert('B', {'color': '#ff0000', 'size': '14', 'bold': true})
          ..insert('\n')
          ..insert('C', {'color': '#ff0000', 'size': '14'})
          ..insert('\n'),
      );
    });

    test('Is inherited by the blocks inside', () {
      const center = {'align': 'center'};
      expectDelta(
        '<div style="text-align:center">A<p>B</p><h1>C</h1>'
        '<ul><li>D<ul><li>E</li></ul></li></ul><br>F</div>',
        Delta()
          ..insert('A')
          ..insert('\n', center)
          ..insert('B')
          ..insert('\n', center)
          ..insert('C')
          ..insert('\n', {...center, 'header': 1})
          ..insert('D')
          ..insert('\n', {...center, 'list': 'bullet'})
          ..insert('E')
          ..insert('\n', {...center, 'list': 'bullet', 'indent': 1})
          ..insert('\n', center)
          ..insert('F')
          ..insert('\n', center)
          ..insert('\n'),
      );
    });

    test('Wins over the align and dir attributes', () {
      const right = 'align="center" style="text-align:right"';
      for (final (html, expected) in [
        ('<p $right>A</p>', '<p align="right">A</p>'),
        ('<div $right>A</div>', '<div align="right">A</div>'),
        ('<div $right><p>A</p></div>', '<div align="right"><p>A</p></div>'),
        ('<ul><li $right>A</li></ul>', '<ul><li align="right">A</li></ul>'),
        (
          '<blockquote $right>A</blockquote>',
          '<blockquote align="right">A</blockquote>'
        ),
        (
          '<table><tr><td $right>A</td></tr></table>',
          '<table><tr><td align="right">A</td></tr></table>'
        ),
        ('<p dir="ltr" style="direction:rtl">A</p>', '<p dir="rtl">A</p>'),
      ]) {
        expectDelta(html, HtmlToDelta().convert(expected));
      }
    });

    test('Can be replaced by the blocks inside', () {
      expectDelta(
        '<div dir="rtl" style="font-weight:bold;text-align:center">'
        '<p dir="ltr" style="font-weight:normal;text-align:left">A</p>'
        '<p style="text-align:inherit">B</p></div>',
        Delta()
          ..insert('A')
          ..insert('\n', {'align': 'left'})
          ..insert('B', {'bold': true})
          ..insert('\n', {'align': 'center', 'direction': 'rtl'})
          ..insert('\n'),
      );
    });

    test('Is not replaced by the invalid values of the blocks inside', () {
      for (final style in [
        'color:#ff0000',
        'direction:rtl',
        'font-size:20px',
        'font-style:italic',
        'font-weight:bold',
        'text-align:center',
      ]) {
        final String property = style.split(':').first;
        for (final value in ['invalid', 'var(--a)', '']) {
          expectDelta(
            '<div style="$style"><p style="$property:$value">A</p></div>',
            HtmlToDelta().convert('<div style="$style"><p>A</p></div>'),
          );
        }
      }
      for (final dir in ['invalid', '']) {
        expectDelta(
          '<div dir="rtl"><p dir="$dir">A</p></div>',
          HtmlToDelta().convert('<div dir="rtl"><p>A</p></div>'),
        );
      }
      expectDelta(
        '<center style="text-align:invalid">A</center>',
        HtmlToDelta().convert('<center>A</center>'),
      );
    });

    test('Is replaced by the values without an attribute', () {
      for (final (style, value) in [
        ('color:#ff0000', 'initial'),
        ('direction:rtl', 'ltr'),
        ('font-size:20px', 'medium'),
        ('font-style:italic', 'normal'),
        ('font-weight:bold', '400'),
        ('font-weight:bold', 'lighter'),
        ('font-weight:bold', 'normal'),
        ('font-weight:bold', 'normal;font-weight:invalid'),
        ('text-align:center', 'start'),
      ]) {
        final String property = style.split(':').first;
        expectDelta(
          '<div style="$style"><p style="$property:$value">A</p></div>',
          HtmlToDelta().convert('<p>A</p>'),
        );
      }
      for (final dir in ['ltr', 'LTR', 'auto']) {
        expectDelta(
          '<div dir="rtl"><p dir="$dir">A</p></div>',
          HtmlToDelta().convert('<p>A</p>'),
        );
      }
    });

    test('Does not pass the background and the padding to the blocks inside',
        () {
      expectDelta(
        '<div style="background-color:#ffff00;padding-left:48px">A<p>B</p></div>',
        Delta()
          ..insert('A', {'background': '#ffff00'})
          ..insert('\n', {'indent': 1})
          ..insert('B\n'),
      );
    });

    test('Does not change the level of a list item', () {
      expectDelta(
        '<ul style="padding-left:48px"><li style="padding-left:48px">A</li></ul>',
        Delta()
          ..insert('A')
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('Keeps the size of headings and the color of links', () {
      expectDelta(
        '<div style="color:#ff0000;font-size:14px"><h1>A</h1>'
        '<p><a href="b">B</a> <a href="c" style="color:#0000ff">C</a></p></div>',
        Delta()
          ..insert('A', {'color': '#ff0000'})
          ..insert('\n', {'header': 1})
          ..insert('B', {'size': '14', 'link': 'b'})
          ..insert(' ', {'color': '#ff0000', 'size': '14'})
          ..insert('C', {'size': '14', 'color': '#0000ff', 'link': 'c'})
          ..insert('\n'),
      );
    });

    test('A link keeps the color of an inline tag around it', () {
      const red = 'style="color:#ff0000"';
      const blue = 'style="color:#0000ff"';
      const link = {'link': 'l'};
      const redLink = {'link': 'l', 'color': '#ff0000'};
      final cases = <String, Map<String, dynamic>>{
        '<p><span $red><a href="l">A</a></span></p>': redLink,
        '<span $red><a href="l">A</a></span>': redLink,
        '<p><strong $red><em><a href="l">A</a></em></strong></p>': {
          'bold': true,
          'italic': true,
          ...redLink,
        },
        '<ul><li><span $red><a href="l">A</a></span></li></ul>': redLink,
        '<p $blue><span $red><a href="l">A</a></span></p>': redLink,
        '<span $red><p><a href="l">A</a></p></span>': redLink,
        '<span $red><a href="l"><p>A</p></a></span>': redLink,
        '<span $blue><p $red><a href="l">A</a></p></span>': link,
        '<p $red><span><a href="l">A</a></span></p>': link,
      };
      cases.forEach((html, attributes) {
        final Operation operation = HtmlToDelta().convert(html).first;
        expect(operation.data, 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('A block with inherit has the value of its parent', () {
      const styles = {
        'color:#ff0000': 'color:#0000ff',
        'font-family:Arial': 'font-family:Tinos',
        'font-size:20px': 'font-size:30px',
        'font-weight:bold': 'font-weight:normal',
        'font-style:italic': 'font-style:normal',
        'direction:rtl': 'direction:ltr',
        'line-height:2': 'line-height:1',
        'text-align:center': 'text-align:right',
      };
      final cases = {
        for (final MapEntry(key: style, value: other) in styles.entries)
          '<div style="$style"><p style="$other;${other.split(':').first}'
              ':inherit">A</p></div>': '<div style="$style"><p>A</p></div>',
        // It wins over the attributes
        '<div dir="rtl"><p dir="ltr" style="direction:inherit">A</p></div>':
            '<p dir="rtl">A</p>',
        '<div align="center"><p align="right" style="text-align:inherit">A</p>'
            '</div>': '<p align="center">A</p>',
      };

      cases.forEach((html, expected) {
        final delta = HtmlToDelta().convert(html);
        expect(delta, HtmlToDelta().convert(expected), reason: html);
        expect(delta, isNot(HtmlToDelta().convert('<p>A</p>')), reason: html);
      });
    });

    test('A link with color: inherit has the color of its block', () {
      const red = 'style="color:#ff0000"';
      const inherit = 'style="color:inherit"';
      const link = {'link': 'l'};
      const redLink = {'link': 'l', 'color': '#ff0000'};
      final cases = <String, Map<String, dynamic>>{
        '<p $red><a href="l" $inherit>A</a></p>': redLink,
        '<div $red><p><a href="l" $inherit>A</a></p></div>': redLink,
        '<div $red><a href="l" $inherit><p>A</p></a></div>': redLink,
        '<ul $red><li><a href="l" $inherit>A</a></li></ul>': redLink,
        '<p $red><a href="l" style="COLOR : Inherit !important">A</a></p>':
            redLink,
        '<p $red><a href="l" style="color:inherit;color:#0000ff">A</a></p>': {
          'link': 'l',
          'color': '#0000ff',
        },
        '<p $red><a href="l" style="background-color:inherit">A</a></p>': link,
        '<p $red><a href="l"><span $inherit>A</span></a></p>': link,
        '<p><a href="l" $inherit>A</a></p>': link,
      };
      cases.forEach((html, attributes) {
        final Operation operation = HtmlToDelta().convert(html).first;
        expect(operation.data, 'A', reason: html);
        expect(operation.attributes, attributes, reason: html);
      });
    });

    test('An anchor without href has the color of the text', () {
      for (final html in [
        '<p style="color:#ff0000"><a name="a">A</a></p>',
        '<div style="color:#ff0000"><a name="a"><p>A</p></a></div>',
      ]) {
        expect(
          HtmlToDelta().convert(html),
          Delta()
            ..insert('A', {'color': '#ff0000'})
            ..insert('\n'),
          reason: html,
        );
      }
    });

    test('Is not set on code blocks', () {
      expectDelta(
        '<div style="text-align:center;color:#ff0000"><pre>A</pre></div>',
        Delta()
          ..insert('A')
          ..insert('\n', {'code-block': true})
          ..insert('\n'),
      );
    });

    test('Applies to the cells of a table, unless it moves the table', () {
      expectDelta(
        '<div style="text-align:center"><table><tr><td>A</td><td>B</td></tr></table></div>',
        Delta()
          ..insert('A\tB')
          ..insert('\n', {'align': 'center'})
          ..insert('\n'),
      );
      expectDelta(
        '<table align="center"><tr><td>A</td><td>B</td></tr></table>',
        Delta()..insert('A\tB\n'),
      );
    });

    test('Does not add cells to an embedded table', () {
      final delta = HtmlToDelta().convert(
        '<table style="line-height:1.5"><tr><td>A</td><td align="center">B</td></tr></table>',
        transformTableAsEmbed: true,
      );

      expect(delta.first.data, {
        'table': {
          'headers': <String, dynamic>{},
          'rows': {
            '0': ['A', 'B'],
          },
        },
      });
    });

    test('Source indentation and empty paragraphs do not add lines', () {
      const center = {'align': 'center'};
      expectDelta(
        '<div style="text-align:center">\n  <p>A</p>\n  <p><br></p>\n  <p>B</p>\n</div>',
        Delta()
          ..insert('A')
          ..insert('\n\n', center)
          ..insert('B')
          ..insert('\n', center)
          ..insert('\n'),
      );
      expectDelta(
        '<div><p>A</p><p><br></p><p>B</p></div>',
        Delta()..insert('A\n\nB\n'),
      );
    });

    test('Is passed to the custom blocks', () {
      final converter = HtmlToDelta(customBlocks: [PullquoteBlock()]);
      final delta = converter.convert(
        '<div style="color:#ff0000"><pullquote data-author="J">A</pullquote></div>',
      );

      expect(delta.first.attributes, containsPair('color', '#ff0000'));
    });
  });

  group('Blocks inside another element (#35)', () {
    const quote = {'blockquote': true};
    const bullet = {'list': 'bullet'};
    const bold = {'bold': true};

    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) {
      converter ??= HtmlToDelta();
      expect(converter.convert(html), expected, reason: html);
      expect(
        converter.convertDocument(dparser.parse(html)),
        expected,
        reason: 'convertDocument: $html',
      );
    }

    void expectText(String html, String expected) =>
        expectDelta(html, Delta()..insert(expected));

    test('Are on their own line in a div', () {
      expectText('<div><div>A</div><div>B</div></div>', 'A\nB\n');
      expectText('<div>A<div>B</div>C</div>', 'A\nB\nC\n');
      expectText('<div>A<p>B</p>C</div>D', 'A\nB\nC\nD\n');
      expectText('<div>A<div></div>B</div>', 'A\nB\n');
      expectText('<div><section>A</section><p>B</p></div>', 'A\nB\n');
      expectText('<dl><dt>A</dt><dd>B</dd></dl>', 'A\nB\n');
      expectDelta(
        '<div>A<h1>B</h1>C<ul><li>D</li></ul>E</div>',
        Delta()
          ..insert('A\nB')
          ..insert('\n', {'header': 1})
          ..insert('C\nD')
          ..insert('\n', bullet)
          ..insert('E\n'),
      );
      expectDelta(
        '<div><div><img src="i"></div><div>A</div></div>',
        Delta()
          ..insert({'image': 'i'})
          ..insert('\nA\n'),
      );
    });

    test('Are not separated twice', () {
      expectText('<div><p>A</p><p><br></p><p>B</p></div>', 'A\n\nB\n');
      expectText(
          '<div><div>A</div><div><br></div><div>B</div></div>', 'A\n\nB\n');
      expectText('<div>A<br><div>B<br></div>C</div>', 'A\nB\nC\n');
      expectText('<div><p>A</p> <p>B</p> </div><p>C</p>', 'A\nB\nC\n');
      expectText(
        '<div>\n  <div>\n    A\n  </div>\n  <div>B</div>\n</div>',
        'A\nB\n',
      );
    });

    test('Non-breaking space is a blank line', () {
      expectText(
        '<div><div>A</div><div>&nbsp;</div><div>B</div></div>',
        'A\n\u00a0\nB\n',
      );
      expectDelta(
        '<ul><li><div>A</div><div>&nbsp;</div><div>B</div></li></ul>',
        Delta()
          ..insert('A')
          ..insert('\n', bullet)
          ..insert('\u00a0\nB\n'),
      );
    });

    test('Keep their format in a quote and a heading', () {
      expectDelta(
        '<blockquote><p>A</p><p><br></p><p>B</p>C</blockquote>',
        Delta()
          ..insert('A')
          ..insert('\n\n', quote)
          ..insert('B')
          ..insert('\n', quote)
          ..insert('C')
          ..insert('\n', quote)
          ..insert('\n'),
      );
      expectDelta(
        '<blockquote><h1>A</h1><p align="center">B</p>'
        '<ul><li>C</li></ul></blockquote>',
        Delta()
          ..insert('A')
          ..insert('\n', {...quote, 'header': 1})
          ..insert('B')
          ..insert('\n', {...quote, 'align': 'center'})
          ..insert('C')
          ..insert('\n', {...quote, ...bullet})
          ..insert('\n'),
      );
      expectDelta(
        '<blockquote dir="rtl"><p dir="ltr">A</p>B</blockquote>',
        Delta()
          ..insert('A')
          ..insert('\n', quote)
          ..insert('B')
          ..insert('\n', {...quote, 'direction': 'rtl'})
          ..insert('\n'),
      );
      expectDelta(
        '<h1><div>A</div><div>B</div></h1>',
        Delta()
          ..insert('A')
          ..insert('\n', {'header': 1})
          ..insert('B')
          ..insert('\n', {'header': 1})
          ..insert('\n'),
      );
    });

    test('Keep the format of the inline tags around them', () {
      expectDelta(
        '<b><p>A</p><p><br></p><p>B</p></b>',
        Delta()
          ..insert('A', bold)
          ..insert('\n\n')
          ..insert('B', bold)
          ..insert('\n'),
      );
      expectDelta(
        '<b>A<ul><li>B</li></ul></b>',
        Delta()
          ..insert('A', bold)
          ..insert('\n')
          ..insert('B', bold)
          ..insert('\n', bullet)
          ..insert('\n'),
      );
      expectDelta(
        '<a href="l"><div><p style="color:#ff0000">A</p></div></a>',
        Delta()
          ..insert('A', {'link': 'l', 'color': '#ff0000'})
          ..insert('\n'),
      );
      expectDelta(
        '<div style="color:#ff0000"><a href="l"><p>A</p></a></div>',
        Delta()
          ..insert('A', {'link': 'l'})
          ..insert('\n'),
      );
      expectDelta(
        '<span style="background-color:#ffff00"><div><p>A</p></div></span>',
        Delta()
          ..insert('A', {'background': '#ffff00'})
          ..insert('\n'),
      );
      expectDelta(
        '<b><p style="font-weight:normal">A</p><p>B</p></b>',
        Delta()
          ..insert('A\n')
          ..insert('B', bold)
          ..insert('\n'),
      );
      const none = 'style="text-decoration:none"';
      expectDelta('<u $none><p>A</p></u>', Delta()..insert('A\n'));
      expectDelta(
        '<u><s $none><p>A</p></s></u>',
        Delta()
          ..insert('A', {'underline': true})
          ..insert('\n'),
      );
      expectDelta(
        '<u style="text-decoration:line-through"><p $none>A</p></u>',
        Delta()
          ..insert('A', {'strike': true})
          ..insert('\n'),
      );
    });

    test('Inline tag around them does not split the line it starts in', () {
      final expected = Delta()
        ..insert('A ')
        ..insert('B', bold)
        ..insert('\n')
        ..insert('C', bold)
        ..insert('\n')
        ..insert('D', bold)
        ..insert(' E\n');

      expectDelta('A <b>B<p>C</p>D</b> E', expected);
      expectDelta('<div>A <b>B<p>C</p>D</b> E</div>', expected);
    });

    test('Text copied from Google Docs', () {
      expectDelta(
        '<b style="font-weight:normal;" id="docs-internal-guid-1">'
        '<h1 dir="ltr"><span style="font-weight:400">A</span></h1>'
        '<p dir="ltr"><span style="font-weight:700">B</span></p><br>'
        '<ul><li dir="ltr"><p dir="ltr"><span>C</span></p></li>'
        '<li dir="ltr"><p dir="ltr"><span>D</span></p></li></ul></b>',
        Delta()
          ..insert('A')
          ..insert('\n', {'header': 1})
          ..insert('B', bold)
          ..insert('\n\nC')
          ..insert('\n', bullet)
          ..insert('D')
          ..insert('\n', bullet)
          ..insert('\n'),
      );
    });

    test('Are on their own line in a list item', () {
      for (final html in [
        '<ul><li><p>A</p><p>B</p></li><li>C</li></ul>',
        '<ul><li><div>A</div><div>B</div></li><li>C</li></ul>',
        '<ul><li>A<div>B</div></li><li>C</li></ul>',
        '<ul><li><span>A<p>B</p></span></li><li>C</li></ul>',
      ]) {
        expectDelta(
          html,
          Delta()
            ..insert('A')
            ..insert('\n', bullet)
            ..insert('B\nC')
            ..insert('\n', bullet)
            ..insert('\n'),
        );
      }
    });

    test('Are on their own line in a cell', () {
      expectText(
        '<table><tr><td><p>A</p><p>B</p></td><td>C</td></tr></table>',
        'A\nB\tC\n',
      );
      expectText(
        '<table><tr><td><table><tr><td>A</td><td>B</td></tr></table></td><td>C</td></tr></table>',
        'A\tB\tC\n',
      );
      expectText(
        '<div><p>A</p><table><tr><td>B</td><td>C</td></tr></table>D</div>',
        'A\nB\tC\nD\n',
      );
      expectDelta(
        '<table><tr><td>A</td><td><h1>B</h1><p>C</p><ul><li>D</li><li>E</li></ul></td></tr></table>',
        Delta()
          ..insert('A\tB\nC\nD')
          ..insert('\n', bullet)
          ..insert('E')
          ..insert('\n', bullet)
          ..insert('\n'),
      );
      expect(
        HtmlToDelta()
            .convert(
              '<table><tr><td><p>A</p><p>B</p></td></tr></table>',
              transformTableAsEmbed: true,
            )
            .first
            .data,
        {
          'table': {
            'headers': <String, dynamic>{},
            'rows': {
              '0': ['A\nB'],
            },
          },
        },
      );
    });

    test('Are the lines of a code block', () {
      for (final html in [
        '<pre><div>A</div><div>  </div><div>B</div></pre>',
        '<pre><code><div>A</div><div>  </div><div>B</div></code></pre>',
      ]) {
        expectDelta(
          html,
          Delta()
            ..insert('A')
            ..insert('\n', {'code-block': true})
            ..insert('  ')
            ..insert('\n', {'code-block': true})
            ..insert('B')
            ..insert('\n', {'code-block': true})
            ..insert('\n'),
        );
      }
    });

    test('Custom block gets the format of the tags around it', () {
      expectDelta(
        '<b>A<div>B</div>C</b>',
        Delta()
          ..insert('A', bold)
          ..insert('\n')
          ..insert('@B', bold)
          ..insert('\n')
          ..insert('C', bold)
          ..insert('\n'),
        converter: HtmlToDelta(customBlocks: [_TagBlock('div')]),
      );
    });
  });

  group('Size and style of images and videos', () {
    const embeds = {
      '<img src="s" SIZE>': {'image': 's'},
      '<video src="s" SIZE></video>': {'video': 's'},
      '<video SIZE><source src="s"></video>': {'video': 's'},
      '<iframe class="ql-video" src="s" SIZE></iframe>': {'video': 's'},
    };

    void expectAttributes(String size, Map<String, dynamic>? attributes) {
      embeds.forEach((html, data) {
        final String embed = html.replaceFirst('SIZE', size);
        for (final wrapped in [
          embed,
          '<p>A $embed</p>',
          '<div>$embed</div>',
          '<ul><li>$embed</li></ul>',
          '<h1><i><b>$embed</b></i></h1>',
        ]) {
          final op = HtmlToDelta()
              .convert(wrapped)
              .toList()
              .singleWhere((op) => op.data is! String);
          expect(op.data, data, reason: wrapped);
          expect(op.attributes, attributes, reason: wrapped);
        }
      });
    }

    test('The width and height attributes are kept', () {
      expectAttributes(
        'width="300" height="200"',
        {'width': '300', 'height': '200'},
      );
      expectAttributes('width="50%"', {'width': '50%'});
      expectAttributes('HEIGHT="200"', {'height': '200'});
    });

    test('Missing or empty attributes are not added', () {
      expectAttributes('', null);
      expectAttributes('width="" height', null);
    });

    test('The size in the style wins over the attributes', () {
      final cases = <String, Map<String, dynamic>>{
        'width: 50px; height: 20px': {'style': 'width:50px;height:20px'},
        'width: 50px': {'style': 'width:50px', 'height': '200'},
        'max-width: 100%; height: auto': {
          'style': 'height:auto',
          'width': '300',
        },
        'margin: 5px': {
          'style': 'margin:5px',
          'width': '300',
          'height': '200',
        },
      };
      cases.forEach((style, attributes) {
        expectAttributes(
          'width="300" height="200" style="$style"',
          attributes,
        );
      });
    });

    test('The style is kept', () {
      expectAttributes(
        'style="width: 300px; height: 200px; margin: 5px"',
        {'style': 'width:300px;height:200px;margin:5px'},
      );
      expectAttributes(
        'style="width: 50%; color: red"',
        {'style': 'width:50%'},
      );
    });

    test('A style without a supported property is not added', () {
      expectAttributes('style=""', null);
      expectAttributes('style="max-width: 100%"', null);
      expectAttributes(
        'width="300" style="max-width: 100%"',
        {'width': '300'},
      );
    });
  });

  group('Link and alternative text of images', () {
    const image = {'image': 's'};

    void expectImage(String html, Map<String, dynamic>? attributes) {
      final op = HtmlToDelta()
          .convert(html)
          .toList()
          .singleWhere((op) => op.data is! String);
      expect(op.data, image, reason: html);
      expect(op.attributes, attributes, reason: html);
    }

    test('The link is kept', () {
      for (final html in [
        '<a href="l"><img src="s"></a>',
        '<p><a href="l"><img src="s"></a></p>',
        '<p><a href="l"><b><img src="s"></b></a></p>',
        '<p><b><a href="l"><img src="s"></a></b></p>',
        '<h1><a href="l"><img src="s"></a></h1>',
        '<ul><li><a href="l"><img src="s"></a></li></ul>',
        '<a href="l"><p><img src="s"></p></a>',
        '<div><a href="l"><div><img src="s"></div></a></div>',
        '<table><tr><td><a href="l"><img src="s"></a></td></tr></table>',
      ]) {
        expectImage(html, {'link': 'l'});
      }
    });

    test('The link is the same on the text next to the image', () {
      expect(
        HtmlToDelta().convert('<p><a href="l">A <img src="s"></a> B</p>'),
        Delta()
          ..insert('A ', {'link': 'l'})
          ..insert(image, {'link': 'l'})
          ..insert(' B\n'),
      );
    });

    test('The link of another part of the line is not added', () {
      expectImage('<p><a href="l">A</a><img src="s"></p>', null);
      expectImage('<p><a><img src="s"></a></p>', null);
    });

    test('The alternative text is kept', () {
      for (final html in [
        '<img src="s" alt="A &quot;b&quot; &amp; c">',
        '<p>A <img src="s" alt="A &quot;b&quot; &amp; c"></p>',
      ]) {
        expectImage(html, {'alt': 'A "b" & c'});
      }
    });

    test('An empty alternative text is not added', () {
      expectImage('<img src="s" alt="">', null);
      expectImage('<p><img src="s" alt></p>', null);
    });

    test('Are kept with the size and the style', () {
      expectImage(
        '<p><a href="l"><img src="s" alt="A" width="3" style="margin: 5px"></a></p>',
        {'link': 'l', 'alt': 'A', 'width': '3', 'style': 'margin:5px'},
      );
    });
  });

  group('Videos of Quill', () {
    const video = {'video': 'https://v'};
    const iframe =
        '<iframe class="ql-video" frameborder="0" allowfullscreen="true" src="https://v"></iframe>';

    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) {
      for (final wrapped in [html, '<div>$html</div>']) {
        expect(
          (converter ?? HtmlToDelta()).convert(wrapped),
          expected,
          reason: wrapped,
        );
      }
    }

    test('Are on their own line', () {
      for (final html in [
        '<p>A</p>$iframe<p>B</p>',
        '<p>A</p>\n$iframe\n<p>B</p>',
        '<p>A</p><p>$iframe</p><p>B</p>',
        '<p>A$iframe</p><p>B</p>',
        'A${iframe}B',
      ]) {
        expectDelta(
          html,
          Delta()
            ..insert('A\n')
            ..insert(video)
            ..insert('\nB\n'),
        );
      }
      expectDelta(
        '$iframe$iframe',
        Delta()
          ..insert(video)
          ..insert('\n')
          ..insert(video)
          ..insert('\n'),
      );
      expectDelta(
        '<ul><li>$iframe</li></ul>',
        Delta()
          ..insert(video)
          ..insert('\n', {'list': 'bullet'})
          ..insert('\n'),
      );
    });

    test('A line break right after them ends their line', () {
      // The HTML of `vsc_quill_delta_to_html` for these Deltas
      expectDelta(
        '$iframe<p><br/></p>',
        Delta()
          ..insert(video)
          ..insert('\n'),
      );
      expectDelta(
        '<p>A</p>$iframe<p><br/>B</p>',
        Delta()
          ..insert('A\n')
          ..insert(video)
          ..insert('\nB\n'),
      );
      expectDelta(
        '$iframe<p class="ql-align-center"><br/></p><p>B</p>',
        Delta()
          ..insert(video)
          ..insert('\n', {'align': 'center'})
          ..insert('B\n'),
      );
    });

    test('Keep their alignment', () {
      for (final html in [
        iframe.replaceFirst('ql-video', 'ql-video ql-align-center'),
        '<p style="text-align: center">$iframe</p>',
      ]) {
        expectDelta(
          '$html<p>B</p>',
          Delta()
            ..insert(video)
            ..insert('\n', {'align': 'center'})
            ..insert('B\n'),
        );
      }
    });

    test('Other iframes are ignored', () {
      expectDelta(
        '<p>A</p><iframe src="https://v"></iframe><p>B</p>',
        Delta()..insert('A\nB\n'),
      );
    });

    test('Can be matched by a custom block', () {
      expectDelta(
        '<p>A</p>$iframe<p>B</p>',
        Delta()..insert('A\nC\nB\n'),
        converter: HtmlToDelta(customBlocks: [_ClassBlock('ql-video', 'C')]),
      );
    });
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
        'color="#f00"': red,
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
          font: attributes,
          '<p>$font</p>': attributes,
          '<b>$font</b>': {'bold': true, ...?attributes},
          '<font $tagAttributes><p>A</p></font>': attributes,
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

    test('Lose to the style and the classes, win over the parent', () {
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
        '<p><font size="7" class="ql-size-large">A</font></p>': {
          'size': 'large',
        },
        '<p $parent><font color="red" size="3">A</font></p>': red,
        '<p $parent><font color="red" style="color:inherit">A</font></p>': {
          'color': '#0000ff',
          'size': '30',
        },
        // Relative to 3, not to the parent
        '<font size="6"><font size="+1">A</font></font>': {'size': '18'},
      });
    });

    test('Color the link inside, like a style', () {
      expectAttributes({
        for (final tag in ['font color="red"', 'span style="color:red"'])
          '<p style="color:blue"><$tag><a href="l">A</a></p>': {
            ...red,
            'link': 'l',
          },
      });
    });
  });

  group('Classes of the HTML of Quill', () {
    const code = {'code-block': true};

    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) =>
        expect(
          (converter ?? HtmlToDelta()).convert(html),
          expected..insert('\n'),
          reason: html,
        );

    test('Set the format of the lines', () {
      final cases = <String, Map<String, dynamic>>{
        '<p class="ql-align-center">A</p>': {'align': 'center'},
        '<p class="ql-align-right ql-direction-rtl">A</p>': {
          'align': 'right',
          'direction': 'rtl',
        },
        '<p class="ql-indent-1">A</p>': {'indent': 1},
        '<p class="ql-indent-8">A</p>': {'indent': 5},
        '<h2 class="ql-align-justify">A</h2>': {
          'align': 'justify',
          'header': 2,
        },
        '<blockquote class="ql-align-center">A</blockquote>': {
          'align': 'center',
          'blockquote': true,
        },
        '<ul><li class="ql-align-center">A</li></ul>': {
          'align': 'center',
          'list': 'bullet',
        },
      };

      cases.forEach((html, format) {
        expectDelta(
          html,
          Delta()
            ..insert('A')
            ..insert('\n', format),
        );
      });
    });

    test('Set the format of the text', () {
      const formats = <String, Map<String, dynamic>>{
        'ql-size-small': {'size': 'small'},
        'ql-size-large': {'size': 'large'},
        'ql-size-huge': {'size': 'huge'},
        'ql-size-20px': {'size': '20'},
        'ql-font-serif': {'font': 'serif'},
        'ql-font-times-new-roman': {'font': 'times-new-roman'},
        'ql-size-large ql-font-monospace': {
          'size': 'large',
          'font': 'monospace',
        },
      };
      const tags = <String, Map<String, dynamic>>{
        'span': {},
        'strong': {'bold': true},
        'a': {'link': 'u'},
      };

      formats.forEach((classes, format) {
        tags.forEach((tag, tagFormat) {
          final String html = '<$tag href="u" class="$classes">A</$tag>';
          final expected = {...tagFormat, ...format};
          expectDelta(html, Delta()..insert('A', expected));
          expectDelta('<p>$html</p>', Delta()..insert('A', expected));
        });
      });
    });

    test('Do not replace the style attribute', () {
      expectDelta(
        '<p class="ql-align-center" style="text-align: right"><span class="ql-size-large" style="font-size: 20px; color: #ff0000">A</span></p>',
        Delta()
          ..insert('A', {'size': '20', 'color': '#ff0000'})
          ..insert('\n', {'align': 'right'}),
      );
    });

    test('Without a known format are ignored', () {
      expectDelta(
        '<p class="ql-align-other ql-direction-ltr ql-indent-0 ql-indent-x ql-align"><span class="ql-size-other my-ql-size-large ql-cursor">A</span></p>',
        Delta()..insert('A'),
      );
    });

    test('Are code blocks', () {
      const blocks = [
        '<div class="ql-code-block-container" spellcheck="false"><div class="ql-code-block">A</div><div class="ql-code-block"><br></div><div class="ql-code-block">  B</div></div>',
        // With the syntax module
        '<div class="ql-code-block-container" spellcheck="false"><select class="ql-ui" contenteditable="false"><option value="dart">Dart</option></select><div class="ql-code-block" data-language="dart"><span class="ql-token hljs-keyword">A</span></div><div class="ql-code-block" data-language="dart"><br></div><div class="ql-code-block" data-language="dart">  B</div></div>',
        '<div class="ql-code-block">A</div><div class="ql-code-block"><br></div><div class="ql-code-block">  B</div>',
        '<div class="ql-code-block-container">\n  <div class="ql-code-block">A</div>\n  <div class="ql-code-block"><br></div>\n  <div class="ql-code-block">  B</div>\n</div>',
      ];

      for (final html in blocks) {
        final lines = Delta()
          ..insert('A')
          ..insert('\n\n', code)
          ..insert('  B')
          ..insert('\n', code);
        expectDelta(html, lines);
        expectDelta(
          '<p>C</p>$html<p>D</p>',
          Delta()
            ..insert('C\nA')
            ..insert('\n\n', code)
            ..insert('  B')
            ..insert('\n', code)
            ..insert('D'),
        );
      }
    });

    test('Can be matched by a custom block', () {
      expectDelta(
        '<div class="ql-code-block-container"><div class="ql-code-block">A</div></div>',
        Delta()..insert('B'),
        converter: HtmlToDelta(
          customBlocks: [_ClassBlock('ql-code-block-container', 'B')],
        ),
      );
    });
  });

  group('Formulas of Quill', () {
    const formula = {'formula': 'e=mc^2'};
    const katex =
        '<span class="ql-formula" data-value="e=mc^2">\uFEFF<span contenteditable="false"><span class="katex"><math><semantics><mrow><mi>e</mi></mrow><annotation>e=mc^2</annotation></semantics></math></span></span>\uFEFF</span>';
    // The one of `vsc_quill_delta_to_html`
    const text = '<span class="ql-formula">e=mc^2</span>';

    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) =>
        expect(
          (converter ?? HtmlToDelta()).convert(html),
          expected..insert('\n'),
          reason: html,
        );

    test('Are embeds in a line of text', () {
      for (final html in [katex, text]) {
        for (final line in [
          '<p>a $html b</p>',
          'a $html b',
          '<p>a\n$html\nb</p>'
        ]) {
          expectDelta(
            line,
            Delta()
              ..insert('a ')
              ..insert(formula)
              ..insert(' b'),
          );
        }
        expectDelta(
          '<ul><li>$html</li></ul>',
          Delta()
            ..insert(formula)
            ..insert('\n', {'list': 'bullet'}),
        );
      }
    });

    test('Are on their own line next to a block', () {
      for (final html in [
        '<p>A</p>$katex<p>B</p>',
        '<p>A</p>\n$katex\n<p>B</p>',
        '<div><p>A</p>$katex<p>B</p></div>',
      ]) {
        expectDelta(
          html,
          Delta()
            ..insert('A\n')
            ..insert(formula)
            ..insert('\nB'),
        );
      }
    });

    test('Keep the format of the text', () {
      final cases = <String, Map<String, dynamic>>{
        '<b>$katex</b>': {'bold': true},
        '<a href="u">$katex</a>': {'link': 'u'},
        '<span style="color: #ff0000">$katex</span>': {'color': '#ff0000'},
        '<span class="ql-formula ql-size-large" style="color: #ff0000">e=mc^2</span>':
            {'size': 'large', 'color': '#ff0000'},
      };

      cases.forEach((html, format) {
        for (final line in [html, '<p>$html</p>']) {
          expectDelta(line, Delta()..insert(formula, format));
        }
      });
    });

    test('Are kept as is', () {
      const value = 'a < b & "c" \\\\\n  d';
      final escaped = value.replaceAll('&', '&amp;').replaceAll('<', '&lt;');

      for (final html in [
        '<span class="ql-formula" data-value="${escaped.replaceAll('"', '&quot;')}">x</span>',
        '<span class="ql-formula">$escaped<!-- comment --></span>',
        '<span class="ql-formula">${escaped.replaceAll('\n', '<br/>')}</span>',
      ]) {
        expectDelta('<p>$html</p>', Delta()..insert({'formula': value}));
      }
    });

    test('Are ignored without a value', () {
      expectDelta(
        '<p>a<span class="ql-formula"></span><span class="ql-formula" data-value=""></span>b</p>',
        Delta()..insert('ab'),
      );
    });

    test('Can be matched by a custom block', () {
      for (final html in [katex, '<p>$katex</p>']) {
        expectDelta(
          html,
          Delta()..insert('B'),
          converter:
              HtmlToDelta(customBlocks: [_ClassBlock('ql-formula', 'B')]),
        );
      }
    });
  });

  group('MathML', () {
    void expectDelta(String html, Delta expected, {HtmlToDelta? converter}) =>
        expect(
          (converter ?? HtmlToDelta()).convert(html),
          expected..insert('\n'),
          reason: html,
        );

    void expectFormulas(Map<String, String> cases) =>
        cases.forEach((mathMl, tex) {
          expectDelta(
            '<p><math>$mathMl</math></p>',
            Delta()..insert({'formula': tex}),
          );
        });

    const square = '<math><msup><mi>a</mi><mn>2</mn></msup></math>';
    const formula = {'formula': 'a^{2}'};

    test('Is an embed in a line of text', () {
      for (final line in [
        '<p>a $square b</p>',
        'a $square b',
        '<p>a\n$square\nb</p>',
        '<div>a $square b</div>',
      ]) {
        expectDelta(
          line,
          Delta()
            ..insert('a ')
            ..insert(formula)
            ..insert(' b'),
        );
      }
      expectDelta(
        '<ul><li>$square</li></ul>',
        Delta()
          ..insert(formula)
          ..insert('\n', {'list': 'bullet'}),
      );
      expectDelta(
        '<p>A</p>$square<p>B</p>',
        Delta()
          ..insert('A\n')
          ..insert(formula)
          ..insert('\nB'),
      );
      expectDelta('<b>$square</b>', Delta()..insert(formula, {'bold': true}));
    });

    test('Uses the TeX source that comes with it', () {
      expectFormulas({
        '<semantics><mi>x</mi><annotation encoding="application/x-tex"> \\frac12 a&lt;b\n</annotation></semantics>':
            r'\frac12 a<b',
        '<semantics><mi>x</mi><annotation encoding="LaTeX">y</annotation></semantics>':
            'y',
        '<semantics><mi>x</mi><annotation encoding="text/plain">y</annotation></semantics>':
            'x',
        '<semantics><mi>x</mi><annotation encoding="application/x-tex"></annotation></semantics>':
            'x',
        'e=mc^2': 'e=mc^2',
      });
    });

    test('Is not repeated by its drawing', () {
      for (final html in [
        // KaTeX
        '<span class="katex"><span class="katex-mathml">$square</span><span class="katex-html" aria-hidden="true"><span>a</span><span>2</span></span></span>',
        // MathJax 2
        '<span class="MathJax"><nobr aria-hidden="true">a2</nobr><span>$square</span></span><script type="math/tex">a^2</script>',
        // MathJax 3
        '<mjx-container><mjx-math aria-hidden="true">a2</mjx-math><mjx-assistive-mml>$square</mjx-assistive-mml></mjx-container>',
        // MediaWiki
        '<span><span style="display: none">$square</span><img src="a.svg" aria-hidden="true"></span>',
      ]) {
        for (final line in ['<p>x\n$html\ny</p>', 'x $html y']) {
          expectDelta(
            line,
            Delta()
              ..insert('x ')
              ..insert(formula)
              ..insert(' y'),
          );
        }
      }
      expectDelta(
        '<p>x $square <i aria-hidden="true">y</i></p>',
        Delta()
          ..insert('x ')
          ..insert(formula)
          ..insert(' ')
          ..insert('y', {'italic': true}),
      );
    });

    test('Scripts, fractions and roots', () {
      expectFormulas({
        '<mfrac><mn>1</mn><mn>2</mn></mfrac>': r'\frac{1}{2}',
        '<msub><mi>x</mi><mi>i</mi></msub>': 'x_{i}',
        '<msubsup><mi>x</mi><mn>1</mn><mn>2</mn></msubsup>': 'x_{1}^{2}',
        '<msup><msup><mi>x</mi><mn>2</mn></msup><mn>3</mn></msup>':
            '{x^{2}}^{3}',
        '<msup><mrow><mi>a</mi><mo>+</mo><mi>b</mi></mrow><mn>2</mn></msup>':
            '{a+b}^{2}',
        '<msup><mrow></mrow><mn>2</mn></msup>': '{}^{2}',
        '<msup><mi>f</mi><mo>′</mo></msup>': "f'",
        '<msup><mi>x</mi><mn>2</mn></msup><mo>′</mo>': "x^{2}{}'",
        '<msqrt><mi>x</mi><mo>+</mo><mn>1</mn></msqrt>': r'\sqrt{x+1}',
        '<mroot><mi>x</mi><mn>3</mn></mroot>': r'\sqrt[{3}]{x}',
        '<mmultiscripts><mi>C</mi><mprescripts/><mn>6</mn><mn>14</mn></mmultiscripts>':
            '{}_{6}^{14}C',
        '<mmultiscripts><mi>R</mi><none/><mi>a</mi><mi>b</mi><none/></mmultiscripts>':
            'R^{a}{}_{b}',
        // Without the expected number of children
        '<mfrac><mn>1</mn></mfrac>': '1',
        '<mmultiscripts><mprescripts/></mmultiscripts><mi>x</mi>': 'x',
      });
    });

    test('Limits and accents', () {
      expectFormulas({
        '<munderover><mo>∑</mo><mi>i</mi><mi>n</mi></munderover>': '∑_{i}^{n}',
        '<munder><mi>lim</mi><mi>x</mi></munder><mi>f</mi>': r'\lim_{x}f',
        '<munder><mi>x</mi><mi>y</mi></munder>': r'\underset{y}{x}',
        '<mover><mo>=</mo><mo>!</mo></mover>': r'\overset{!}{=}',
        '<mover><mi>x</mi><mo>^</mo></mover>': r'\hat{x}',
        '<mover><mi>x</mi><mo>\u0302</mo></mover>': r'\hat{x}',
        '<mover><mrow><mi>A</mi><mi>B</mi></mrow><mo>→</mo></mover>':
            r'\overrightarrow{AB}',
        '<munder><munder><mi>x</mi><mo>⏟</mo></munder><mi>n</mi></munder>':
            r'\underbrace{x}_{n}',
      });
    });

    test('Delimiters grow with their content', () {
      const half = '<mfrac><mn>1</mn><mn>2</mn></mfrac>';
      const table =
          '<mtable><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr><mtr><mtd><mo>[</mo></mtd><mtd><mi>d</mi></mtd></mtr></mtable>';

      expectFormulas({
        '<mi>f</mi><mo>(</mo><mi>x</mi><mo>)</mo>': 'f(x)',
        '<mi>f</mi><mo>(</mo>$half<mo>)</mo>': r'f\left(\frac{1}{2}\right)',
        '<mo>|</mo>$half<mo>|</mo>': r'\left|\frac{1}{2}\right|',
        '<mo stretchy="false">(</mo>$half<mo>)</mo>': r'(\frac{1}{2})',
        '<mo>{</mo>$half<mo>)</mo>': r'\left\{\frac{1}{2}\right)',
        '<mo>(</mo>$half': r'(\frac{1}{2}',
        '<mo>(</mo><mfrac linethickness="0"><mi>n</mi><mi>k</mi></mfrac><mo>)</mo>':
            r'\binom{n}{k}',
        '<mo>[</mo>$table<mo>]</mo>':
            r'\left[\begin{matrix}a & b \\ {}[ & d\end{matrix}\right]',
        '<mo>{</mo>$table': r'\begin{cases}a & b \\ {}[ & d\end{cases}',
        '<mfenced open="[" close=""><mi>a</mi><mi>b</mi></mfenced>':
            r'\left[a,b\right.',
      });
    });

    test('Names, symbols and text', () {
      expectFormulas({
        '<mi>sin</mi><mo>\u2061</mo><mi>x</mi>': r'\sin x',
        '<mi>speed</mi>': r'\mathrm{speed}',
        '<mi mathvariant="normal">d</mi><mi>x</mi>': r'\mathrm{d}x',
        '<mi mathvariant="double-struck">R</mi>': r'\mathbb{R}',
        // Without their command, `flutter_math_fork` shows a plain letter
        '<mi>ℝ</mi><mi>𝐀</mi><mi>𝜶</mi><mn>𝟏</mn><mi>𝑥</mi>':
            r'\mathbb{R}\mathbf{A}\boldsymbol{α}\mathbf{1}x',
        '<mi>α</mi><mo>≤</mo><mi>x</mi>': 'α≤x',
        '<mi>x</mi><mo>∈\u0338</mo><mi>A</mi>': r'x\not ∈A',
        '<mi>a</mi><mo>−</mo><mi>b</mi><mo>∘</mo><mi>c</mi>': r'a-b\circ c',
        '<mn>1,000</mn><mo>%</mo>': r'1{,}000\%',
        '<mtext> if&nbsp;a_b </mtext>': r'\text{if~a\_b}',
        '<mi>a</mi><mspace width="1em"/><mi>b</mi>': r'a\hspace{1em}b',
        '\n  <mi>\n a \n</mi>\n <!-- c --> <mo>+</mo>\n <mi>b</mi>\n': 'a+b',
      });
    });

    test('Is ignored without a content', () {
      expectDelta(
        '<p>a<math></math><math><mrow></mrow></math>b</p>',
        Delta()..insert('ab'),
      );
    });

    test('Can be matched by a custom block', () {
      for (final html in [
        '<math class="m"><mi>x</mi></math>',
        '<p><math class="m"><mi>x</mi></math></p>',
      ]) {
        expectDelta(
          html,
          Delta()..insert('B'),
          converter: HtmlToDelta(customBlocks: [_ClassBlock('m', 'B')]),
        );
      }
    });
  });
}

/// The line height of each line that has one.
List<Object?> _lineHeightsOf(Delta delta) => [
      for (final op in delta.toList())
        if (op.attributes?['line-height'] case final lineHeight?)
          for (final _ in '\n'.allMatches(op.data.toString())) lineHeight,
    ];

class _LargeText extends CustomHtmlPart {
  @override
  bool matches(dom.Element element) => element.localName == 'large';

  @override
  List<Operation> convert(
    dom.Element element, {
    Map<String, dynamic>? currentAttributes,
  }) =>
      [
        Operation.insert(element.text, {'size': '32'})
      ];
}

class _ClassBlock extends CustomHtmlPart {
  _ClassBlock(this.className, this.output);

  final String className;
  final String output;

  @override
  bool matches(dom.Element element) => element.classes.contains(className);

  @override
  List<Operation> convert(
    dom.Element element, {
    Map<String, dynamic>? currentAttributes,
  }) =>
      [if (output.isNotEmpty) Operation.insert(output)];
}

class _CustomLine extends CustomHtmlPart {
  @override
  bool matches(dom.Element element) => element.localName == 'custom';

  @override
  List<Operation> convert(
    dom.Element element, {
    Map<String, dynamic>? currentAttributes,
  }) =>
      [
        Operation.insert(element.attributes['text']),
        Operation.insert('\n', {'custom': true}),
      ];
}

class _TagBlock extends CustomHtmlPart {
  _TagBlock(this.tag, {this.convertText = _mention});

  final String tag;
  final String Function(String text) convertText;

  static String _mention(String text) => '@$text';

  @override
  bool matches(dom.Element element) => element.localName == tag;

  @override
  List<Operation> convert(
    dom.Element element, {
    Map<String, dynamic>? currentAttributes,
  }) {
    final String text = convertText(element.text);
    return [if (text.isNotEmpty) Operation.insert(text, currentAttributes)];
  }
}
