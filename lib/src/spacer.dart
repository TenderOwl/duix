import 'geometry.dart';
import 'ui_element.dart';

/// An element that takes the leftover space of its container.
///
/// The spacer takes no space of its own and asks the container for the space
/// that is left over. A stack panel shares that space between the spacers it
/// holds, so the children that follow a spacer stand at the far end of the
/// panel.
///
/// The spacer draws nothing, so it is cheap in every sense.
final class Spacer extends UIElement {
  Spacer() {
    isExpanding = true;
  }

  @override
  Size measureCore(Size availableSize) => Size.zero;
}
