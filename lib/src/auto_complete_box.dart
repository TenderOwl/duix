import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'popup.dart';
import 'properties.dart';
import 'text_box.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// The rule that tells whether a suggestion fits the text of the field.
typedef AutoCompleteMatch = bool Function(String suggestion, String text);

/// A field with the suggestions in a popup window.
///
/// The control follows the field of an entry with a completion of GTK: the
/// field shows the text, the suggestions that fit it stand in a popup under the
/// field, the arrow keys move the choice between them, and the Enter key takes
/// the chosen suggestion.
class AutoCompleteBox extends TextBox {
  AutoCompleteBox({
    super.text,
    super.fontSize,
    super.color,
    super.background,
    super.selectionColor,
    super.caretColor,
    super.compositionColor,
    super.compositionUnderlineColor,
    super.cornerRadius,
    super.borderColor,
    super.borderWidth,
    List<String> suggestions = const [],
    AutoCompleteMatch? match,
    int visibleRows = defaultVisibleRows,
  }) {
    setValue(suggestionsProperty, suggestions);
    setValue(visibleRowsProperty, visibleRows);
    _match = match;
    addHandler(UIElement.previewPointerDown, _previewPointerDown);
  }

  /// The number of the rows of the list that the popup shows.
  static const int defaultVisibleRows = 5;

  /// The height of a row of the list.
  static const double rowHeight = 26;

  /// The least width of the list.
  static const double minimumWidth = 220;

  /// The radius of the corners of the list.
  static const double listCornerRadius = 4;

  /// The color of the text of a suggestion.
  static const Color defaultSuggestionColor = Color(0xFF1C2127);

  /// The color of the text of the chosen suggestion.
  static const Color defaultChosenSuggestionColor = Color(0xFFFFFFFF);

  /// The fill of the chosen suggestion.
  static const Color defaultChosenSuggestionBackground = Color(0xFF215DB0);

  /// The fill of the list of the suggestions.
  static const Color defaultSuggestionBackground = Color(0xFFFFFFFF);

  /// The color of the frame of the list of the suggestions.
  static const Color defaultSuggestionBorderColor = Color(0x33111418);

  /// The width of the frame of the list of the suggestions.
  static const double defaultSuggestionBorderWidth = 1;

  /// The suggestions of the field.
  static const suggestionsProperty = DuiProperty<AutoCompleteBox, List<String>>(
    name: 'suggestions',
    defaultValue: [],
    affectsMeasure: true,
  );

  /// The number of the rows of the list that the popup shows.
  static const visibleRowsProperty = DuiProperty<AutoCompleteBox, int>(
    name: 'visibleRows',
    defaultValue: defaultVisibleRows,
    affectsMeasure: true,
  );

  /// The number of the chosen suggestion.
  static const selectedIndexProperty = DuiProperty<AutoCompleteBox, int>(
    name: 'selectedIndex',
    defaultValue: -1,
    affectsPaint: true,
  );

  /// The color of the text of a suggestion.
  static const suggestionColorProperty = DuiProperty<AutoCompleteBox, Color>(
    name: 'suggestionColor',
    defaultValue: defaultSuggestionColor,
    affectsPaint: true,
  );

  /// The color of the text of the chosen suggestion.
  static const chosenSuggestionColorProperty =
      DuiProperty<AutoCompleteBox, Color>(
        name: 'chosenSuggestionColor',
        defaultValue: defaultChosenSuggestionColor,
        affectsPaint: true,
      );

  /// The fill of the chosen suggestion.
  static const chosenSuggestionBackgroundProperty =
      DuiProperty<AutoCompleteBox, Color>(
        name: 'chosenSuggestionBackground',
        defaultValue: defaultChosenSuggestionBackground,
        affectsPaint: true,
      );

  /// The fill of the list of the suggestions.
  static const suggestionBackgroundProperty =
      DuiProperty<AutoCompleteBox, Color>(
        name: 'suggestionBackground',
        defaultValue: defaultSuggestionBackground,
        affectsPaint: true,
      );

  /// The color of the frame of the list of the suggestions.
  static const suggestionBorderColorProperty =
      DuiProperty<AutoCompleteBox, Color>(
        name: 'suggestionBorderColor',
        defaultValue: defaultSuggestionBorderColor,
        affectsPaint: true,
      );

  /// The width of the frame of the list of the suggestions.
  static const suggestionBorderWidthProperty =
      DuiProperty<AutoCompleteBox, double>(
        name: 'suggestionBorderWidth',
        defaultValue: defaultSuggestionBorderWidth,
        affectsPaint: true,
      );

  final _searchHandlers = <void Function(AutoCompleteBox field)>[];
  final _chosenHandlers = <void Function(AutoCompleteBox field)>[];

  AutoCompleteMatch? _match;

  late final _SuggestionPanel _panel = _SuggestionPanel(
    owner: this,
    onChosen: _suggestionChosen,
    onHighlighted: _highlighted,
  );

  PopupLayer? _overlay;
  bool _isOpen = false;

  /// The suggestions of the field.
  ///
  /// The field shows the suggestions that fit its text. The rule of the fit
  /// is the [match] of the field, and the rule by default is that the
  /// suggestion begins with the text of the field.
  List<String> get suggestions => getValue(suggestionsProperty);
  set suggestions(List<String> value) {
    if (suggestions == value) return;
    setValue(suggestionsProperty, value);
    _refreshSuggestions();
  }

  /// The number of the rows of the list that the popup shows.
  ///
  /// The list holds the first suggestions that fit the text of the field, so
  /// a long list does not make the popup taller than the window.
  int get visibleRows => getValue(visibleRowsProperty);
  set visibleRows(int value) {
    if (visibleRows == value) return;
    setValue(visibleRowsProperty, value);
    _refreshSuggestions();
  }

  /// The rule that tells whether a suggestion fits the text of the field.
  AutoCompleteMatch? get match => _match;
  set match(AutoCompleteMatch? value) {
    if (_match == value) return;
    _match = value;
    _refreshSuggestions();
  }

  /// The number of the chosen suggestion.
  int get selectedIndex => getValue(selectedIndexProperty);
  set selectedIndex(int value) {
    if (selectedIndex == value) return;
    setValue(selectedIndexProperty, value);
    _panel.highlighted = value;
    invalidatePaint();
  }

  /// The chosen suggestion.
  String? get selectedSuggestion {
    final visible = visibleSuggestions;
    final index = selectedIndex;
    if (index < 0 || index >= visible.length) return null;
    return visible[index];
  }

  /// Whether the list of the suggestions is open.
  bool get isSuggestionsOpen => _isOpen;

  /// The color of the text of a suggestion.
  Color get suggestionColor => getValue(suggestionColorProperty);
  set suggestionColor(Color value) => setValue(suggestionColorProperty, value);

  /// The color of the text of the chosen suggestion.
  Color get chosenSuggestionColor => getValue(chosenSuggestionColorProperty);
  set chosenSuggestionColor(Color value) =>
      setValue(chosenSuggestionColorProperty, value);

  /// The fill of the chosen suggestion.
  Color get chosenSuggestionBackground =>
      getValue(chosenSuggestionBackgroundProperty);
  set chosenSuggestionBackground(Color value) =>
      setValue(chosenSuggestionBackgroundProperty, value);

  /// The fill of the list of the suggestions.
  Color get suggestionBackground => getValue(suggestionBackgroundProperty);
  set suggestionBackground(Color value) =>
      setValue(suggestionBackgroundProperty, value);

  /// The color of the frame of the list of the suggestions.
  Color get suggestionBorderColor => getValue(suggestionBorderColorProperty);
  set suggestionBorderColor(Color value) =>
      setValue(suggestionBorderColorProperty, value);

  /// The width of the frame of the list of the suggestions.
  double get suggestionBorderWidth => getValue(suggestionBorderWidthProperty);
  set suggestionBorderWidth(double value) =>
      setValue(suggestionBorderWidthProperty, value);

  /// The suggestions that fit the text of the field.
  List<String> get matchingSuggestions {
    final rule = _match;
    final value = text;
    final all = suggestions;
    if (rule != null) {
      return all.where((suggestion) => rule(suggestion, value)).toList();
    }
    if (value.isEmpty) return const [];
    final needle = value.toLowerCase();
    return all
        .where((suggestion) => suggestion.toLowerCase().startsWith(needle))
        .toList();
  }

  /// The suggestions that the list shows.
  List<String> get visibleSuggestions =>
      matchingSuggestions.take(visibleRows).toList();

  /// Adds a handler that runs when the text of the field changes.
  void addSearchHandler(void Function(AutoCompleteBox field) handler) =>
      _searchHandlers.add(handler);

  /// Removes a handler that runs when the text of the field changes.
  void removeSearchHandler(void Function(AutoCompleteBox field) handler) =>
      _searchHandlers.remove(handler);

  /// Adds a handler that runs when a suggestion is chosen.
  void addSuggestionChosenHandler(
    void Function(AutoCompleteBox field) handler,
  ) => _chosenHandlers.add(handler);

  /// Removes a handler that runs when a suggestion is chosen.
  void removeSuggestionChosenHandler(
    void Function(AutoCompleteBox field) handler,
  ) => _chosenHandlers.remove(handler);

  /// Opens the list of the suggestions.
  ///
  /// The list opens under the field and holds the suggestions that fit the
  /// text of it. The focus stays in the field, so the text of it may go on
  /// while the list is open.
  void openSuggestions() {
    final visible = visibleSuggestions;
    if (visible.isEmpty) {
      closeSuggestions();
      return;
    }
    final overlay = window?.overlay;
    if (overlay == null) return;
    _panel
      ..suggestions = visible
      ..highlighted = selectedIndex;
    if (_isOpen) {
      // The list has changed its size, so the popup measures itself again.
      overlay.invalidateMeasure();
      invalidatePaint();
      return;
    }
    _isOpen = true;
    _overlay = overlay;
    overlay.addClosedListener(_suggestionsClosed);
    overlay.open(_panel, ownerArea: bounds, placement: PopupPlacement.below);
    // The layer of popups takes the focus for itself, but the field keeps it,
    // so the text of the field may go on while the list is open.
    focus();
    invalidatePaint();
  }

  /// Closes the list of the suggestions.
  void closeSuggestions() {
    if (!_isOpen) return;
    _isOpen = false;
    final overlay = _overlay;
    _overlay = null;
    overlay?.removeClosedListener(_suggestionsClosed);
    overlay?.close();
    invalidatePaint();
  }

  /// The list of the suggestions was closed by the layer of popups itself.
  void _suggestionsClosed() {
    _isOpen = false;
    _overlay = null;
    invalidatePaint();
  }

  /// Takes the text of the chosen suggestion.
  ///
  /// The text of the field becomes the text of the suggestion, and the list of
  /// the suggestions closes.
  void chooseSuggestion(String suggestion) {
    text = suggestion;
    closeSuggestions();
    for (final handler in List<void Function(AutoCompleteBox field)>.of(
      _chosenHandlers,
    )) {
      handler(this);
    }
    focus();
  }

  /// The suggestion was chosen in the list.
  void _suggestionChosen(String suggestion) => chooseSuggestion(suggestion);

  /// The choice of the list moved.
  void _highlighted(int index) {
    selectedIndex = index;
  }

  /// The text of the field changed: the list of the suggestions follows it.
  void _refreshSuggestions() {
    final visible = visibleSuggestions;
    _panel.suggestions = visible;
    if (selectedIndex < 0 || selectedIndex >= visible.length) {
      selectedIndex = visible.isEmpty ? -1 : 0;
    }
    if (visible.isEmpty) {
      closeSuggestions();
      return;
    }
    openSuggestions();
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (!identical(property, TextBox.textProperty)) return;
    for (final handler in List<void Function(AutoCompleteBox field)>.of(
      _searchHandlers,
    )) {
      handler(this);
    }
    _refreshSuggestions();
  }

  @override
  bool handleExtraKey(KeyEventArgs args) {
    switch (args.key) {
      case 'down':
        _moveHighlight(1);
        return true;
      case 'up':
        _moveHighlight(-1);
        return true;
      case 'enter':
        final chosen = selectedSuggestion;
        if (chosen == null) return super.handleExtraKey(args);
        chooseSuggestion(chosen);
        return true;
      case 'escape':
        if (!_isOpen) return super.handleExtraKey(args);
        closeSuggestions();
        return true;
    }
    return super.handleExtraKey(args);
  }

  /// The choice of the list moves.
  void _moveHighlight(int delta) {
    final visible = visibleSuggestions;
    if (visible.isEmpty) return;
    var index = selectedIndex + delta;
    if (index < 0) index = visible.length - 1;
    if (index >= visible.length) index = 0;
    selectedIndex = index;
    openSuggestions();
  }

  /// The pointer pressed the field: the list of the suggestions opens.
  ///
  /// The press reaches the text of the field as well, so the caret stands
  /// where the pointer is.
  void _previewPointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    if (_isOpen) return;
    openSuggestions();
  }
}

/// The list of the suggestions of a field.
///
/// The panel holds the suggestions that fit the text of the field, and the
/// chosen one stands out. The panel is the content of the popup of the field.
final class _SuggestionPanel extends Control
    with TextRendering
    implements PopupSurface {
  _SuggestionPanel({
    required this.owner,
    required this.onChosen,
    required this.onHighlighted,
  }) {
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The field that owns the list.
  ///
  /// The list takes the colors of the field, so a theme paints the list of the
  /// suggestions with the rules of the field itself.
  final AutoCompleteBox owner;

  final void Function(String suggestion) onChosen;
  final void Function(int index) onHighlighted;

  /// The suggestions of the list.
  List<String> suggestions = const [];

  /// The number of the chosen suggestion.
  int highlighted = -1;

  /// The fill of the surface of the list.
  @override
  Color get surfaceColor => owner.suggestionBackground;

  /// The color of the frame of the surface of the list.
  @override
  Color get surfaceBorderColor => owner.suggestionBorderColor;

  /// The width of the frame of the surface of the list.
  @override
  double get surfaceBorderWidth => owner.suggestionBorderWidth;

  @override
  Size measureCore(Size availableSize) {
    var width = AutoCompleteBox.minimumWidth;
    for (final suggestion in suggestions) {
      final layout = textLayout(
        text: suggestion,
        fontSize: 13,
        maxWidth: double.infinity,
      );
      if (layout.width + 16 > width) width = layout.width + 16;
    }
    final rows = suggestions.isEmpty ? 1 : suggestions.length;
    return Size(width, AutoCompleteBox.rowHeight * rows);
  }

  @override
  void renderCore(DrawingContext context) {
    final radius = AutoCompleteBox.listCornerRadius;
    context.drawRoundedRect(
      bounds,
      radius,
      radius,
      Paint(owner.suggestionBackground),
    );
    final width = owner.suggestionBorderWidth;
    if (width > 0) {
      paintControlBorder(
        context,
        bounds,
        color: owner.suggestionBorderColor,
        width: width,
        radiusX: radius,
        radiusY: radius,
      );
    }
    for (var index = 0; index < suggestions.length; index++) {
      final area = Rect.fromLTWH(
        bounds.left,
        bounds.top + index * AutoCompleteBox.rowHeight,
        bounds.width,
        AutoCompleteBox.rowHeight,
      );
      final chosen = index == highlighted;
      if (chosen) {
        context.drawRect(area, Paint(owner.chosenSuggestionBackground));
      }
      final layout = textLayout(
        text: suggestions[index],
        fontSize: 13,
        maxWidth: double.infinity,
      );
      if (layout.width <= 0) continue;
      layout.draw(
        context,
        Point(area.left + 8, area.top + (area.height - layout.height) / 2),
        paint: Paint(
          chosen ? owner.chosenSuggestionColor : owner.suggestionColor,
        ),
      );
    }
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final row = ((args.position.y - bounds.top) / AutoCompleteBox.rowHeight)
        .floor();
    if (row < 0 || row >= suggestions.length) return;
    onHighlighted(row);
    onChosen(suggestions[row]);
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
