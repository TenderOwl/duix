import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window where the shape of the pointer tells what the place under it does.
///
/// The field of text takes the I-beam, the link takes the hand, the border of
/// the split view takes the arrows of the width, and the plain place takes the
/// usual arrow. The shape is a property of the element, so the value reaches
/// the parts of the element too.
///
/// The window tells the shape of the pointer right now, so the program can
/// show it.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final field = TextBox(text: 'Поле текста', fontSize: 15);
  final link = Hyperlink(text: 'Ссылка', fontSize: 15);
  final plain = Label(text: 'Обычное место', fontSize: 15);
  final shape = Label(text: 'Стрелка: стрелка', fontSize: 15);

  final split = NavigationSplitView(
    sidebar: StackPanel(
      spacing: 8,
      padding: const EdgeInsets.all(12),
      children: [Label(text: 'Панель', fontSize: 14)],
    ),
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(16),
      children: [field, link, plain, shape],
    ),
  );

  final window = Window(
    title: 'DUI — форма указателя',
    width: 720,
    height: 480,
    content: split,
  );

  // The window tells the shape of the pointer, so the label follows it.
  shape.bind(
    Label.textProperty,
    window.cursorValue.map((value) => 'Стрелка: ${_nameOf(value)}').asBinding(),
  );

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The pointer over the field of text takes the I-beam.
      window.dispatchPointerMove(_over(field));
      if (window.cursor != Cursor.text) {
        throw StateError('The field of text did not take the I-beam.');
      }

      // The pointer over the link takes the hand.
      window.dispatchPointerMove(_over(link));
      if (window.cursor != Cursor.pointer) {
        throw StateError('The link did not take the hand.');
      }

      // The pointer over the plain place takes the usual arrow.
      window.dispatchPointerMove(_over(plain));
      if (window.cursor != Cursor.arrow) {
        throw StateError('The plain place did not take the usual arrow.');
      }

      // The pointer over the border of the split view takes the arrows.
      final border = _borderOf(split);
      window.dispatchPointerMove(border);
      if (window.cursor != Cursor.resizeHorizontal) {
        throw StateError('The border did not take the arrows of the width.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native cursor smoke passed: 3 frames rendered.');
    } else {
      await host.runWindow(window);
    }
  } finally {
    host.dispose();
  }
}

/// The point over the element.
Point _over(UIElement element) =>
    Point(element.bounds.left + 4, element.bounds.top + 4);

/// The point over the border between the parts of the split view.
Point _borderOf(UIElement split) {
  final sidebar = split.logicalChildren.firstWhere(
    (child) => child.bounds.width > 0 && child.bounds.height > 0,
  );
  return Point(sidebar.bounds.right - 1, sidebar.bounds.top + 20);
}

/// The name of the shape, as it reads on the screen.
String _nameOf(Cursor cursor) {
  switch (cursor) {
    case Cursor.arrow:
      return 'стрелка';
    case Cursor.text:
      return 'текст';
    case Cursor.wait:
      return 'ожидание';
    case Cursor.progress:
      return 'занято';
    case Cursor.crosshair:
      return 'перекрестие';
    case Cursor.move:
      return 'перенос';
    case Cursor.resizeHorizontal:
      return 'ширина';
    case Cursor.resizeVertical:
      return 'высота';
    case Cursor.resizeTopLeft:
      return 'угол';
    case Cursor.resizeTopRight:
      return 'угол';
    case Cursor.pointer:
      return 'рука';
    case Cursor.notAllowed:
      return 'нельзя';
  }
}
