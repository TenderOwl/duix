import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the program may keep the window open', () async {
    final window = Window(title: 'Keep', width: 200, height: 100);
    await window.show();
    window.onCloseRequested = (target) => false;

    expect(window.close(), isFalse);
    expect(window.isOpen, isTrue);
  });

  test('the window closes when the program lets it', () async {
    final window = Window(title: 'Close', width: 200, height: 100);
    await window.show();
    window.onCloseRequested = (target) => true;

    expect(window.close(), isTrue);
    expect(window.isOpen, isFalse);
  });

  test('the program is asked before the window closes', () async {
    final window = Window(title: 'Ask', width: 200, height: 100);
    await window.show();
    var asked = 0;
    window.onCloseRequested = (target) {
      asked++;
      return true;
    };

    window.close();

    expect(asked, 1);
  });

  test('a window without a question closes as it is', () async {
    final window = Window(title: 'Quiet', width: 200, height: 100);
    await window.show();

    expect(window.close(), isTrue);
    expect(window.isOpen, isFalse);
  });

  test(
    'the program may keep the window open when the system closes it',
    () async {
      final window = Window(title: 'System', width: 200, height: 100);
      await window.show();
      var asked = 0;
      window.onCloseRequested = (target) {
        asked++;
        return false;
      };

      // The host of the system closes the window of the user, and the program
      // may keep the window open.
      final closed = window.close();

      expect(asked, 1);
      expect(closed, isFalse);
      expect(window.isOpen, isTrue);
    },
  );

  test('the host closes the window of the system with it', () async {
    final window = Window(title: 'Host', width: 200, height: 100);
    await window.show();
    var closed = 0;
    window.closeHandler = (target) => closed++;

    expect(window.close(), isTrue);

    // The window of the system goes away with the window of the program, so
    // the loop of the program ends instead of spinning on it.
    expect(closed, 1);
  });

  test('the window that is closed already is not asked again', () async {
    final window = Window(title: 'Twice', width: 200, height: 100);
    await window.show();
    var asked = 0;
    window.onCloseRequested = (target) {
      asked++;
      return true;
    };

    window.close();
    window.close();

    expect(asked, 1);
    expect(window.isOpen, isFalse);
  });
}
