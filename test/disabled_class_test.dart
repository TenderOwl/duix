import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the class of a control that cannot be used', () {
    test('an element that cannot be used holds the class', () {
      final button = Button(content: Label(text: 'Buy'));
      final other = Button(content: Label(text: 'Sell'));

      expect(button.hasCssClass(UIElement.disabledCssClass), isFalse);

      button.isEnabled = false;

      expect(button.hasCssClass(UIElement.disabledCssClass), isTrue);
      expect(other.hasCssClass(UIElement.disabledCssClass), isFalse);

      button.isEnabled = true;

      expect(button.hasCssClass(UIElement.disabledCssClass), isFalse);
    });

    test('an element that starts out of use holds the class', () {
      final label = Label(text: 'Text')..isEnabled = false;

      expect(label.hasCssClass(UIElement.disabledCssClass), isTrue);
    });

    test('the button follows the command that cannot run', () {
      var canRun = false;
      final command = CallbackCommand(
        canExecute: () => canRun,
        onExecute: () {},
      );
      final button = Button(
        content: Label(text: 'Save'),
        command: command,
      );
      Window(content: button);

      expect(button.isEnabled, isFalse);
      expect(button.hasCssClass(UIElement.disabledCssClass), isTrue);

      canRun = true;
      command.notifyChanged();

      expect(button.isEnabled, isTrue);
      expect(button.hasCssClass(UIElement.disabledCssClass), isFalse);
    });

    test('the row of a menu follows the command that cannot run', () {
      var canRun = false;
      final command = CallbackCommand(
        canExecute: () => canRun,
        onExecute: () {},
      );
      final item = MenuItem(text: 'Save', command: command);

      expect(item.hasCssClass(UIElement.disabledCssClass), isTrue);

      canRun = true;
      command.notifyChanged();

      expect(item.hasCssClass(UIElement.disabledCssClass), isFalse);
    });

    test(
      'a rule of the theme reaches the text inside a control out of use',
      () {
        final label = Label(text: 'Buy');
        final button = Button(content: label)..isEnabled = false;
        Window(content: button).theme = Theme(
          name: 'css',
          css: CssStyleSheet.parse(
            '.${UIElement.disabledCssClass} label { color: #a0a5ad; }',
          ),
        );

        expect(label.color.normal, const Color(0xFFA0A5AD));
      },
    );
  });
}
