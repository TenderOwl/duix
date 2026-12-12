import 'dart:math' as math;

import 'document_block.dart';
import 'text_layout.dart';

/// The maker of the layout of a line of the text of a block.
///
/// The maker answers with the layout of the line that stands from [start] to
/// [end] of the text of the [block].
typedef TextLineBuilder =
    TextLayout Function(DocumentBlock block, int start, int end);

/// The name of the look of the lines of a block.
///
/// The lines of the blocks that have the same name take the same estimated
/// height, so the height that a line of a heading tells does not reach the
/// lines of a paragraph.
typedef TextLineLook = String Function(DocumentBlock block);

/// The height of a line of a block before a line of that look was laid out.
typedef TextLineHeight = double Function(DocumentBlock block);

/// The space that stands after a block of the document.
typedef TextBlockSpacing = double Function(DocumentBlock block);

/// The lines of the text of a document with the layouts of the lines that show.
///
/// A long text has far more lines than the screen shows, and the layout of a
/// line is expensive, so only the lines that the viewport shows get a layout
/// of their own. The other lines take the height that the lines that were laid
/// out tell: a text whose lines are alike gets the height of its whole content
/// right without the work of the whole text.
///
/// The index of the lines is cheap to build and is built again when the text
/// or the blocks of the document change. The layouts stay with the lines that
/// are near the viewport and are released when the viewport leaves them.
final class TextLineLayouts {
  /// Creates the lines of a text.
  TextLineLayouts({
    required TextLineBuilder builder,
    required TextLineLook lookOf,
    required TextLineHeight fallbackHeightOf,
    required TextBlockSpacing spacingAfter,
  }) : _builder = builder,
       _lookOf = lookOf,
       _fallbackHeightOf = fallbackHeightOf,
       _spacingAfter = spacingAfter;

  /// The number of the lines that stay laid out around the viewport.
  ///
  /// The lines that the viewport leaves are released, so a document that is
  /// scrolled from the start to the end does not keep the layouts of all its
  /// lines.
  static const int keepLines = 64;

  /// The number of the passes that lay the lines of the viewport out.
  ///
  /// The first pass measures the lines that the viewport shows, the heights
  /// that they tell move the lines that follow them, and the second pass
  /// measures the lines that came into the viewport.
  static const int _passes = 3;

  final TextLineBuilder _builder;
  final TextLineLook _lookOf;
  final TextLineHeight _fallbackHeightOf;
  final TextBlockSpacing _spacingAfter;

  /// The place where every line begins.
  final List<int> _starts = <int>[];

  /// The place where every line ends, without the line break.
  final List<int> _ends = <int>[];

  /// The block that holds every line.
  final List<DocumentBlock> _blocks = <DocumentBlock>[];

  /// The top of every line inside the content.
  final List<double> _tops = <double>[];

  /// The height of every line: the height that was measured, or the estimate.
  final List<double> _heights = <double>[];

  /// The layouts of the lines that were laid out.
  final Map<int, TextLayout> _layouts = <int, TextLayout>{};

  /// The height of a line of a look, told by the lines that were laid out.
  final Map<String, double> _estimates = <String, double>{};

  double _contentHeight = 0;
  bool _isUpdating = false;
  bool _isDisposed = false;

  /// The number of the lines of the text.
  int get lineCount => _starts.length;

  /// The height of all the lines of the text.
  double get contentHeight => _contentHeight;

  /// Whether the layouts were released.
  bool get isDisposed => _isDisposed;

  /// The place where the line begins.
  int startOf(int line) => _starts[line];

  /// The place where the line ends, without the line break.
  int endOf(int line) => _ends[line];

  /// The block that holds the line.
  DocumentBlock blockOf(int line) => _blocks[line];

  /// The top of the line inside the content.
  double topOf(int line) => _tops[line];

  /// The height of the line.
  double heightOf(int line) => _heights[line];

  /// Whether the line was laid out.
  bool isMeasured(int line) => _layouts.containsKey(line);

  /// The number of the lines that are laid out.
  int get measuredCount => _layouts.length;

  /// The indices of the lines that are laid out.
  Iterable<int> get measuredLines => _layouts.keys;

  /// The layout of the line.
  ///
  /// The line is laid out when it has no layout of its own, and the tops of
  /// the lines that follow it move when its height is not the height that the
  /// estimate gave it.
  TextLayout layoutOf(int line) {
    _checkNotDisposed();
    final existing = _layouts[line];
    if (existing != null) return existing;
    final layout = _builder(_blocks[line], _starts[line], _ends[line]);
    _layouts[line] = layout;
    if (_heights[line] != layout.height) {
      _heights[line] = layout.height;
      // The pass of the update puts the tops in order once for all the lines
      // that it laid out.
      if (!_isUpdating) _computeTops();
    }
    return layout;
  }

  /// The index of the line that holds the offset of the text.
  ///
  /// The method answers with the first line when the offset stands before the
  /// text of the lines and with the last line when it stands after it. It
  /// answers with -1 when the text has no lines.
  int lineAtOffset(int offset) => _search(_starts, offset);

  /// The index of the line that stands under the place of the content.
  ///
  /// The method answers with the first line when the place stands above the
  /// lines and with the last line when it stands below them. It answers with
  /// -1 when the text has no lines.
  int lineAtY(double y) => _search(_tops, y);

  /// Builds the index of the lines of the text again.
  ///
  /// The layouts of the lines go away with the index that held them, and the
  /// heights that the lines told stay: the text of a document changes line by
  /// line, so the height of a line of a look stays the same.
  void rebuild(String text, List<DocumentBlock> blocks) {
    _checkNotDisposed();
    releaseLayouts();
    _starts.clear();
    _ends.clear();
    _blocks.clear();
    for (final block in blocks) {
      final start = block.start.clamp(0, text.length);
      final end = block.end.clamp(start, text.length);
      var lineStart = start;
      while (true) {
        final breakAt = text.indexOf('\n', lineStart);
        final lineEnd = breakAt < 0 || breakAt >= end ? end : breakAt;
        _starts.add(lineStart);
        _ends.add(lineEnd);
        _blocks.add(block);
        if (lineEnd >= end) break;
        lineStart = lineEnd + 1;
      }
    }
    final count = _starts.length;
    _tops.clear();
    _heights.clear();
    for (var line = 0; line < count; line++) {
      _tops.add(0);
      _heights.add(0);
    }
    _applyEstimates();
    _computeTops();
  }

  /// Lays the lines that the viewport shows out.
  ///
  /// The viewport shows the content from [scrollOffset] to the offset plus
  /// [viewportHeight]. A viewport without a height shows every line, so every
  /// line is laid out then.
  ///
  /// The method answers with the offset of the scroll that keeps the first
  /// line of the viewport in the place it had: the lines that were laid out
  /// may have another height than the estimate, and the content that stands
  /// above the viewport moves then.
  double update({
    required double viewportHeight,
    required double scrollOffset,
  }) {
    _checkNotDisposed();
    final count = _starts.length;
    if (count == 0) return 0;
    _isUpdating = true;
    try {
      if (!viewportHeight.isFinite || viewportHeight <= 0) {
        for (var line = 0; line < count; line++) {
          layoutOf(line);
        }
        _learnEstimates();
        _applyEstimates();
        _computeTops();
        return scrollOffset;
      }

      final anchorLine = lineAtY(scrollOffset);
      final anchorDelta = scrollOffset - _tops[anchorLine];
      for (var pass = 0; pass < _passes; pass++) {
        final first = lineAtY(scrollOffset);
        final last = lineAtY(scrollOffset + viewportHeight);
        var measured = false;
        for (var line = first; line <= last; line++) {
          if (_layouts.containsKey(line)) continue;
          layoutOf(line);
          measured = true;
        }
        if (!measured) break;
        _learnEstimates();
        _applyEstimates();
        _computeTops();
      }
      _releaseFarLayouts(scrollOffset, viewportHeight);

      final maximum = math.max(0.0, _contentHeight - viewportHeight);
      return (_tops[anchorLine] + anchorDelta).clamp(0.0, maximum);
    } finally {
      _isUpdating = false;
    }
  }

  /// Releases the layouts of the lines.
  void releaseLayouts() {
    for (final layout in _layouts.values) {
      layout.dispose();
    }
    _layouts.clear();
  }

  /// Forgets the heights that the lines told.
  ///
  /// The heights belong to the width and to the size of the font of the
  /// lines, so a control that changes them forgets the heights and learns
  /// them again.
  void forgetEstimates() => _estimates.clear();

  /// Releases the layouts and forgets the heights.
  void dispose() {
    if (_isDisposed) return;
    releaseLayouts();
    _estimates.clear();
    _isDisposed = true;
  }

  /// The height that a line of the block takes before it was laid out.
  double _estimateOf(DocumentBlock block) =>
      _estimates[_lookOf(block)] ?? _fallbackHeightOf(block);

  /// Gives the lines that were not laid out the height that the lines of
  /// their look tell.
  ///
  /// The lines of a block stand one after another, so the height of the block
  /// is taken once and not once for every line of it.
  void _applyEstimates() {
    final count = _starts.length;
    DocumentBlock? lastBlock;
    var lastEstimate = 0.0;
    for (var line = 0; line < count; line++) {
      if (_layouts.containsKey(line)) continue;
      final block = _blocks[line];
      if (!identical(block, lastBlock)) {
        lastBlock = block;
        lastEstimate = _estimateOf(block);
      }
      _heights[line] = lastEstimate;
    }
  }

  /// Puts the tops of the lines in order.
  ///
  /// A line that was laid out takes the height that was measured, a line that
  /// was not takes the height that the lines of its look tell, and the space
  /// of a block stands after the last line of the block.
  void _computeTops() {
    final count = _starts.length;
    var top = 0.0;
    for (var line = 0; line < count; line++) {
      final layout = _layouts[line];
      if (layout != null) _heights[line] = layout.height;
      _tops[line] = top;
      top += _heights[line];
      final block = _blocks[line];
      if (line + 1 == count || !identical(_blocks[line + 1], block)) {
        top += _spacingAfter(block);
      }
    }
    _contentHeight = top;
  }

  /// Learns the height of a line of a look from the lines that were laid out.
  ///
  /// The height is the mean of the heights of the lines that were laid out,
  /// so a text whose lines are alike gets the height of its whole content
  /// right. The height is learned once and stays: the content that stands
  /// above the viewport does not move while a person scrolls.
  void _learnEstimates() {
    if (_layouts.isEmpty) return;
    final sums = <String, double>{};
    final counts = <String, int>{};
    for (final entry in _layouts.entries) {
      final name = _lookOf(_blocks[entry.key]);
      if (_estimates.containsKey(name)) continue;
      sums[name] = (sums[name] ?? 0) + entry.value.height;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    for (final name in sums.keys) {
      _estimates[name] = sums[name]! / counts[name]!;
    }
  }

  /// Releases the layouts of the lines that the viewport left.
  void _releaseFarLayouts(double scrollOffset, double viewportHeight) {
    if (_layouts.length <= keepLines * 2) return;
    final first = lineAtY(scrollOffset) - keepLines;
    final last = lineAtY(scrollOffset + viewportHeight) + keepLines;
    for (final line in List<int>.of(_layouts.keys)) {
      if (line >= first && line <= last) continue;
      _layouts.remove(line)?.dispose();
    }
  }

  /// The last place of the sorted list that is not greater than the value.
  static int _search(List<num> places, num value) {
    var low = 0;
    var high = places.length - 1;
    if (high < 0) return -1;
    if (value <= places.first) return 0;
    if (value >= places.last) return high;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (places[middle] <= value) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  void _checkNotDisposed() {
    if (_isDisposed) throw StateError('The lines of the text are disposed.');
  }
}
