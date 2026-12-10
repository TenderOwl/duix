import 'breakpoint.dart';
import 'content_control.dart';
import 'geometry.dart';
import 'properties.dart';
import 'ui_element.dart';

/// A view that changes the state of other widgets when the window crosses a
/// breakpoint.
///
/// The view follows `AdwBreakpointView` of libadwaita: it holds the content of
/// the window and watches the size of the window. Every breakpoint of the view
/// has a condition and a list of setters.
///
/// When the condition of a breakpoint is met, every setter of it writes its
/// value into the property of its target. When the condition is not met any
/// more, every setter gives the value that the property had before the
/// breakpoint was applied back. A program that changes the property while the
/// breakpoint is applied loses its change: the value of the breakpoint comes
/// back.
///
/// The view watches the size of the window, and not the size of itself, so a
/// breakpoint of a view that stands in a part of the window belongs to the
/// whole window.
///
/// ```dart
/// final split = NavigationSplitView(sidebar: sidebar, content: content);
/// final view = BreakpointView(
///   content: split,
///   breakpoints: [
///     Breakpoint(
///       condition: const BreakpointCondition.maxWidth(400),
///       setters: [
///         BreakpointSetter(split, NavigationSplitView.collapsedProperty, true),
///       ],
///     ),
///   ],
/// );
/// ```
final class BreakpointView extends ContentControl {
  /// The view holds the content and watches the size of the window.
  BreakpointView({super.content, List<Breakpoint> breakpoints = const []})
    : _breakpoints = breakpoints;

  /// The breakpoints of the view.
  List<Breakpoint> get breakpoints => _breakpoints;
  set breakpoints(List<Breakpoint> value) {
    if (identical(_breakpoints, value)) return;
    _breakpoints = value;
    _evaluate();
  }

  List<Breakpoint> _breakpoints;

  /// The breakpoints that are applied right now.
  final Set<Breakpoint> _applied = <Breakpoint>{};

  /// The value that every property had before a breakpoint wrote into it.
  final _originalValues = <DuiProperty<dynamic, dynamic>, _OriginalValue>{};

  /// The window that the view watches.
  WindowHost? _watchedWindow;

  @override
  void onMounted() {
    super.onMounted();
    final host = window;
    if (host == null) return;
    _watchedWindow = host;
    host.addSizeChangedListener(_sizeChanged);
    // A window that was made narrow already has a size, so the breakpoints are
    // checked right away.
    _evaluate();
  }

  @override
  void onUnmounted() {
    _watchedWindow?.removeSizeChangedListener(_sizeChanged);
    _watchedWindow = null;
    super.onUnmounted();
  }

  /// Whether the breakpoint is applied right now.
  ///
  /// The breakpoint is applied while its condition is met.
  bool isApplied(Breakpoint breakpoint) => _applied.contains(breakpoint);

  /// Checks the breakpoints against the size of the window.
  void _sizeChanged(Size size) => _evaluate();

  /// Applies the breakpoints that are met and takes back the others.
  void _evaluate() {
    final host = _watchedWindow;
    if (host == null) return;
    final size = host.logicalSize;
    final met = <Breakpoint>{};
    for (final breakpoint in _breakpoints) {
      if (breakpoint.condition.isMet(size)) met.add(breakpoint);
    }
    if (_sameBreakpoints(met, _applied)) return;

    // The properties that no applied breakpoint writes into anymore give the
    // value that they had before back.
    final entries =
        List<MapEntry<DuiProperty<dynamic, dynamic>, _OriginalValue>>.of(
          _originalValues.entries,
        );
    for (final entry in entries) {
      if (_writesProperty(met, entry.key)) continue;
      _originalValues.remove(entry.key);
      entry.value.target.setValue(entry.key, entry.value.value);
    }

    // The applied breakpoints write their values again, so the last one of
    // them wins.
    for (final breakpoint in met) {
      _apply(breakpoint);
    }

    _applied
      ..clear()
      ..addAll(met);
  }

  /// Writes the values of the setters of the breakpoint.
  void _apply(Breakpoint breakpoint) {
    for (final setter in breakpoint.setters) {
      final property = setter.property;
      // The value that the property had before the first breakpoint wrote into
      // it is the value that comes back.
      _originalValues.putIfAbsent(
        property,
        () => _OriginalValue(setter.target, setter.target.getValue(property)),
      );
      setter.target.setValue(property, setter.value);
    }
  }

  /// Whether one of the breakpoints writes into the property.
  bool _writesProperty(
    Set<Breakpoint> breakpoints,
    DuiProperty<dynamic, dynamic> property,
  ) {
    for (final breakpoint in breakpoints) {
      for (final setter in breakpoint.setters) {
        if (identical(setter.property, property)) return true;
      }
    }
    return false;
  }

  /// Whether the two sets hold the same breakpoints.
  bool _sameBreakpoints(Set<Breakpoint> first, Set<Breakpoint> second) =>
      first.length == second.length && first.every(second.contains);
}

/// The value that a property had before a breakpoint wrote into it.
final class _OriginalValue {
  _OriginalValue(this.target, this.value);

  /// The widget that owns the property.
  final PropertyOwner target;

  /// The value of the property.
  final Object? value;
}
