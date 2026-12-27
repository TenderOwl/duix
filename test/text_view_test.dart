import 'package:duix/dui.dart';
import 'package:test/test.dart';

Document _documentOf(List<String> texts, {String type = BlockTypes.paragraph}) {
  final builder = DocumentBuilder();
  for (final text in texts) {
    builder.openBlock(type);
    builder.write(text);
    builder.closeBlock();
  }
  return builder.build();
}

void main() {
  group('TextView', () {
    test('the blocks of the document stand one under another', () {
      final one = TextView(document: _documentOf(['one']), fontSize: 10);
      final two = TextView(document: _documentOf(['one', 'two']), fontSize: 10);

      one.measure(const Size(200, 200));
      two.measure(const Size(200, 200));

      expect(one.contentHeight, greaterThan(0));
      expect(two.contentHeight, greaterThan(one.contentHeight));
    });

    test('the heading is bigger than the paragraph', () {
      final heading = TextView(
        document: _documentOf(['Title'], type: BlockTypes.heading),
        fontSize: 10,
      );
      final paragraph = TextView(
        document: _documentOf(['Title']),
        fontSize: 10,
      );

      heading.measure(const Size(200, 200));
      paragraph.measure(const Size(200, 200));

      expect(heading.contentHeight, greaterThan(paragraph.contentHeight));
    });

    test('a click places the caret at the clicked place', () {
      final view = TextView(
        document: _documentOf(['one', 'two']),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      window.dispatchPointerDown(const Point(20, 5));
      window.dispatchPointerUp(const Point(20, 5));

      expect(view.caretOffset, inInclusiveRange(0, 5));
    });

    test('the drag chooses the text', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      window.dispatchPointerDown(const Point(0, 5));
      window.dispatchPointerMove(const Point(30, 5));
      window.dispatchPointerUp(const Point(30, 5));

      expect(view.selection.start, 0);
      expect(view.selection.end, greaterThan(0));
    });

    test('the typed text goes into the document', () {
      final view = TextView(document: _documentOf(['one']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchTextInput(' two');

      expect(view.document.text, 'one two');
    });

    test('the Enter key starts a new line and splits the block', () {
      final view = TextView(document: _documentOf(['one']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchKeyDown('enter');

      expect(view.document.text, 'one\n');
      expect(view.document.blocks.length, 2);
      expect(view.document.blocks.first.end, 3);
      expect(view.document.blocks.last.start, 4);
    });

    test('the undo takes the change of the text back', () {
      final view = TextView(document: _documentOf(['one']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchTextInput(' two');
      window.dispatchKeyDown('z', controlPressed: true);

      expect(view.document.text, 'one');
    });

    test('Ctrl+A chooses the whole text', () {
      final view = TextView(
        document: _documentOf(['one', 'two']),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();

      window.dispatchKeyDown('a', controlPressed: true);

      expect(view.selection.start, 0);
      expect(view.selection.end, view.document.text.length);
    });

    test('the control that may not be changed keeps the text', () {
      final view = TextView(
        document: _documentOf(['one']),
        fontSize: 10,
        readOnly: true,
      );
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchTextInput(' two');

      expect(view.document.text, 'one');
    });

    test('the vertical scroll bar appears when the document does not fit', () {
      final view = TextView(
        document: _documentOf(['one', 'two', 'three', 'four']),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 30, content: view);
      window.updateLayout();

      expect(view.isScrollBarVisible, isTrue);
      expect(view.verticalScrollBar.bounds.left, greaterThan(0));
    });

    test('the scroll bar takes the press and drags its thumb', () {
      final view = TextView(
        document: _documentOf(['one', 'two', 'three', 'four', 'five']),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 30, content: view);
      window.updateLayout();
      view.scrollTo(0);
      window.updateLayout();
      final bar = view.verticalScrollBar;
      final thumb = bar.thumbRect;
      final start = Point(thumb.left + thumb.width / 2, thumb.top + 1);

      expect(view.hitTest(start), same(bar));

      window.dispatchPointerDown(start);
      expect(window.hasPointerCapture(bar), isTrue);
      expect(window.hasPointerCapture(view), isFalse);
      window.dispatchPointerMove(Point(start.x, start.y + 10));

      expect(view.verticalOffset, greaterThan(0));
      expect(bar.value, view.verticalOffset);

      window.dispatchPointerUp(Point(start.x, start.y + 10));
      expect(window.hasPointerCapture(bar), isFalse);
    });

    test('the press on the scroll bar leaves the caret alone', () {
      final view = TextView(
        document: _documentOf(['one', 'two', 'three', 'four', 'five']),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 30, content: view);
      window.updateLayout();
      view.scrollTo(0);
      window.updateLayout();
      final caret = view.caretOffset;
      final selection = view.selection;
      final bar = view.verticalScrollBar;
      final track = bar.scrollTrackRect;
      // The place under the thumb scrolls the document by one page.
      final point = Point(track.left + track.width / 2, track.bottom - 1);

      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(view.verticalOffset, greaterThan(0));
      expect(view.caretOffset, caret);
      expect(view.selection.start, selection.start);
      expect(view.selection.end, selection.end);
    });

    test('Ctrl+B makes the chosen text bold', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );

      window.dispatchKeyDown('b', controlPressed: true);

      expect(view.isBold, isTrue);
      expect(view.document.styleAt(0).bold, isTrue);
      expect(view.document.styleAt(4).bold, isNull);
    });

    test('Ctrl+I makes the chosen text slanted', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );

      window.dispatchKeyDown('i', controlPressed: true);

      expect(view.isItalic, isTrue);
      expect(view.document.styleAt(0).italic, isTrue);
    });

    test('Ctrl+Alt+1 makes the block a heading', () {
      final view = TextView(document: _documentOf(['Title']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(2);

      window.dispatchKeyDown('1', controlPressed: true, altPressed: true);

      expect(view.headingLevel, 1);
      expect(view.document.blocks.first.type, BlockTypes.heading);
    });

    test('Ctrl+Shift+8 makes the block an item of a list', () {
      final view = TextView(document: _documentOf(['An item']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(2);

      window.dispatchKeyDown('8', controlPressed: true, shiftPressed: true);

      expect(view.isBulletList, isTrue);
      expect(view.document.blocks.first.type, BlockTypes.listItem);
    });

    test('the command of the control changes the markup of the document', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );

      view.toggleBold();
      view.toggleUnderline();
      view.toggleCode();

      expect(view.document.styleAt(0).bold, isTrue);
      expect(view.document.styleAt(0).underline, isTrue);
      expect(view.document.styleAt(0).fontFamily, 'monospace');
    });

    test('the control that may not be changed keeps the markup', () {
      final view = TextView(
        document: _documentOf(['one two']),
        fontSize: 10,
        readOnly: true,
      );
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );

      window.dispatchKeyDown('b', controlPressed: true);
      view.toggleQuote();

      expect(view.document.styleAt(0).bold, isNull);
      expect(view.document.blocks.first.type, BlockTypes.paragraph);
    });

    test('the scroll of a long text does not lay the window out again', () {
      final view = TextView(
        document: _documentOf(List.filled(200, 'a line of the text')),
        fontSize: 10,
      );
      final host = _CountingHost()..children.add(view);
      final window = Window(width: 200, height: 100, content: host);
      window.updateLayout();
      final measures = host.measureCount;

      view.scrollTo(400);
      window.updateLayout();

      expect(view.verticalOffset, 400);
      expect(
        host.measureCount,
        measures,
        reason: 'the scroll of the text must not measure the window again',
      );
    });

    test('the drag of the scroll bar does not lay the window out again', () {
      final view = TextView(
        document: _documentOf(List.filled(200, 'a line of the text')),
        fontSize: 10,
      );
      final host = _CountingHost()..children.add(view);
      final window = Window(width: 200, height: 100, content: host);
      window.updateLayout();
      final measures = host.measureCount;
      window.takePaintDamage();

      final bar = view.verticalScrollBar;
      final thumb = bar.thumbRect;
      final start = Point(thumb.left + thumb.width / 2, thumb.top + 1);
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(Point(start.x, start.y + 20));

      expect(view.verticalOffset, greaterThan(0));
      expect(
        host.measureCount,
        measures,
        reason: 'the drag of the thumb must not measure the window again',
      );
      expect(
        window.takePaintDamage(),
        isNotNull,
        reason: 'the drag of the thumb must not paint the whole window again',
      );
    });

    test('the scroll of a long text damages only the text', () {
      final view = TextView(
        document: _documentOf(List.filled(200, 'a line of the text')),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 100, content: view);
      window.updateLayout();
      window.takePaintDamage();

      view.scrollTo(400);

      final damage = window.takePaintDamage();
      expect(
        damage,
        isNotNull,
        reason: 'the scroll of the text must not paint the whole window again',
      );
    });
    test('the padding keeps the text away from the edges', () {
      final view = TextView(document: _documentOf(['one']), fontSize: 10)
        ..padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 14);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      // The document stands away from the edges of the control by the room of
      // its padding.
      expect(view.contentPart.bounds.left, closeTo(18, 0.01));
      expect(view.contentPart.bounds.top, closeTo(14, 0.01));
      expect(
        view.contentPart.bounds.right,
        closeTo(view.bounds.right - 18, 0.01),
      );
      expect(
        view.contentPart.bounds.bottom,
        closeTo(view.bounds.bottom - 14, 0.01),
      );
    });

    test('a control without a padding keeps the text at the edge', () {
      final view = TextView(document: _documentOf(['one']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      expect(view.contentPart.bounds.left, closeTo(0, 0.01));
      expect(view.contentPart.bounds.top, closeTo(0, 0.01));
    });
  });

  group('The wrap of the lines of the text', () {
    const long = 'a long line of the text that does not fit into the control';

    test('a line that does not fit wraps into the width of the control', () {
      final wide = TextView(document: _documentOf([long]), fontSize: 10);
      final narrow = TextView(document: _documentOf([long]), fontSize: 10);
      final wideWindow = Window(width: 400, height: 400, content: wide);
      wideWindow.updateLayout();
      final narrowWindow = Window(width: 120, height: 400, content: narrow);
      narrowWindow.updateLayout();

      // The text never asks for more width than the control has, so a long
      // line wraps instead of going out of the control.
      expect(wide.bounds.width, lessThanOrEqualTo(400));
      expect(narrow.bounds.width, lessThanOrEqualTo(120));
      expect(
        narrow.measure(const Size(120, 400)).width,
        lessThanOrEqualTo(120),
      );
      // A narrower control wraps the same text into more lines.
      expect(narrow.contentHeight, greaterThan(wide.contentHeight));
    });

    test('the control has no horizontal scroll', () {
      final view = TextView(document: _documentOf([long]), fontSize: 10);
      Window(width: 200, height: 400, content: view).updateLayout();

      expect(view.part('horizontalScrollBar'), isNull);
      expect(view.verticalScrollBar.orientation, Orientation.vertical);
      expect(
        view.templateParts.whereType<ScrollBar>().map((bar) => bar.orientation),
        everyElement(Orientation.vertical),
      );
    });

    test('the wheel of the mouse scrolls the text only up and down', () async {
      final view = TextView(
        document: _documentOf(List.filled(60, 'a line of the text')),
        fontSize: 10,
      );
      final window = Window(width: 200, height: 100, content: view);
      await window.show();
      window.updateLayout();
      final position = Point(view.bounds.left + 10, view.bounds.top + 10);
      final before = view.verticalOffset;

      // The horizontal wheel has nothing to scroll here: the lines wrap, so
      // the text moves only down and up.
      window.dispatchMouseWheel(position, deltaX: -4);

      expect(view.verticalOffset, before);

      window.dispatchMouseWheel(position, deltaY: -1);

      expect(view.verticalOffset, greaterThan(before));
    });
  });
}

/// A panel that holds a control and counts the times that it is measured.
final class _CountingHost extends Panel {
  int measureCount = 0;

  @override
  Size measureCore(Size availableSize) {
    measureCount++;
    var size = Size.zero;
    for (final child in children) {
      size = child.measure(availableSize);
    }
    return size;
  }

  @override
  void arrangeCore(Rect finalRect) {
    for (final child in children) {
      child.arrange(finalRect);
    }
  }

  @override
  void renderCore(DrawingContext context) {
    for (final child in children) {
      child.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    for (final child in children.reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }
}
