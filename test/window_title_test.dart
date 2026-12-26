import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the window tells its host about every new title', () async {
    final window = Window(title: 'First', width: 200, height: 100);
    await window.show();
    final titles = <String>[];
    window.titleHandler = titles.add;

    window.title = 'Second';
    window.title = 'Third';

    expect(titles, ['Second', 'Third']);
    expect(window.title, 'Third');
  });

  test('the host hears nothing when the title stays the same', () async {
    final window = Window(title: 'Same', width: 200, height: 100);
    await window.show();
    final titles = <String>[];
    window.titleHandler = titles.add;

    window.title = 'Same';

    expect(titles, isEmpty);
    expect(window.title, 'Same');
  });

  test('a window without a host of the title keeps its title', () async {
    final window = Window(title: 'Quiet', width: 200, height: 100);
    await window.show();

    window.title = 'Changed';

    expect(window.title, 'Changed');
  });
}
