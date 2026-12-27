import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'ui_element.dart';

/// Where an overlay child stands inside the area of the overlay.
///
/// The alignment says where the child stands and not how big it is: a child
/// keeps the size it asks for, unless the alignment stretches it along an
/// axis.
final class OverlayAlignment {
  const OverlayAlignment({
    this.horizontal = HorizontalAlignment.start,
    this.vertical = VerticalAlignment.top,
  });

  /// Where the child stands along the horizontal axis.
  ///
  /// The start of the axis is the left edge of the area in a tree with the
  /// left to right direction and the right edge in a tree with the right to
  /// left direction.
  final HorizontalAlignment horizontal;

  /// Where the child stands along the vertical axis.
  final VerticalAlignment vertical;

  /// The alignment of an overlay child that was added without one.
  static const defaultAlignment = OverlayAlignment();
}

/// A container that puts its children on top of each other.
///
/// The overlay follows `GtkOverlay` of GTK 4: the first child is the main
/// child and it takes the whole area of the overlay, and every other child is
/// an overlay above it. An overlay keeps the size it asks for and stands where
/// its alignment says, so a badge stands in the corner of a picture without
/// taking the room of the picture.
///
/// The alignment of an overlay comes from [addOverlay]. A child that was put
/// into the overlay as a plain child stands at the start of the area, at its
/// top.
final class Overlay extends Panel {
  Overlay({UIElement? child, Iterable<UIElement> overlays = const []}) {
    if (child != null) this.child = child;
    for (final overlay in overlays) {
      addOverlay(overlay);
    }
  }

  final _alignments = <UIElement, OverlayAlignment>{};
  UIElement? _child;

  /// The child that stands under the overlays.
  ///
  /// The main child takes the whole area of the overlay, and the overlays
  /// stand above it. The main child is kept apart from the overlays, so a
  /// program may put the overlays in place before it puts the main child.
  UIElement? get child => _child;

  /// Replaces the main child of the overlay.
  ///
  /// The child that was the main one leaves the overlay, and the new one
  /// stands under the overlays that are already there.
  set child(UIElement? value) {
    if (identical(_child, value)) return;
    final current = _child;
    if (value != null) {
      if (value.logicalParent != null) {
        throw StateError('The child already belongs to another parent.');
      }
      _child = value;
      // The main child stands under the overlays, so it takes the first
      // place among the children.
      children.insert(0, value);
      if (current != null) children.remove(current);
      return;
    }
    _child = null;
    if (current != null) children.remove(current);
  }

  /// The children that stand above the main child.
  List<UIElement> get overlays {
    final child = _child;
    if (child == null) return List<UIElement>.unmodifiable(children);
    return List<UIElement>.unmodifiable(
      children.where((element) => !identical(element, child)),
    );
  }

  /// Adds a child above the main child.
  ///
  /// The alignment says where the child stands inside the area of the
  /// overlay. The child keeps the size it asks for, unless the alignment
  /// stretches it.
  void addOverlay(
    UIElement child, {
    HorizontalAlignment horizontal = HorizontalAlignment.start,
    VerticalAlignment vertical = VerticalAlignment.top,
  }) {
    if (identical(child, _child)) {
      throw StateError('The main child cannot stand above itself.');
    }
    children.add(child);
    _alignments[child] = OverlayAlignment(
      horizontal: horizontal,
      vertical: vertical,
    );
  }

  /// The alignment of an overlay child.
  ///
  /// A child that was put into the overlay as a plain child stands at the
  /// start of the area, at its top.
  OverlayAlignment alignmentOf(UIElement child) =>
      _alignments[child] ?? OverlayAlignment.defaultAlignment;

  /// Removes an overlay child.
  void removeOverlay(UIElement child) {
    if (identical(child, _child)) {
      throw StateError('The main child cannot be taken away as an overlay.');
    }
    final index = children.indexOf(child);
    if (index < 0) return;
    _alignments.remove(child);
    children.removeAt(index);
  }

  @override
  void removeChild(UIElement child) {
    _alignments.remove(child);
    if (identical(child, _child)) _child = null;
    super.removeChild(child);
  }

  @override
  Size measureCore(Size availableSize) {
    var width = 0.0;
    var height = 0.0;
    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.measure(availableSize);
      if (size.width > width) width = size.width;
      if (size.height > height) height = size.height;
    }
    return Size(width, height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final base = child;
    if (base != null && base.isVisible) {
      base.arrange(finalRect);
    }
    for (final overlay in overlays) {
      if (!overlay.isVisible) continue;
      overlay.arrange(
        _place(finalRect, overlay.desiredSize, alignmentOf(overlay)),
      );
    }
  }

  @override
  void renderCore(DrawingContext context) {
    final base = child;
    if (base != null) base.render(context);
    for (final overlay in overlays) {
      overlay.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The overlay that was added last stands on top of the others.
    for (final overlay in overlays.reversed) {
      if (!overlay.isVisible) continue;
      final hit = overlay.hitTest(position);
      if (hit != null) return hit;
    }
    final base = child;
    if (base != null) return base.hitTest(position);
    return null;
  }

  /// The place of an overlay child inside the area of the overlay.
  Rect _place(Rect area, Size size, OverlayAlignment alignment) {
    final horizontal = alignment.horizontal;
    final vertical = alignment.vertical;
    final width = horizontal == HorizontalAlignment.stretch
        ? area.width
        : math.min(size.width, area.width);
    final height = vertical == VerticalAlignment.stretch
        ? area.height
        : math.min(size.height, area.height);
    final left = switch (horizontal) {
      HorizontalAlignment.left => area.left,
      HorizontalAlignment.right => area.right - width,
      HorizontalAlignment.center => area.left + (area.width - width) / 2,
      HorizontalAlignment.start =>
        isRightToLeft ? area.right - width : area.left,
      HorizontalAlignment.end => isRightToLeft ? area.left : area.right - width,
      HorizontalAlignment.stretch => area.left,
    };
    final top = switch (vertical) {
      VerticalAlignment.top => area.top,
      VerticalAlignment.bottom => area.bottom - height,
      VerticalAlignment.center => area.top + (area.height - height) / 2,
      VerticalAlignment.stretch => area.top,
    };
    return Rect.fromLTWH(left, top, width, height);
  }
}
