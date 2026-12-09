import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The time the animation of a toast needs.
const _animation = Duration(milliseconds: 400);

void main() {
  group('Toast', () {
    test('the toast shows its title, its description and its button', () async {
      final toast = Toast(
        title: 'Saved',
        description: 'The file is on the disk',
        buttonLabel: 'Undo',
      );
      final window = Window(width: 400, height: 200, content: toast);
      await window.show();
      window.updateLayout();

      expect(toast.titleLabel.text, 'Saved');
      expect(toast.descriptionLabel.text, 'The file is on the disk');
      expect(toast.actionButton.isVisible, isTrue);
      expect(toast.closeButton.isVisible, isTrue);
      // The title stands above the description.
      expect(
        toast.descriptionLabel.bounds.top,
        greaterThan(toast.titleLabel.bounds.top),
      );
      // The button of the action stands at the end of the card.
      expect(
        toast.actionButton.bounds.left,
        greaterThan(toast.titleLabel.bounds.right),
      );
    });

    test('the toast without a description has no room for it', () async {
      final toast = Toast(title: 'Saved');
      final window = Window(width: 400, height: 200, content: toast);
      await window.show();
      window.updateLayout();

      expect(toast.hasDescription, isFalse);
      expect(toast.hasAction, isFalse);
      expect(toast.descriptionLabel.isVisible, isFalse);
      expect(toast.actionButton.isVisible, isFalse);
    });

    test('the theme of Blueprint paints the toast as a card', () async {
      final toast = Toast(title: 'Saved', description: 'The file is on disk');
      final window = Window(width: 400, height: 200, content: toast);
      window.theme = blueprintLightTheme;
      await window.show();
      window.updateLayout();

      expect(toast.background, const Color(0xFFFFFFFF));
      expect(toast.borderColor, const Color(0x1A111418));
      expect(toast.borderWidth, 1);
      expect(toast.cornerRadius, 12);
      expect(toast.padding, const EdgeInsets.all(12));
      expect(toast.resolvedLook.hasShadow, isTrue);
      // The title of the toast is bigger than the text of the program, and
      // the description is grayer.
      expect(toast.titleLabel.fontSize, 15);
      expect(toast.descriptionLabel.fontSize, 13);
      expect(toast.descriptionLabel.color.normal, const Color(0xFF5F6B7C));
    });

    test('the dark theme paints the toast as a dark card', () async {
      final toast = Toast(title: 'Saved');
      final window = Window(width: 400, height: 200, content: toast);
      window.theme = blueprintDarkTheme;
      await window.show();
      window.updateLayout();

      expect(toast.background, const Color(0xFF2F343C));
      expect(toast.descriptionLabel.color.normal, const Color(0xFFABB3BF));
    });

    test('the card of the toast is painted', () async {
      final toast = Toast(title: 'Saved');
      final window = Window(width: 400, height: 200, content: toast);
      window.theme = blueprintLightTheme;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final card = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.color == toast.background)
          .first;
      expect(card.rect, toast.bounds);
      expect(card.radiusX, 12);
    });

    test(
      'the toast in a right to left tree puts the buttons at the start',
      () async {
        final toast = Toast(title: 'Saved', buttonLabel: 'Undo');
        final window = Window(width: 400, height: 200, content: toast);
        await window.show();
        toast.flowDirection = FlowDirection.rightToLeft;
        window.updateLayout();

        // The text stands at the right of the card and the buttons at its left.
        expect(
          toast.titleLabel.bounds.right,
          closeTo(toast.bounds.right - toast.padding.right, 0.001),
        );
        expect(
          toast.closeButton.bounds.left,
          closeTo(toast.bounds.left + toast.padding.left, 0.001),
        );
      },
    );

    test('the toast holds its priority', () {
      expect(Toast(title: 'Saved').priority, ToastPriority.normal);
      expect(
        Toast(title: 'Saved', priority: ToastPriority.high).priority,
        ToastPriority.high,
      );
    });

    test('the action of the toast runs when the button is pressed', () async {
      var pressed = 0;
      final toast = Toast(
        title: 'Saved',
        buttonLabel: 'Undo',
        onButtonPressed: (toast) => pressed++,
      );
      final window = Window(width: 400, height: 200, content: toast);
      await window.show();
      window.updateLayout();

      final position = Point(
        toast.actionButton.bounds.left + 4,
        toast.actionButton.bounds.top + 4,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);

      expect(pressed, 1);
    });
  });

  group('ToastOverlay', () {
    test('the toast stands at the bottom of the content', () async {
      final toast = Toast(title: 'Saved');
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);
      // The toast comes up from the lower edge of the overlay.
      await Future<void>.delayed(_animation);
      window.updateLayout();

      expect(overlay.currentToast, same(toast));
      expect(
        toast.bounds.bottom,
        closeTo(
          overlay.bounds.bottom - ToastOverlay.defaultToastMargin.bottom,
          0.001,
        ),
      );
      final toastCenter = toast.bounds.left + toast.bounds.width / 2;
      final areaCenter = overlay.bounds.left + overlay.bounds.width / 2;
      expect(toastCenter, closeTo(areaCenter, 0.001));
    });

    test('the toast begins under the lower edge of the overlay', () async {
      final toast = Toast(title: 'Saved');
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);
      window.updateLayout();

      expect(overlay.showFactor, 0);
      expect(
        toast.bounds.top,
        closeTo(
          overlay.bounds.bottom - ToastOverlay.defaultToastMargin.bottom,
          0.001,
        ),
      );
    });

    test('the toast does not take the room of the content', () async {
      final content = Label(text: 'content');
      final overlay = ToastOverlay(child: content);
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      window.updateLayout();

      final room = content.bounds.size;
      overlay.addToast(
        Toast(title: 'A toast that is long enough to need room'),
      );
      window.updateLayout();

      expect(content.bounds.size, room);
    });

    test('the second toast stands in the stack with the first one', () async {
      final first = Toast(title: 'First');
      final second = Toast(title: 'Second');
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();

      overlay.addToast(first);
      overlay.addToast(second);

      // The stack has room for both toasts, so both stand on the screen.
      expect(overlay.visibleToasts, [second, first]);
      expect(overlay.queuedToasts, isEmpty);
      expect(overlay.currentToast, same(second));
    });

    test('the toasts of the stack stand one above the other', () async {
      final first = Toast(title: 'First');
      final second = Toast(title: 'Second');
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(first);
      overlay.addToast(second);
      await Future<void>.delayed(_animation);
      window.updateLayout();

      // The newest toast stands at the bottom of the overlay and the older
      // one stands above it, with the room of the stack between them.
      expect(
        second.bounds.bottom,
        closeTo(
          overlay.bounds.bottom - ToastOverlay.defaultToastMargin.bottom,
          0.001,
        ),
      );
      expect(
        first.bounds.bottom,
        closeTo(second.bounds.top - ToastOverlay.defaultStackGap, 0.001),
      );
      expect(first.bounds.top, lessThan(second.bounds.top));
    });

    test('the toast waits for its turn when the stack is full', () async {
      final toasts = [
        Toast(title: 'First'),
        Toast(title: 'Second'),
        Toast(title: 'Third'),
        Toast(title: 'Fourth'),
      ];
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      for (final toast in toasts) {
        overlay.addToast(toast);
      }

      // The stack holds three toasts, and the fourth one waits.
      expect(overlay.visibleToasts.length, 3);
      expect(overlay.queuedToasts, [toasts[3]]);
      expect(overlay.currentToast, same(toasts[2]));
    });

    test(
      'the toast with a high priority takes the place of the oldest toast',
      () async {
        final first = Toast(title: 'First', timeout: Duration.zero);
        final second = Toast(title: 'Second', timeout: Duration.zero);
        final third = Toast(title: 'Third', timeout: Duration.zero);
        final urgent = Toast(
          title: 'Urgent',
          timeout: Duration.zero,
          priority: ToastPriority.high,
        );
        final overlay = ToastOverlay(child: Label(text: 'content'));
        final window = Window(width: 400, height: 300, content: overlay);
        await window.show();
        overlay.addToast(first);
        overlay.addToast(second);
        overlay.addToast(third);

        overlay.addToast(urgent);
        await Future<void>.delayed(_animation);
        window.updateLayout();

        // The toast with the high priority comes at once, and the oldest
        // toast of the stack waits in the queue.
        expect(overlay.currentToast, same(urgent));
        expect(overlay.visibleToasts, [urgent, third, second]);
        expect(overlay.queuedToasts, [first]);
      },
    );

    test('the toast of the queue comes when a place frees up', () async {
      final first = Toast(title: 'First', timeout: Duration.zero);
      final second = Toast(title: 'Second', timeout: Duration.zero);
      final third = Toast(title: 'Third', timeout: Duration.zero);
      final fourth = Toast(title: 'Fourth', timeout: Duration.zero);
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(first);
      overlay.addToast(second);
      overlay.addToast(third);
      overlay.addToast(fourth);
      expect(overlay.queuedToasts, [fourth]);

      overlay.dismissToast(third);
      await Future<void>.delayed(_animation);
      window.updateLayout();

      // The place of the toast that is gone belongs to the toast that waited.
      expect(overlay.visibleToasts, [fourth, second, first]);
      expect(overlay.queuedToasts, isEmpty);
    });

    test('the escape key takes the newest toast away', () async {
      final button = Button(content: Label(text: 'press'));
      final first = Toast(title: 'First', timeout: Duration.zero);
      final second = Toast(title: 'Second', timeout: Duration.zero);
      final overlay = ToastOverlay(child: button);
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(first);
      overlay.addToast(second);
      button.focus();

      window.dispatchKeyDown('escape');
      await Future<void>.delayed(_animation);
      window.updateLayout();

      // The newest toast of the stack goes down, and the older one stays.
      expect(overlay.currentToast, same(first));
      expect(overlay.visibleToasts, [first]);
    });

    test('every toast of the stack has its own time', () async {
      final quick = Toast(
        title: 'Quick',
        timeout: const Duration(milliseconds: 60),
      );
      final slow = Toast(
        title: 'Slow',
        timeout: const Duration(milliseconds: 800),
      );
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(quick);
      overlay.addToast(slow);

      await Future<void>.delayed(const Duration(milliseconds: 450));
      window.updateLayout();

      // The quick toast is gone and the slow one stands.
      expect(overlay.visibleToasts, [slow]);
    });

    test('the toast that is shown again begins its time again', () async {
      final toast = Toast(
        title: 'Saved',
        timeout: const Duration(milliseconds: 500),
      );
      final dismissed = <Toast>[];
      final overlay = ToastOverlay(child: Label(text: 'content'))
        ..addToastDismissedHandler(dismissed.add);
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);

      // The toast comes again before its time is over, so its time begins
      // again.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      overlay.addToast(toast);
      await Future<void>.delayed(const Duration(milliseconds: 650));

      expect(dismissed, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(dismissed, [toast]);
    });

    test('the escape key takes the toast away', () async {
      final button = Button(content: Label(text: 'press'));
      final toast = Toast(title: 'Saved');
      final overlay = ToastOverlay(child: button);
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);
      button.focus();

      window.dispatchKeyDown('escape');
      await Future<void>.delayed(_animation);
      window.updateLayout();

      expect(overlay.currentToast, isNull);
    });

    test('the time of the toast takes it away', () async {
      final toast = Toast(
        title: 'Saved',
        timeout: const Duration(milliseconds: 50),
      );
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);

      await Future<void>.delayed(_animation);
      window.updateLayout();

      expect(overlay.currentToast, isNull);
    });

    test('the toast that is taken away leaves the stack', () async {
      final first = Toast(title: 'First', timeout: Duration.zero);
      final second = Toast(title: 'Second', timeout: Duration.zero);
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(first);
      overlay.addToast(second);

      overlay.dismissToast(first);
      await Future<void>.delayed(_animation);
      window.updateLayout();

      expect(overlay.currentToast, same(second));
      expect(overlay.visibleToasts, [second]);
      expect(overlay.queuedToasts, isEmpty);
    });

    test('the sign at the end of the card closes the toast', () async {
      final toast = Toast(title: 'Saved');
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);
      await Future<void>.delayed(_animation);
      window.updateLayout();

      final position = Point(
        toast.closeButton.bounds.left + 4,
        toast.closeButton.bounds.top + 4,
      );
      window.dispatchPointerDown(position);
      window.dispatchPointerUp(position);
      await Future<void>.delayed(_animation);
      window.updateLayout();

      expect(overlay.currentToast, isNull);
    });

    test('the program hears about the toast that is taken away', () async {
      final toast = Toast(title: 'Saved', timeout: Duration.zero);
      final dismissed = <Toast>[];
      final overlay = ToastOverlay(child: Label(text: 'content'))
        ..addToastDismissedHandler(dismissed.add);
      final window = Window(width: 400, height: 300, content: overlay);
      await window.show();
      overlay.addToast(toast);

      overlay.dismissToast(toast);
      await Future<void>.delayed(_animation);

      expect(dismissed, [toast]);
    });
  });
}
