import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The look of a control that casts a soft shadow of the modern style.
StateValue<ControlLook> _shadowLook({double blur = 24, double offsetY = 8}) =>
    StateValue.constant(
      ControlLook(
        shadowColor: const Color(0x14000000),
        shadowBlur: blur,
        shadowOffsetY: offsetY,
      ),
    );

List<String> _texts(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

/// The commands that paint the body of [element] with its shadow.
List<DrawCommand> _shadowsOf(
  RecordingDrawingContext renderer,
  UIElement element,
) => renderer.commands.where((command) {
  final Paint paint;
  final Rect rect;
  switch (command) {
    case final DrawRectCommand value:
      paint = value.paint;
      rect = value.rect;
    case final DrawRoundedRectCommand value:
      paint = value.paint;
      rect = value.rect;
    default:
      return false;
  }
  return rect == element.bounds && paint.shadow != null;
}).toList();

void main() {
  group('the reach of a shadow', () {
    test('is the blur of the shadow and its shift', () {
      expect(
        shadowReach(
          const Shadow(Color(0x14000000), blurRadius: 24, offsetY: 8),
        ),
        44,
      );
      expect(shadowReach(const Shadow(Color(0x14000000), blurRadius: 16)), 24);
      expect(
        shadowReach(
          const Shadow(Color(0x14000000), blurRadius: 8, offsetX: -4),
        ),
        16,
      );
    });

    test('of a halo is the blur of the halo and half of its line', () {
      expect(glowReach(const Glow(Color(0xFF356AC3), blurRadius: 6)), 9);
      expect(
        glowReach(const Glow(Color(0xFF356AC3), blurRadius: 6), strokeWidth: 2),
        10,
      );
      expect(
        glowReach(
          const Glow(Color(0xFF356AC3), blurRadius: 4, width: 6),
          strokeWidth: 2,
        ),
        9,
      );
    });
  });

  group('the margin of an element', () {
    test('is nothing for a control that casts no shadow', () {
      final button = Button(content: Label(text: 'Buy'));

      expect(button.paintReach, 0);
      expect(button.paintMargin, 0);
    });

    test('holds the reach of the shadow of the look', () {
      final button = Button(content: Label(text: 'Buy'))..look = _shadowLook();

      expect(button.paintReach, 44);
      expect(button.paintMargin, 44);
    });

    test('holds the reach of the shadow a card casts by itself', () {
      final card = Card(content: Label(text: 'Buy'));

      expect(card.paintReach, 14);
    });

    test('holds the reach of the halo of the focus', () {
      final button = Button(content: Label(text: 'Buy'))
        ..focusRingGlow = 6
        ..focusRingWidth = 2;

      expect(button.paintReach, 10);
    });

    test('comes on top of the margin that the program set', () {
      final button = Button(content: Label(text: 'Buy'))
        ..look = _shadowLook()
        ..paintMargin = 10;

      expect(button.paintMargin, 54);
    });

    test('of a container holds the reach of the elements inside it', () {
      final button = Button(content: Label(text: 'Buy'))..look = _shadowLook();
      final stack = StackPanel(children: [button]);

      expect(stack.paintMargin, 0);
      expect(stack.subtreePaintMargin, 44);
    });

    test('of a container follows a change of the shadow inside it', () {
      final button = Button(content: Label(text: 'Buy'));
      final stack = StackPanel(children: [button]);

      expect(stack.subtreePaintMargin, 0);

      button.look = _shadowLook();

      expect(stack.subtreePaintMargin, 44);
    });

    test('of a container follows an element that joins it', () {
      final button = Button(content: Label(text: 'Buy'))..look = _shadowLook();
      final stack = StackPanel();

      expect(stack.subtreePaintMargin, 0);

      stack.children.add(button);

      expect(stack.subtreePaintMargin, 44);
    });
  });

  group('the damaged region of the window', () {
    test('holds the shadow of a control', () async {
      final button = Button(content: Label(text: 'OK'))..look = _shadowLook();
      final window = Window(width: 300, height: 200, content: button);

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      button.invalidatePaint();
      final damage = window.takePaintDamage()!;
      final bounds = button.bounds;

      expect(damage.left, bounds.left - 44 - UIElement.damageMargin);
      expect(damage.bottom, bounds.bottom + 44 + UIElement.damageMargin);
    });

    test('holds the shadow of a control inside a container', () async {
      final button = Button(content: Label(text: 'OK'))..look = _shadowLook();
      final stack = StackPanel(children: [button]);
      final window = Window(width: 300, height: 200, content: stack);

      await window.show();
      window.updateLayout();
      window.takePaintDamage();

      stack.invalidatePaint();
      final damage = window.takePaintDamage()!;

      expect(
        damage.left,
        lessThanOrEqualTo(button.bounds.left - 44 - UIElement.damageMargin),
      );
      expect(
        damage.bottom,
        greaterThanOrEqualTo(
          button.bounds.bottom + 44 + UIElement.damageMargin,
        ),
      );
    });
  });

  group('a frame that paints a part of the window', () {
    test('paints a control whose shadow falls into the region', () async {
      // The shadow of the button reaches 60 pixels, so the region around the
      // label that stands 50 pixels away lies inside of the shadow and outside
      // of the bounds of the panel that holds the button.
      final button = Button(content: Label(text: 'Shadow'))
        ..look = _shadowLook(blur: 40, offsetY: 0);
      final panel = StackPanel(children: [button]);
      final other = Label(text: 'Other');
      final window = Window(
        width: 600,
        height: 200,
        content: StackPanel(
          orientation: Orientation.horizontal,
          spacing: 50,
          children: [panel, other],
        ),
      );

      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.takePaintDamage();
      window.renderFrame(renderer);

      other.invalidatePaint();
      final damage = window.takePaintDamage()!;
      expect(damage.left, greaterThan(panel.bounds.right));

      final painted = RecordingDrawingContext();
      window.renderFrame(painted);

      expect(_shadowsOf(painted, button), isNotEmpty);
    });

    test('leaves a control alone that stands far from the region', () async {
      final button = Button(content: Label(text: 'Shadow'))
        ..look = _shadowLook(blur: 40, offsetY: 0);
      final panel = StackPanel(children: [button]);
      final other = Label(text: 'Other');
      final far = Label(text: 'Far');
      final window = Window(
        width: 900,
        height: 200,
        content: StackPanel(
          orientation: Orientation.horizontal,
          spacing: 50,
          children: [panel, other, far],
        ),
      );

      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.takePaintDamage();
      window.renderFrame(renderer);

      other.invalidatePaint();
      window.takePaintDamage();

      final painted = RecordingDrawingContext();
      window.renderFrame(painted);

      expect(_shadowsOf(painted, button), isNotEmpty);
      expect(_texts(painted), isNot(contains('Far')));
    });
  });

  group('the clip of the toasts', () {
    test('keeps the room of the shadows of the toasts', () async {
      final toast = Toast(title: 'Saved')..look = _shadowLook();
      final overlay = ToastOverlay(child: Label(text: 'content'));
      final window = Window(width: 400, height: 200, content: overlay);

      await window.show();
      window.updateLayout();
      overlay.addToast(toast);
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final clip = renderer.commands
          .whereType<PushClipRectCommand>()
          .map((command) => command.rect)
          .last;

      expect(clip.width, overlay.bounds.width + 2 * 44);
      expect(clip.height, overlay.bounds.height + 2 * 44);
    });
  });
}
