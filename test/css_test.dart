import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A theme that holds a stylesheet of CSS.
Theme _cssTheme(String css) =>
    Theme(name: 'css', css: CssStyleSheet.parse(css));

/// A window that takes the look of the stylesheet.
Window _cssWindow(UIElement content, String css) {
  final window = Window(content: content);
  window.theme = _cssTheme(css);
  return window;
}

void main() {
  test('a rule of a type reaches the control and the controls that inherit '
      'from it', () {
    final button = Button(content: Label(text: 'Buy'));
    final label = Label(text: 'Text');
    _cssWindow(
      StackPanel(children: [button, label]),
      'control { focus-ring-width: 5px; }',
    );

    expect(button.focusRingWidth, 5);
    expect(label.focusRingWidth, 5);
  });

  test('a rule of a type reaches the control of that type alone', () {
    final button = Button(content: Label(text: 'Buy'));
    final label = Label(text: 'Text');
    _cssWindow(
      StackPanel(children: [button, label]),
      'button { background: #ff0000; }',
    );

    expect(button.background.normal, const Color(0xFFFF0000));
    expect(
      label.getValueSource(Label.colorProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('a rule of an id reaches only the element that holds the id', () {
    final buy = Button(content: Label(text: 'Buy'))..styleId = 'buyButton';
    final sell = Button(content: Label(text: 'Sell'));
    _cssWindow(
      StackPanel(children: [buy, sell]),
      '#buyButton { background: #ff0000; }',
    );

    expect(buy.background.normal, const Color(0xFFFF0000));
    expect(
      sell.getValueSource(Button.backgroundProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('a rule of a class reaches the elements that hold the class', () {
    final buy = Button(content: Label(text: 'Buy'))..addCssClass('danger');
    final sell = Button(content: Label(text: 'Sell'));
    _cssWindow(
      StackPanel(children: [buy, sell]),
      '.danger { background: #ff0000; }',
    );

    expect(buy.background.normal, const Color(0xFFFF0000));
    expect(
      sell.getValueSource(Button.backgroundProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('the classes of an element are its own', () {
    final button = Button(content: Label(text: 'Buy'))..addCssClass('danger');

    expect(button.hasCssClass('danger'), isTrue);
    expect(button.cssClasses, ['danger']);

    button.removeCssClass('danger');

    expect(button.hasCssClass('danger'), isFalse);
    expect(button.cssClasses, isEmpty);
  });

  test('a class that the element takes after the theme reaches the element at '
      'once', () {
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(button, '.danger { background: #ff0000; }');

    expect(button.background.normal, const Color(0xFFE0E0E0));

    button.addCssClass('danger');

    expect(button.background.normal, const Color(0xFFFF0000));
  });

  test('an id that the element takes after the theme reaches the element at '
      'once', () {
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(button, '#buyButton { background: #ff0000; }');

    expect(button.background.normal, const Color(0xFFE0E0E0));

    button.styleId = 'buyButton';

    expect(button.background.normal, const Color(0xFFFF0000));
  });

  test('a rule of a state gives its value to the branch of that state', () {
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(button, 'button:hover { background: #ff0000; }');

    expect(button.background.hovered, const Color(0xFFFF0000));
    expect(button.background.normal, const Color(0xFFE0E0E0));
  });

  test('the rule of an id covers the rule of a class', () {
    final buy = Button(content: Label(text: 'Buy'))
      ..styleId = 'buyButton'
      ..addCssClass('danger');
    _cssWindow(
      buy,
      '.danger { background: #00ff00; } #buyButton { background: #ff0000; }',
    );

    expect(buy.background.normal, const Color(0xFFFF0000));
  });

  test('the rule that comes later covers the rule of the same weight', () {
    final buy = Button(content: Label(text: 'Buy'));
    _cssWindow(
      buy,
      'button { background: #00ff00; } button { background: #ff0000; }',
    );

    expect(buy.background.normal, const Color(0xFFFF0000));
  });

  test(
    'the value of the program is stronger than the rule of the stylesheet',
    () {
      final button = Button(content: Label(text: 'Buy'))
        ..background = StateValue.constant(const Color(0xFF00FF00));
      _cssWindow(button, 'button { background: #ff0000; }');

      expect(button.background.normal, const Color(0xFF00FF00));
      expect(
        button.getValueSource(Button.backgroundProperty),
        DuiValueSource.local,
      );
    },
  );

  test('a rule of a base type reaches the property of the control itself', () {
    final label = Label(text: 'Text');
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(
      StackPanel(children: [label, button]),
      'control { color: #00ff00; }',
    );

    expect(label.color.normal, const Color(0xFF00FF00));
    // The button holds no color of its own, so the rule has nothing to write.
    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.defaultValue,
    );
  });

  test(
    'a rule without a type uses the properties of the type of the element',
    () {
      final button = Button(content: Label(text: 'Buy'))..addCssClass('plain');
      final label = Label(text: 'Text')..addCssClass('plain');
      _cssWindow(
        StackPanel(children: [button, label]),
        '.plain { background: #ff0000; color: #00ff00; }',
      );

      expect(button.background.normal, const Color(0xFFFF0000));
      expect(label.color.normal, const Color(0xFF00FF00));
    },
  );

  test(
    'the rules of the parent theme and of the theme itself work together',
    () {
      final button = Button(content: Label(text: 'Buy'));
      final theme = Theme(
        name: 'child',
        parent: _cssTheme('button { background: #00ff00; }'),
        css: CssStyleSheet.parse('button { border-width: 3px; }'),
      );
      final window = Window(content: button);
      window.theme = theme;

      expect(button.background.normal, const Color(0xFF00FF00));
      expect(button.borderWidth, 3);
    },
  );

  test('a rule that names an ancestor reaches the control inside it', () {
    final button = Button(content: Label(text: 'Buy'))..addCssClass('primary');
    final label = Label(text: 'Text');
    _cssWindow(
      StackPanel(children: [button, label]),
      'button.primary label { color: #ffffff; }',
    );

    expect((button.content! as Label).color.normal, const Color(0xFFFFFFFF));
    expect(label.color.normal, const Color(0xFF000000));
  });

  test('a rule that names an ancestor does not reach another control', () {
    final button = Button(content: Label(text: 'Buy'));
    final label = Label(text: 'Text');
    _cssWindow(
      StackPanel(children: [button, label]),
      'button.primary label { color: #ffffff; }',
    );

    expect((button.content! as Label).color.normal, const Color(0xFF000000));
    expect(label.color.normal, const Color(0xFF000000));
  });

  test('the rule that names an ancestor covers the rule of the type', () {
    final button = Button(content: Label(text: 'Buy'))..addCssClass('primary');
    _cssWindow(
      button,
      'label { color: #ff0000; } button.primary label { color: #00ff00; }',
    );

    expect((button.content! as Label).color.normal, const Color(0xFF00FF00));
  });

  test(
    'a rule that names an ancestor reaches the control of the type only',
    () {
      final button = Button(content: Label(text: 'Buy'));
      final other = Label(text: 'Text');
      _cssWindow(
        StackPanel(children: [button, other]),
        'button label { color: #ffffff; }',
      );

      expect((button.content! as Label).color.normal, const Color(0xFFFFFFFF));
      expect(other.color.normal, const Color(0xFF000000));
    },
  );

  test('a rule gives the checked box its own fill', () {
    final checkBox = CheckBox(isChecked: true);
    _cssWindow(checkBox, 'check-box { box-checked-fill-color: #2d72d2; }');

    expect(checkBox.resolvedBoxCheckedFillColor, const Color(0xFF2D72D2));
    expect(checkBox.resolvedBoxFillColor, const Color(0xFFFFFFFF));
  });

  test('a rule gives the checked circle its own fill', () {
    final button = RadioButton<String>(value: 'one', isChecked: true);
    _cssWindow(button, 'radio-button { circle-checked-fill-color: #2d72d2; }');

    expect(button.resolvedCircleCheckedFillColor, const Color(0xFF2D72D2));
    expect(button.resolvedCircleFillColor, const Color(0xFFFFFFFF));
  });

  test('a rule of the window paints the background of the window', () {
    final window = _cssWindow(
      Label(text: 'Text'),
      'window { background: #f6f7f9; }',
    );

    expect(window.resolvedBackground, const Color(0xFFF6F7F9));
  });

  test('the color of the program is stronger than the rule of the window', () {
    final window = Window(
      content: Label(text: 'Text'),
      background: const Color(0xFF112233),
    );
    window.theme = _cssTheme('window { background: #f6f7f9; }');

    expect(window.resolvedBackground, const Color(0xFF112233));
  });

  test('a rule of a control does not reach the window', () {
    final window = _cssWindow(
      Label(text: 'Text'),
      'control { background: #ff0000; }',
    );

    expect(window.resolvedBackground, const Color(0xFFFFFFFF));
  });

  test('a rule of the look sets the gradient, the shine and the shadow', () {
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(
      button,
      'button { look: linear-gradient(#ffffff, #dcdcdc) gloss(0.35) '
      'shadow(#000000, 4, 0, 1); }',
    );

    final look = button.resolvedLook;
    expect(look.gradientTop, const Color(0xFFFFFFFF));
    expect(look.gradientBottom, const Color(0xFFDCDCDC));
    expect(look.gloss, 0.35);
    expect(look.shadowColor, const Color(0xFF000000));
    expect(look.shadowBlur, 4);
    expect(look.shadowOffsetX, 0);
    expect(look.shadowOffsetY, 1);
  });

  test('a rule of a state starts from the value of the resting state', () {
    final button = Button(content: Label(text: 'Buy'));
    _cssWindow(
      button,
      'button { look: linear-gradient(#ffffff, #dcdcdc) gloss(0.35); } '
      'button:hover { look: linear-gradient(#eeeeee, #cccccc); }',
    );

    final look = button.look.resolve(const WidgetState(hovered: true));
    expect(look?.gradientTop, const Color(0xFFEEEEEE));
    expect(look?.gloss, 0.35);
  });

  test('a rule of a type gives the family of the font to the control', () {
    final box = TextBox(text: 'Text');
    _cssWindow(box, 'text-box { font-family: Consolas; }');

    expect(box.fontFamily, 'Consolas');
  });

  test('a rule of a type gives the weight of the font to the text', () {
    final label = Label(text: 'Text');
    _cssWindow(label, 'label { font-weight: 500; }');

    expect(label.fontWeight, 500);
  });

  test('the parser skips the comments of the stylesheet', () {
    final sheet = CssStyleSheet.parse('''
      /* the look of the buttons */
      button { background: #ff0000; }
    ''');

    expect(sheet.rules.length, 1);
    expect(sheet.rules.first.selector.type, 'button');
  });

  test('the parser tells about a mistake of the stylesheet', () {
    expect(
      () => CssStyleSheet.parse('button { unknown: 1; }'),
      throwsA(isA<CssException>()),
    );
    expect(
      () => CssStyleSheet.parse('unknown-type { color: #ff0000; }'),
      throwsA(isA<CssException>()),
    );
    expect(
      () => CssStyleSheet.parse('button { color: not-a-color; }'),
      throwsA(isA<CssException>()),
    );
    expect(
      () => CssStyleSheet.parse('button:hover:focus { color: #ff0000; }'),
      throwsA(isA<CssException>()),
    );
    expect(
      () => CssStyleSheet.parse('button { color: #ff0000;'),
      throwsA(isA<CssException>()),
    );
  });

  test('the parser takes the colors of CSS', () {
    expect(parseCssColor('#f00'), const Color(0xFFFF0000));
    expect(parseCssColor('#ff0000'), const Color(0xFFFF0000));
    expect(parseCssColor('#ff000080'), const Color(0x80FF0000));
    expect(parseCssColor('rgb(255, 0, 0)'), const Color(0xFFFF0000));
    expect(parseCssColor('rgba(255, 0, 0, 0.5)'), const Color(0x80FF0000));
    expect(parseCssColor('red'), const Color(0xFFFF0000));
    expect(parseCssColor('transparent'), const Color(0x00000000));
  });

  test('the parser takes the numbers of CSS', () {
    expect(parseCssNumber('12'), 12);
    expect(parseCssNumber('12px'), 12);
    expect(parseCssNumber(' 1.5 '), 1.5);
  });

  test('the parser takes the times of CSS', () {
    expect(parseCssDuration('150ms'), const Duration(milliseconds: 150));
    expect(parseCssDuration('0.2s'), const Duration(milliseconds: 200));
    expect(parseCssDuration('150'), const Duration(milliseconds: 150));
    expect(parseCssDuration(' 1.5s '), const Duration(milliseconds: 1500));
    expect(() => parseCssDuration('soon'), throwsA(isA<FormatException>()));
  });

  test('the parser takes the weight of a font', () {
    expect(parseCssFontWeight('500'), 500);
    expect(parseCssFontWeight(' 700 '), 700);
    expect(parseCssFontWeight('normal'), 400);
    expect(parseCssFontWeight('bold'), 700);
    expect(() => parseCssFontWeight('heavy'), throwsA(isA<FormatException>()));
    expect(() => parseCssFontWeight('0'), throwsA(isA<FormatException>()));
    expect(() => parseCssFontWeight('1001'), throwsA(isA<FormatException>()));
  });
}
