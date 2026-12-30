import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'animation.dart';
import 'button.dart';
import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'label.dart';
import 'path.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';
import 'ui_element.dart';

/// The answer of a dialog.
enum DialogResult {
  /// The program accepted the action of the dialog.
  ok,

  /// The program refused the action of the dialog.
  cancel,

  /// The program accepted the action of the dialog.
  yes,

  /// The program refused the action of the dialog.
  no,

  /// The dialog was closed without an answer.
  close,
}

/// The text of the button of an answer.
extension DialogResultLabel on DialogResult {
  /// The name of the answer on the button of it.
  String get label => switch (this) {
    DialogResult.ok => 'OK',
    DialogResult.cancel => 'Cancel',
    DialogResult.yes => 'Yes',
    DialogResult.no => 'No',
    DialogResult.close => 'Close',
  };
}

/// The layer of a window that holds the open dialog.
///
/// The layer stands above the content of the window and above the popup. A
/// dialog is modal: the layer takes the clicks that fall outside of the
/// dialog, so the content under the dialog does not react to them, and the
/// content under the dialog is dimmed.
///
/// The layer is not a part of the tree of the content: the window keeps it
/// aside, measures it over the whole window and draws it over everything else.
final class DialogLayer extends Control {
  DialogLayer() {
    // The layer takes part in the layout and in the drawing only while a
    // dialog stands on the screen.
    isVisible = false;
  }

  /// The color of the veil over the content of the window.
  ///
  /// The veil is the black of the theme at a quarter of its strength: it has
  /// to tell the user that the content under the dialog waits for the answer,
  /// and a veil that is weaker than that does not say it.
  static const defaultDimColor = Color(0x40000000);

  /// The room around a dialog that stands in the middle of the window.
  ///
  /// The dialog needs room on both sides of it, so a window that is too
  /// narrow for it cannot hold it in the middle.
  static const double dialogMargin = 32.0;

  /// The room above and below a dialog that stands in the middle of the window.
  ///
  /// The dialog needs room above and below it, so a window that is too low
  /// for it cannot hold it in the middle.
  static const double dialogVerticalMargin = 64.0;

  UIElement? _content;
  Control? _focusBeforeOpen;

  /// The dialog that stands on the screen, if there is one.
  UIElement? get content => _content;

  /// Whether a dialog stands on the screen.
  bool get isOpen => _content != null;

  /// The rectangle the dialog occupies.
  Rect get dialogRect => _content?.bounds ?? Rect.zero;

  /// The color of the veil over the content of the window.
  Color get dimColor => defaultDimColor;

  /// Shows the dialog over the content of the window.
  ///
  /// The dialog takes the focus, and the focus goes back to the control that
  /// had it when the dialog goes away.
  void open(UIElement content) {
    if (content.logicalParent != null) {
      throw StateError('The dialog already belongs to another parent.');
    }
    _content
      ?..attachToParent(null)
      ..mountTo(null);
    _content = content;
    content
      ..attachToParent(this)
      ..mountTo(window);
    isVisible = true;
    invalidateMeasure();
    _focusBeforeOpen = window?.focusedElement;
    if (content is Control) content.focus();
  }

  /// Takes the dialog away.
  void close() {
    final content = _content;
    if (content == null) return;
    _content = null;
    content
      ..attachToParent(null)
      ..mountTo(null);
    isVisible = false;
    invalidateMeasure();
    final previous = _focusBeforeOpen;
    _focusBeforeOpen = null;
    if (previous != null && previous.isMounted) previous.focus();
  }

  @override
  bool get isFocusable => false;

  @override
  Iterable<UIElement> get logicalChildren =>
      _content == null ? const [] : [_content!];

  @override
  void removeChild(UIElement child) {
    if (!identical(child, _content)) return;
    _content = null;
    isVisible = false;
  }

  @override
  Size measureCore(Size availableSize) {
    final content = _content;
    if (content == null) return Size.zero;
    final size = content.measure(availableSize);
    if (content is! Dialog) return size;
    // The dialog changes its shape with the size of the window: a window that
    // is too narrow or too low for it holds a sheet at its bottom. The layer
    // decides the shape again on every measure, so the dialog follows the
    // window when it changes its size.
    final presentation = _presentationFor(content, availableSize);
    if (content.resolvedPresentation == presentation) return size;
    content.resolvedPresentation = presentation;
    return content.measure(availableSize);
  }

  /// The shape that the dialog takes in the window.
  ///
  /// A window that is too narrow for the dialog or too low for it cannot hold
  /// it in the middle, so the dialog becomes a sheet at the bottom of the
  /// window. A program that wants one shape in every window names it.
  ///
  /// The card is the shape that needs the most room, so the window is too
  /// small for the dialog when the card does not fit into it. The size of the
  /// card does not depend on the shape the dialog has right now, so the
  /// decision does not change from one measure to the next.
  DialogPresentation _presentationFor(Dialog dialog, Size availableSize) {
    final asked = dialog.presentation;
    if (asked != DialogPresentation.auto) return asked;
    final card = dialog.measureCard(availableSize);
    if (availableSize.width < card.width + dialogMargin) {
      return DialogPresentation.bottomSheet;
    }
    if (availableSize.height < card.height + dialogVerticalMargin) {
      return DialogPresentation.bottomSheet;
    }
    return DialogPresentation.dialog;
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = _content;
    if (content == null) return;
    final size = content.desiredSize;
    if (content is Dialog && content.isSheet) {
      // The sheet stands at the bottom of the window and takes the whole
      // width of it.
      final height = math.min(size.height, finalRect.height);
      content.arrange(
        Rect.fromLTWH(
          finalRect.left,
          finalRect.bottom - height,
          finalRect.width,
          height,
        ),
      );
      return;
    }
    // The dialog stands in the middle of the window.
    final width = size.width > finalRect.width ? finalRect.width : size.width;
    final height = size.height > finalRect.height
        ? finalRect.height
        : size.height;
    content.arrange(
      Rect.fromLTWH(
        finalRect.left + (finalRect.width - width) / 2,
        finalRect.top + (finalRect.height - height) / 2,
        width,
        height,
      ),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    final content = _content;
    if (content == null) return;
    // The veil over the content of the window: the dialog is modal, so the
    // content under it is quiet.
    context.drawRect(bounds, Paint(dimColor));
    content.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    final content = _content;
    if (content == null) return null;
    if (!content.bounds.contains(position)) return null;
    return content.hitTest(position);
  }
}

/// The way a dialog stands in the window.
///
/// A dialog of a desktop changes its shape with the window it stands in: while
/// the window has room for it, the dialog stands in the middle of it, and when
/// the window is too narrow or too low for it, the dialog becomes a sheet at
/// the bottom of the window.
enum DialogPresentation {
  /// The layer of the window decides the shape of the dialog.
  ///
  /// The dialog stands in the middle of the window while the window has room
  /// for it, and it becomes a sheet when the window is too narrow or too low.
  auto,

  /// The dialog stands in the middle of the window.
  dialog,

  /// The dialog stands at the bottom of the window as a sheet.
  bottomSheet,
}

/// A modal dialog over the content of a window.
///
/// The dialog holds a title, a body and the buttons of the answer. It lives
/// inside the window: the content of the window is dimmed under it and does
/// not react to the clicks, and the Escape key closes the dialog.
///
/// The dialog is not a part of the tree of the content: the program shows it
/// with [show] and waits for the answer.
final class Dialog extends Control with ControlLookMixin<Dialog> {
  Dialog({String title = '', UIElement? content}) {
    setValue(titleProperty, title);
    // The title of a dialog is the name of the question, so it stands out of
    // the text of it: it is bigger and half bold.
    _titleLabel = Label(text: title)
      ..fontSize = titleFontSize
      ..fontWeight = titleFontWeight
      ..addCssClass('title');
    _content = content;
    content?.attachToParent(this);
    // A dialog never takes less room than the smallest width of it and never
    // more than the biggest one, so its text wraps and the card keeps its
    // shape in every window.
    minWidth = defaultMinWidth;
    maxWidth = defaultMaxWidth;
    // The dialog keeps the keyboard inside itself, so the Tab walks through
    // the controls of the dialog and not through the content under it.
    isFocusScope = true;
    addHandler(UIElement.keyDown, _keyDown);
    // The handle of a sheet takes the sheet for a drag, so the dialog watches
    // the pointer itself.
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
  }

  /// The title of a dialog that says nothing.
  static const defaultTitle = '';

  /// The size of the font of the title of a dialog.
  static const defaultTitleFontSize = 16.0;

  /// The weight of the font of the title of a dialog.
  ///
  /// The weight of 600 is the weight of a title: the text stands out of the
  /// text around it without the weight of a bold text, which is a shout.
  static const defaultTitleFontWeight = 600;

  /// The fill of a dialog.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the frame of a dialog.
  static const defaultBorderColor = StateValue.constant(Color(0x1F000000));

  /// The width of the frame of a dialog.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the dialog.
  static const defaultCornerRadius = 12.0;

  /// The smoothing of the corners of a dialog.
  static const defaultCornerSmoothing = 0.0;

  /// The room around the parts of a dialog.
  static const defaultPadding = EdgeInsets.all(16);

  /// The room between the title of a dialog and its body.
  ///
  /// The title and the body of a dialog tell one thing, so the room between
  /// them is short: the title stands over the text that it names.
  static const defaultTitleGap = 8.0;

  /// The room between the body of a dialog and the buttons of the answer.
  ///
  /// The buttons of the answer are a group of their own, and the room tells
  /// them from the body of the dialog.
  static const defaultActionsGap = 24.0;

  /// The room between the buttons of a dialog.
  static const defaultButtonGap = 8.0;

  /// The room between the groups of the buttons of a dialog.
  ///
  /// The buttons that stand apart from the answer keep their own place, and
  /// the room between them and the answer tells the groups from each other.
  static const defaultGroupGap = 24.0;

  /// The smallest width of a dialog.
  ///
  /// The dialog never takes less room than this, so a short question still
  /// stands in the middle of the window as a card.
  static const double defaultMinWidth = 320.0;

  /// The biggest width of a dialog.
  ///
  /// The text of a dialog wraps at this width, so a long question reads as a
  /// few lines and not as one long line.
  static const double defaultMaxWidth = 440.0;

  /// The radius of the upper corners of a sheet.
  ///
  /// A sheet stands at the bottom of the window, so only its upper corners
  /// are round: the lower ones follow the edge of the window.
  static const double defaultSheetCornerRadius = 16.0;

  /// The width of the handle of a sheet.
  static const double defaultHandleWidth = 36.0;

  /// The height of the handle of a sheet.
  static const double defaultHandleHeight = 4.0;

  /// The room around the handle of a sheet.
  static const double defaultHandleGap = 12.0;

  /// The width below which the buttons of a sheet stand in a stack.
  ///
  /// A row of buttons needs room for the words of them, so a narrow sheet
  /// stands its buttons in a stack and every button takes the whole width.
  static const double defaultStackedButtonsWidth = 360.0;

  /// The color of the handle of a sheet.
  static const Color defaultHandleColor = Color(0x598A9099);

  /// The color of the shadow under a sheet.
  static const Color defaultSheetShadowColor = Color(0x1F000000);

  /// The softness of the shadow under a sheet.
  static const double defaultSheetShadowBlur = 24.0;

  /// The shift of the shadow under a sheet.
  ///
  /// The shadow of a sheet falls up, because the sheet stands at the bottom
  /// of the window and the light comes from above.
  static const double defaultSheetShadowOffsetY = -6.0;

  /// The room around the handle where the press takes the sheet.
  ///
  /// The handle is a thin capsule, and a press on it has to be easy to make,
  /// so the place that takes the sheet for a drag is bigger than the handle.
  static const double defaultSheetGrabPadding = 10.0;

  /// The share of the height of the sheet that has to pass for the sheet to
  /// go away.
  static const double defaultSheetDismissFraction = 0.25;

  /// The smallest distance the sheet has to travel for it to go away.
  static const double defaultSheetDismissDistance = 64.0;

  /// The time the sheet takes to come back or to go away.
  static const Duration defaultSheetAnimationDuration = Duration(
    milliseconds: 180,
  );

  /// The title of the dialog.
  static const titleProperty = DuiProperty<Dialog, String>(
    name: 'title',
    defaultValue: defaultTitle,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the title of the dialog.
  static const titleFontSizeProperty = DuiProperty<Dialog, double>(
    name: 'titleFontSize',
    defaultValue: defaultTitleFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The weight of the font of the title of the dialog.
  static const titleFontWeightProperty = DuiProperty<Dialog, int>(
    name: 'titleFontWeight',
    defaultValue: defaultTitleFontWeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the title of the dialog and its body.
  static const titleGapProperty = DuiProperty<Dialog, double>(
    name: 'titleGap',
    defaultValue: defaultTitleGap,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The room between the body of the dialog and the buttons of the answer.
  static const actionsGapProperty = DuiProperty<Dialog, double>(
    name: 'actionsGap',
    defaultValue: defaultActionsGap,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The room between the groups of the buttons of the dialog.
  static const groupGapProperty = DuiProperty<Dialog, double>(
    name: 'groupGap',
    defaultValue: defaultGroupGap,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The shape that the dialog takes in the window.
  static const presentationProperty = DuiProperty<Dialog, DialogPresentation>(
    name: 'presentation',
    defaultValue: DialogPresentation.auto,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the upper corners of a sheet.
  static const sheetCornerRadiusProperty = DuiProperty<Dialog, double>(
    name: 'sheetCornerRadius',
    defaultValue: defaultSheetCornerRadius,
    affectsPaint: true,
  );

  /// The color of the handle of a sheet.
  static const handleColorProperty = DuiProperty<Dialog, Color>(
    name: 'handleColor',
    defaultValue: defaultHandleColor,
    affectsPaint: true,
  );

  /// The color of the shadow under a sheet.
  static const sheetShadowColorProperty = DuiProperty<Dialog, Color>(
    name: 'sheetShadowColor',
    defaultValue: defaultSheetShadowColor,
    affectsPaint: true,
  );

  /// The width below which the buttons of a sheet stand in a stack.
  static const stackedButtonsWidthProperty = DuiProperty<Dialog, double>(
    name: 'stackedButtonsWidth',
    defaultValue: defaultStackedButtonsWidth,
    affectsMeasure: true,
  );

  /// The share of the height of a sheet that has to pass for it to go away.
  static const sheetDismissFractionProperty = DuiProperty<Dialog, double>(
    name: 'sheetDismissFraction',
    defaultValue: defaultSheetDismissFraction,
    affectsPaint: true,
  );

  /// The smallest distance a sheet has to travel for it to go away.
  static const sheetDismissDistanceProperty = DuiProperty<Dialog, double>(
    name: 'sheetDismissDistance',
    defaultValue: defaultSheetDismissDistance,
    affectsPaint: true,
  );

  /// The time a sheet takes to come back or to go away.
  static const sheetAnimationDurationProperty = DuiProperty<Dialog, Duration>(
    name: 'sheetAnimationDuration',
    defaultValue: defaultSheetAnimationDuration,
    affectsPaint: true,
  );

  /// The room around the handle where the press takes the sheet.
  static const sheetGrabPaddingProperty = DuiProperty<Dialog, double>(
    name: 'sheetGrabPadding',
    defaultValue: defaultSheetGrabPadding,
    affectsPaint: true,
  );

  /// The fill of the dialog.
  static const backgroundProperty = DuiProperty<Dialog, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the dialog.
  static const borderColorProperty = DuiProperty<Dialog, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the dialog.
  static const borderWidthProperty = DuiProperty<Dialog, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the dialog.
  static const cornerRadiusProperty = DuiProperty<Dialog, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the dialog.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the dialog.
  /// A bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it, so a dialog of a
  /// large radius looks softer.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<Dialog, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  /// The room around the parts of the dialog.
  static const paddingProperty = DuiProperty<Dialog, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The look of the body of the dialog.
  static const lookProperty = DuiProperty<Dialog, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  late final Label _titleLabel;
  UIElement? _content;
  late final _buttons = _DialogButtons(this);
  late final _leadingButtons = _DialogButtons(this);
  Completer<DialogResult>? _completer;
  DialogLayer? _layer;
  DialogResult? _result;
  final _closedHandlers = <void Function(Dialog dialog)>[];

  // The drag of a sheet by its handle.
  double _sheetDragOffset = 0;
  double _dragStartY = 0;
  bool _isDraggingSheet = false;
  double _dismissTarget = -1;
  ValueAnimation? _sheetAnimation;

  @override
  DuiProperty<Dialog, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The title of the dialog.
  String get title => getValue(titleProperty);
  set title(String value) {
    if (title == value) return;
    setValue(titleProperty, value);
    _titleLabel.text = value;
    invalidateMeasure();
  }

  /// The size of the font of the title of the dialog.
  double get titleFontSize => getValue(titleFontSizeProperty);
  set titleFontSize(double value) {
    if (titleFontSize == value) return;
    setValue(titleFontSizeProperty, value);
    _titleLabel.fontSize = value;
    invalidateMeasure();
  }

  /// The weight of the font of the title of the dialog.
  int get titleFontWeight => getValue(titleFontWeightProperty);
  set titleFontWeight(int value) {
    if (titleFontWeight == value) return;
    setValue(titleFontWeightProperty, value);
    _titleLabel.fontWeight = value;
    invalidateMeasure();
  }

  /// The room between the title of the dialog and its body.
  double get titleGap => getValue(titleGapProperty);
  set titleGap(double value) {
    if (titleGap == value) return;
    setValue(titleGapProperty, value);
    invalidateMeasure();
  }

  /// The room between the body of the dialog and the buttons of the answer.
  double get actionsGap => getValue(actionsGapProperty);
  set actionsGap(double value) {
    if (actionsGap == value) return;
    setValue(actionsGapProperty, value);
    invalidateMeasure();
  }

  /// The room between the groups of the buttons of the dialog.
  double get groupGap => getValue(groupGapProperty);
  set groupGap(double value) {
    if (groupGap == value) return;
    setValue(groupGapProperty, value);
    invalidateMeasure();
  }

  /// The shape that the dialog takes in the window.
  ///
  /// The layer of the window sets the shape of the dialog when the shape is
  /// [DialogPresentation.auto], so a dialog changes its shape with the size
  /// of the window. A program that wants one shape in every window names it.
  ///
  /// The shape that the dialog really has is [resolvedPresentation]: the
  /// layer of the window decides it, and it changes when the window changes
  /// its size.
  DialogPresentation get presentation => getValue(presentationProperty);
  set presentation(DialogPresentation value) {
    if (presentation == value) return;
    setValue(presentationProperty, value);
    invalidateMeasure();
  }

  /// The shape that the dialog really takes in the window.
  ///
  /// The layer of the window decides the shape when the program asks for
  /// [DialogPresentation.auto], and it tells the dialog the shape it has
  /// chosen. The dialog follows the window: a window that becomes small holds
  /// the dialog as a sheet, and a window that grows holds it as a card.
  DialogPresentation get resolvedPresentation => _resolvedPresentation;
  DialogPresentation _resolvedPresentation = DialogPresentation.dialog;

  set resolvedPresentation(DialogPresentation value) {
    if (_resolvedPresentation == value) return;
    _resolvedPresentation = value;
    invalidateMeasure();
  }

  /// Whether the dialog stands as a sheet at the bottom of the window.
  bool get isSheet => resolvedPresentation == DialogPresentation.bottomSheet;

  /// The radius of the upper corners of a sheet.
  double get sheetCornerRadius => getValue(sheetCornerRadiusProperty);
  set sheetCornerRadius(double value) =>
      setValue(sheetCornerRadiusProperty, value);

  /// The color of the handle of a sheet.
  Color get handleColor => getValue(handleColorProperty);
  set handleColor(Color value) => setValue(handleColorProperty, value);

  /// The color of the shadow under a sheet.
  Color get sheetShadowColor => getValue(sheetShadowColorProperty);
  set sheetShadowColor(Color value) =>
      setValue(sheetShadowColorProperty, value);

  /// The width below which the buttons of a sheet stand in a stack.
  double get stackedButtonsWidth => getValue(stackedButtonsWidthProperty);
  set stackedButtonsWidth(double value) =>
      setValue(stackedButtonsWidthProperty, value);

  /// The share of the height of a sheet that has to pass for it to go away.
  ///
  /// A sheet that the user drags down goes away when it has travelled this
  /// share of its height, or the smallest distance of it, whichever of the two
  /// is the longer.
  double get sheetDismissFraction => getValue(sheetDismissFractionProperty);
  set sheetDismissFraction(double value) =>
      setValue(sheetDismissFractionProperty, value);

  /// The smallest distance a sheet has to travel for it to go away.
  double get sheetDismissDistance => getValue(sheetDismissDistanceProperty);
  set sheetDismissDistance(double value) =>
      setValue(sheetDismissDistanceProperty, value);

  /// The time a sheet takes to come back or to go away.
  Duration get sheetAnimationDuration =>
      getValue(sheetAnimationDurationProperty);
  set sheetAnimationDuration(Duration value) =>
      setValue(sheetAnimationDurationProperty, value);

  /// The room around the handle where the press takes the sheet.
  double get sheetGrabPadding => getValue(sheetGrabPaddingProperty);
  set sheetGrabPadding(double value) =>
      setValue(sheetGrabPaddingProperty, value);

  /// Whether the user holds the sheet by its handle right now.
  bool get isSheetDragging => _isDraggingSheet;

  /// How far the sheet has travelled down under the hand of the user.
  double get sheetDragOffset => _sheetDragOffset;

  /// The room around the parts of the dialog.
  ///
  /// The top of a sheet holds the handle, so the room above the title of a
  /// sheet is bigger than the room around the other parts of it.
  EdgeInsets get resolvedPadding => _paddingOf(isSheet);

  /// The room around the parts of the dialog in the given shape.
  EdgeInsets _paddingOf(bool sheet) {
    if (!sheet) return padding;
    return EdgeInsets.only(
      left: padding.left,
      top: padding.top + defaultHandleHeight + defaultHandleGap * 2,
      right: padding.right,
      bottom: padding.bottom,
    );
  }

  /// The place of the handle of a sheet.
  ///
  /// The handle stands in the middle of the upper edge of the sheet, so the
  /// user sees that the sheet can be dragged away. The handle travels with
  /// the sheet while the user drags it.
  Rect get handleRect => Rect.fromLTWH(
    bounds.left + (bounds.width - defaultHandleWidth) / 2,
    bounds.top + padding.top + defaultHandleGap + _sheetDragOffset,
    defaultHandleWidth,
    defaultHandleHeight,
  );

  /// The place around the handle that takes a press for a drag of the sheet.
  ///
  /// The handle is a thin capsule, so the place that takes the sheet for a
  /// drag is bigger than the handle itself: a press near it has to be easy
  /// to make.
  Rect get handleGrabRect => handleRect.inflate(sheetGrabPadding);

  /// The fill of the dialog.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the dialog that fits the state of it right now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the frame of the dialog.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame that fits the state of the dialog right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0x1F000000);

  /// The width of the frame of the dialog.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The radius of the corners of the dialog.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the dialog that is concentric with the
  /// surface the dialog stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the dialog.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the dialog really has.
  ///
  /// The smoothing of a dialog without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  @override
  EdgeInsets get contentInsets => padding;

  /// The room around the parts of the dialog.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The body of the dialog.
  UIElement? get content => _content;
  set content(UIElement? value) {
    if (identical(_content, value)) return;
    if (value?.logicalParent != null) {
      throw StateError('The content already belongs to another parent.');
    }
    final old = _content;
    _content = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The label of the title of the dialog.
  ///
  /// The label is a part of the dialog, so a program may read the text of the
  /// title and the size of its font from it.
  Label get titleLabel => _titleLabel;

  /// The buttons of the answer at the end of the dialog.
  ///
  /// The buttons stand at the end of the row of the buttons, and the last of
  /// them stands at the very end of it: the answer of the program is the one
  /// that the eye finds last and the Return key of the keyboard takes.
  List<Button> get buttons => _buttons;

  /// The buttons that stand apart from the answer.
  ///
  /// The buttons of this group stand at the start of the row of the buttons,
  /// and the room between the groups tells them from the answer. A dialog of a
  /// question keeps the way out of it away from the answers of the question.
  List<Button> get leadingButtons => _leadingButtons;

  /// The answer of the closed dialog.
  DialogResult? get result => _result;

  /// Whether the dialog stands on the screen.
  bool get isOpen => _layer?.isOpen ?? false;

  /// Shows the dialog over the content of the window and waits for the answer.
  ///
  /// The window is the window of the dialog when the dialog lives in a tree,
  /// and the window that the program names otherwise. The method throws when
  /// there is no window to show the dialog in.
  Future<DialogResult> show({WindowHost? window}) {
    final host = window ?? this.window;
    final layer = host?.dialogLayer;
    if (host == null || layer == null) {
      throw StateError('The dialog needs a window to be shown in.');
    }
    final completer = Completer<DialogResult>();
    _completer = completer;
    _layer = layer;
    layer.open(this);
    return completer.future;
  }

  /// Takes the dialog away with the answer.
  void close(DialogResult result) {
    final layer = _layer;
    if (layer == null) return;
    _layer = null;
    _result = result;
    // The sheet goes back to its place before it goes away.
    _sheetAnimation?.stop();
    _sheetDragOffset = 0;
    _isDraggingSheet = false;
    _dismissTarget = -1;
    layer.close();
    final completer = _completer;
    _completer = null;
    completer?.complete(result);
    for (final handler in List<void Function(Dialog dialog)>.of(
      _closedHandlers,
    )) {
      handler(this);
    }
  }

  /// Adds a handler that runs when the dialog is taken away.
  void addClosedHandler(void Function(Dialog dialog) handler) =>
      _closedHandlers.add(handler);

  /// Removes a handler that runs when the dialog is taken away.
  void removeClosedHandler(void Function(Dialog dialog) handler) =>
      _closedHandlers.remove(handler);

  @override
  bool get isFocusable => true;

  @override
  Iterable<UIElement> get logicalChildren => [
    if (title.isNotEmpty) _titleLabel,
    if (_content != null) _content!,
    ..._leadingButtons,
    ..._buttons,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(child, _content)) {
      _content = null;
      return;
    }
    for (final button in List<Button>.of(_buttons)) {
      if (identical(button, child)) {
        _buttons.remove(button);
        return;
      }
    }
    for (final button in List<Button>.of(_leadingButtons)) {
      if (identical(button, child)) {
        _leadingButtons.remove(button);
        return;
      }
    }
  }

  @override
  void onMounted() {
    super.onMounted();
    _content?.mountTo(window);
  }

  @override
  void onUnmounted() {
    // The animation of the sheet owns a timer, so it stops with the dialog.
    _sheetAnimation?.stop();
    _sheetAnimation = null;
    super.onUnmounted();
  }

  @override
  Size measureCore(Size availableSize) => _measureShape(availableSize, isSheet);

  /// The size the dialog takes when it stands in the middle of the window.
  ///
  /// The card is the shape that needs the most room, so the layer of the
  /// window asks for this size to know when the window is too small for the
  /// dialog. The size of the card does not depend on the shape the dialog has
  /// right now, so the answer is the same in every window.
  Size measureCard(Size availableSize) {
    final size = _measureShape(availableSize, false);
    // The card keeps the smallest and the biggest width of a dialog, the way
    // the dialog itself does.
    return Size(
      size.width.clamp(minWidth, maxWidth),
      size.height.clamp(minHeight, maxHeight),
    );
  }

  /// The size of the dialog in the given shape.
  Size _measureShape(Size availableSize, bool sheet) {
    final insets = _paddingOf(sheet);
    // The text of a dialog wraps at the biggest width that the dialog may
    // have. A sheet takes the whole width of the window, so its text wraps
    // at the width of the window.
    final widest = sheet
        ? availableSize.width
        : math.min(availableSize.width, maxWidth);
    final inner = Size(
      (widest - insets.horizontal).clamp(0, double.infinity),
      (availableSize.height - insets.vertical).clamp(0, double.infinity),
    );
    final titleSize = _titleLabel.measure(inner);
    final contentSize = _content?.measure(inner) ?? Size.zero;
    final buttonsSize = _measureButtons(inner);
    final hasTitle = title.isNotEmpty;
    final hasContent = _content != null;
    final hasButtons = _buttons.isNotEmpty || _leadingButtons.isNotEmpty;
    final width = math.max(
      titleSize.width,
      math.max(contentSize.width, buttonsSize.width),
    );
    var height = 0.0;
    if (hasTitle) height += titleSize.height;
    if (hasContent) height += contentSize.height + (hasTitle ? titleGap : 0);
    if (hasButtons) {
      height += buttonsSize.height + (hasTitle || hasContent ? actionsGap : 0);
    }
    return Size(insets.horizontal + width, insets.vertical + height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final insets = resolvedPadding;
    // The content of a sheet follows the sheet down while the user drags it.
    final inner = Rect.fromLTWH(
      finalRect.left + insets.left,
      finalRect.top + insets.top + _sheetDragOffset,
      (finalRect.width - insets.horizontal).clamp(0, double.infinity),
      (finalRect.height - insets.vertical).clamp(0, double.infinity),
    );
    var top = inner.top;
    if (title.isNotEmpty) {
      final titleSize = _titleLabel.desiredSize;
      _titleLabel.arrange(
        Rect.fromLTWH(inner.left, top, inner.width, titleSize.height),
      );
      top += titleSize.height + titleGap;
    }
    final content = _content;
    if (content != null) {
      final size = content.desiredSize;
      content.arrange(Rect.fromLTWH(inner.left, top, inner.width, size.height));
      top += size.height + actionsGap;
    }
    // A narrow sheet stands its buttons in a stack, and every button of the
    // stack takes the whole width of the sheet.
    if (_areButtonsStacked(inner.width)) {
      for (final button in [..._leadingButtons, ..._buttons]) {
        final size = button.desiredSize;
        button.arrange(
          Rect.fromLTWH(inner.left, top, inner.width, size.height),
        );
        top += size.height + defaultButtonGap;
      }
      return;
    }
    // The buttons that stand apart from the answer stand at the start of the
    // row, and the answer stands at its end.
    var cursor = isRightToLeft ? inner.right : inner.left;
    for (final button in _leadingButtons) {
      final size = button.desiredSize;
      final left = isRightToLeft ? cursor - size.width : cursor;
      button.arrange(Rect.fromLTWH(left, top, size.width, size.height));
      cursor = isRightToLeft
          ? cursor - size.width - defaultButtonGap
          : cursor + size.width + defaultButtonGap;
    }
    // The buttons of the answer stand at the end of the row, and the last of
    // them stands at the very end of it.
    cursor = isRightToLeft ? inner.left : inner.right;
    for (final button in _buttons.reversed) {
      final size = button.desiredSize;
      final left = isRightToLeft ? cursor : cursor - size.width;
      button.arrange(Rect.fromLTWH(left, top, size.width, size.height));
      cursor = isRightToLeft
          ? cursor + size.width + defaultButtonGap
          : cursor - size.width - defaultButtonGap;
    }
  }

  @override
  void renderCore(DrawingContext context) {
    if (isSheet) {
      _renderSheet(context);
    } else {
      final radius = resolvedCornerRadius;
      paintControlFrame(
        context,
        bounds,
        resolvedLook,
        resolvedBackground,
        borderColor: resolvedBorderColor,
        borderWidth: borderWidth,
        radiusX: radius,
        radiusY: radius,
        smoothing: resolvedCornerSmoothing,
      );
    }
    if (title.isNotEmpty) _titleLabel.render(context);
    _content?.render(context);
    for (final button in _leadingButtons) {
      button.render(context);
    }
    for (final button in _buttons) {
      button.render(context);
    }
  }

  /// Paints a sheet at the bottom of the window.
  ///
  /// A sheet has no frame of its own: only its upper corners are round, a
  /// light line runs along its upper edge, and the shadow under it falls up,
  /// because the light of the window comes from above. The handle in the
  /// middle of the upper edge tells the user that the sheet can be dragged
  /// away.
  void _renderSheet(DrawingContext context) {
    final look = resolvedLook;
    final radius = sheetCornerRadius;
    // The sheet travels down under the hand of the user, and the whole of it
    // travels: the edge of it, the light line and the handle.
    final rect = Rect.fromLTWH(
      bounds.left,
      bounds.top + _sheetDragOffset,
      bounds.width,
      bounds.height,
    );
    final shadow = Shadow(
      sheetShadowColor,
      blurRadius: defaultSheetShadowBlur,
      offsetY: defaultSheetShadowOffsetY,
    );
    context.drawPath(
      _sheetPath(rect, radius),
      Paint(resolvedBackground, shadow: shadow),
    );
    // The light line along the upper edge of the sheet.
    paintControlHighlight(
      context,
      rect,
      look,
      radiusX: radius,
      radiusY: radius,
    );
    // The handle of the sheet.
    final handle = handleRect;
    context.drawRoundedRect(
      handle,
      defaultHandleHeight / 2,
      defaultHandleHeight / 2,
      Paint(handleColor),
    );
  }

  /// The shape of a sheet: a rectangle with round upper corners.
  Path _sheetPath(Rect rect, double radius) {
    final path = Path();
    final limit = math.min(rect.width, rect.height) / 2;
    final r = math.min(radius, limit);
    if (r <= 0) {
      path
        ..moveTo(Point(rect.left, rect.top))
        ..lineTo(Point(rect.right, rect.top))
        ..lineTo(Point(rect.right, rect.bottom))
        ..lineTo(Point(rect.left, rect.bottom))
        ..close();
      return path;
    }
    // The constant of a quarter of a circle: the curve of the corner stands
    // as close to the circle as a curve of Bezier can.
    const k = 0.5522847498307933;
    final c = r * k;
    path
      ..moveTo(Point(rect.left, rect.bottom))
      ..lineTo(Point(rect.left, rect.top + r))
      ..cubicTo(
        Point(rect.left, rect.top + r - c),
        Point(rect.left + r - c, rect.top),
        Point(rect.left + r, rect.top),
      )
      ..lineTo(Point(rect.right - r, rect.top))
      ..cubicTo(
        Point(rect.right - r + c, rect.top),
        Point(rect.right, rect.top + r - c),
        Point(rect.right, rect.top + r),
      )
      ..lineTo(Point(rect.right, rect.bottom))
      ..close();
    return path;
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The last child of the dialog stands above the others, so it is checked
    // first: the buttons of the answer are at the end of the dialog.
    for (final child in logicalChildren.toList().reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The room that the buttons of the dialog take.
  Size _measureButtons(Size room) {
    var width = 0.0;
    var height = 0.0;
    final all = [..._leadingButtons, ..._buttons];
    if (all.isEmpty) return Size.zero;
    if (_areButtonsStacked(room.width)) {
      // The buttons of a narrow sheet stand in a stack, and every button of
      // the stack takes the whole width of the sheet.
      for (final button in all) {
        final size = button.measure(room);
        width = math.max(width, size.width);
        height += size.height + defaultButtonGap;
      }
      return Size(width, height - defaultButtonGap);
    }
    for (final button in all) {
      final size = button.measure(room);
      width += size.width;
      height = math.max(height, size.height);
    }
    if (all.length > 1) width += defaultButtonGap * (all.length - 1);
    // The groups of the buttons keep a bigger room between them than the
    // buttons of one group keep from each other.
    if (_leadingButtons.isNotEmpty && _buttons.isNotEmpty) {
      width += groupGap - defaultButtonGap;
    }
    return Size(width, height);
  }

  /// The Escape key closes the dialog without an answer.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (args.key != 'escape') return;
    close(DialogResult.close);
    args.handled = true;
  }

  /// A press on the handle of a sheet takes the sheet for a drag.
  ///
  /// The press belongs to the sheet itself: a press on a button of the sheet
  /// is a press on the button, and not a grab of the sheet.
  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isSheet || args.button != PointerButton.primary) return;
    if (_isDraggingSheet) return;
    if (!identical(args.originalSource, this)) return;
    if (!handleGrabRect.contains(args.position)) return;
    if (!capturePointer()) return;
    _isDraggingSheet = true;
    _dragStartY = args.position.y;
    // A sheet that is coming back from a drag stops where it is: the hand of
    // the user takes it over.
    _sheetAnimation?.stop();
  }

  /// The sheet follows the hand of the user while it is dragged.
  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isDraggingSheet) return;
    final offset = args.position.y - _dragStartY;
    // The sheet goes down only: it never goes up over the edge of the window.
    _sheetDragOffset = offset < 0 ? 0 : offset;
    invalidateArrange();
    invalidatePaint();
  }

  /// The end of the drag of a sheet.
  ///
  /// A sheet that has travelled far enough goes away, and a sheet that has
  /// not travelled far comes back to its place.
  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isDraggingSheet) return;
    _isDraggingSheet = false;
    releasePointer();
    final threshold = math.max(
      sheetDismissDistance,
      bounds.height * sheetDismissFraction,
    );
    if (_sheetDragOffset >= threshold) {
      _animateSheetTo(bounds.height, dismiss: true);
    } else {
      _animateSheetTo(0);
    }
  }

  /// Moves the sheet to a place over a short time.
  ///
  /// A sheet that goes away closes the dialog when it has left the window.
  void _animateSheetTo(double target, {bool dismiss = false}) {
    final animation = _sheetAnimation ??= ValueAnimation(
      duration: sheetAnimationDuration,
      onChanged: _onSheetAnimation,
    );
    animation.duration = sheetAnimationDuration;
    _dismissTarget = dismiss ? target : -1;
    // The run starts where the sheet is now, and not where the animation was
    // the last time it ran.
    animation.animateTo(target, from: _sheetDragOffset);
  }

  /// The sheet moves to a new place.
  void _onSheetAnimation(double value) {
    _sheetDragOffset = value;
    invalidateArrange();
    invalidatePaint();
    if (_dismissTarget >= 0 && value >= _dismissTarget - 0.5) {
      _dismissTarget = -1;
      close(DialogResult.close);
    }
  }

  /// Whether the buttons of the dialog stand in a stack.
  ///
  /// A narrow sheet has no room for a row of buttons, so they stand in a
  /// stack and every button of it takes the whole width of the sheet.
  bool _areButtonsStacked(double width) =>
      isSheet && width < stackedButtonsWidth;
}

/// A dialog with a message and the buttons of the answer.
///
/// The message box is the dialog of the questions of the program: it holds the
/// text of the question and the answers, and every answer is a button that
/// closes the dialog with its own result.
///
/// The buttons of the box stand in the order of a desktop: the way out of the
/// dialog stands at the start of the row, and the answer of the program stands
/// at its end and is the default button of the dialog.
final class MessageBox extends Dialog {
  MessageBox({
    super.title = '',
    String message = '',
    List<DialogResult> buttons = const [DialogResult.ok],
  }) {
    _message = Label(text: message);
    content = _message;
    final answers = <Button>[];
    Button? affirmative;
    for (final result in buttons) {
      final button = Button(
        content: Label(text: result.label),
        onClick: () => close(result),
      );
      if (result == DialogResult.cancel) {
        // The way out of the dialog stands apart from the answers of the
        // question, so it stands at the start of the row of the buttons.
        leadingButtons.add(button);
        continue;
      }
      if (result == DialogResult.no) {
        // The refusal of the program throws the work away, so the text of the
        // button takes the color of the destructive actions of the theme.
        button.addCssClass(Button.destructiveCssClass);
      }
      answers.add(button);
      if (result == DialogResult.yes || result == DialogResult.ok) {
        affirmative = button;
      }
    }
    // The affirmative answer is the default button of the dialog: the Return
    // key of the keyboard takes it, and it stands at the very end of the row
    // of the buttons. A dialog without an affirmative answer takes the first
    // answer that does not throw the work away as its default one.
    var defaultButton = affirmative;
    if (defaultButton == null) {
      for (final button in answers) {
        if (button.hasCssClass(Button.destructiveCssClass)) continue;
        defaultButton = button;
        break;
      }
    }
    if (defaultButton != null) {
      defaultButton.isDefault = true;
      answers.remove(defaultButton);
      answers.add(defaultButton);
    }
    this.buttons.addAll(answers);
  }

  /// The text of a message box that says nothing.
  static const defaultMessage = '';

  late final Label _message;

  /// The text of the question.
  String get message => _message.text;
  set message(String value) => _message.text = value;

  /// The label of the text of the question.
  Label get messageLabel => _message;
}

/// The buttons of the answer of a dialog.
///
/// The list keeps the buttons of the dialog in the tree of the dialog: a button
/// that is added to the list is mounted with the dialog, and a button that is
/// taken out leaves the window.
final class _DialogButtons extends ListBase<Button> {
  _DialogButtons(this.owner);

  final Dialog owner;
  final _items = <Button>[];

  @override
  int get length => _items.length;

  @override
  set length(int newLength) {
    if (newLength < 0) throw RangeError.value(newLength, 'newLength');
    if (newLength < _items.length) {
      while (_items.length > newLength) {
        removeAt(_items.length - 1);
      }
      return;
    }
    if (newLength == _items.length) return;
    throw UnsupportedError(
      'Add buttons explicitly instead of extending length.',
    );
  }

  @override
  Button operator [](int index) => _items[index];

  @override
  void operator []=(int index, Button value) {
    final old = _items[index];
    if (identical(old, value)) return;
    _prepare(value);
    _items[index] = value;
    old
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
  }

  @override
  void add(Button element) {
    _prepare(element);
    _items.add(element);
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, Button element) {
    _prepare(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
  }

  @override
  Button removeAt(int index) {
    final element = _items.removeAt(index);
    element
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
    return element;
  }

  @override
  void clear() {
    for (final element in _items) {
      element
        ..attachToParent(null)
        ..mountTo(null);
    }
    _items.clear();
    owner.invalidateMeasure();
  }

  void _prepare(Button element) {
    if (element.isDisposed) {
      throw StateError('A disposed button cannot be added to the dialog.');
    }
    if (element.logicalParent != null) {
      throw StateError('The button already belongs to another parent.');
    }
    element
      ..attachToParent(owner)
      ..mountTo(owner.window);
  }
}
