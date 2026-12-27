// ignore_for_file: library_private_types_in_public_api

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../file_dialog.dart';
import '../text_layout.dart';
import '../transform.dart';

/// The flags of the look of a span of a text, as the native ABI expects them.
const int textSpanBold = 1 << 0;
const int textSpanItalic = 1 << 1;
const int textSpanUnderline = 1 << 2;

/// The flag of a span that has a color of its own.
const int textSpanHasColor = 1 << 3;

/// The flag of a span whose text is struck through.
const int textSpanStrikethrough = 1 << 4;

/// The flags of the look of a span, as the native ABI expects them.
int spanFlags(TextLayoutSpan span) {
  var flags = 0;
  if (span.bold) flags |= textSpanBold;
  if (span.italic) flags |= textSpanItalic;
  if (span.underline) flags |= textSpanUnderline;
  if (span.strikethrough) flags |= textSpanStrikethrough;
  if (span.color != null) flags |= textSpanHasColor;
  return flags;
}

final class DuiHostOpaque extends Opaque {}

final class DuiWindowOpaque extends Opaque {}

final class DuiTextLayoutOpaque extends Opaque {}

final class DuiImageOpaque extends Opaque {}

final class DuiEventStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int type;

  @Uint64()
  external int windowId;

  @Double()
  external double x;

  @Double()
  external double y;

  @Double()
  external double width;

  @Double()
  external double height;

  @Int32()
  external int keyCode;

  @Uint16()
  external int modifiers;

  external Pointer<Utf8> textUtf8;

  @Int32()
  external int compositionStart;

  @Int32()
  external int compositionLength;

  @Int32()
  external int scanCode;
}

final class DuiWindowMetricsStruct extends Struct {
  @Uint32()
  external int structSize;

  @Int32()
  external int physicalWidth;

  @Int32()
  external int physicalHeight;

  @Double()
  external double displayScale;

  @Double()
  external double pixelDensity;
}

final class DuiShapeCacheStatsStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int draws;

  @Uint32()
  external int hits;

  @Uint32()
  external int misses;

  @Uint32()
  external int direct;

  @Uint32()
  external int evictions;

  @Uint32()
  external int entries;

  @Uint32()
  external int pixels;
}

final class DuiFileDialogFilterStruct extends Struct {
  external Pointer<Utf8> nameUtf8;
  external Pointer<Utf8> specUtf8;
}

final class DuiTextSpanStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int startUtf16;

  @Uint32()
  external int endUtf16;

  @Uint32()
  external int rgba;

  @Uint32()
  external int flags;
}

final class DuiTextPlaceholderStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int startUtf16;

  @Uint32()
  external int endUtf16;

  @Double()
  external double width;

  @Double()
  external double height;
}

final class DuiTextLayoutOptionsStruct extends Struct {
  @Uint32()
  external int structSize;

  external Pointer<Utf8> textUtf8;

  @Size()
  external int textLength;

  external Pointer<Utf8> fontFamilyUtf8;

  @Size()
  external int fontFamilyLength;

  @Double()
  external double fontSize;

  @Double()
  external double maxWidth;

  @Double()
  external double scale;

  @Int32()
  external int alignment;

  @Int32()
  external int direction;

  @Int32()
  external int ellipsize;

  external Pointer<DuiTextSpanStruct> spans;

  @Uint32()
  external int spanCount;

  external Pointer<DuiTextPlaceholderStruct> placeholders;

  @Uint32()
  external int placeholderCount;

  @Int32()
  external int fontWeight;
}

final class DuiTextMetricsStruct extends Struct {
  @Uint32()
  external int structSize;

  @Double()
  external double width;

  @Double()
  external double height;

  @Double()
  external double baseline;
}

final class DuiTextPositionStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int offsetUtf16;
}

final class DuiRectStruct extends Struct {
  @Uint32()
  external int structSize;

  @Double()
  external double left;

  @Double()
  external double top;

  @Double()
  external double width;

  @Double()
  external double height;
}

final class DuiImageSizeStruct extends Struct {
  @Uint32()
  external int structSize;

  @Double()
  external double width;

  @Double()
  external double height;
}

/// The paint of a shape: the color, the stroke, the transparency, the blend
/// mode, the shadow, the glow and the gradient.
final class DuiPaintStruct extends Struct {
  @Uint32()
  external int structSize;

  @Uint32()
  external int rgba;

  @Double()
  external double strokeWidth;

  @Double()
  external double opacity;

  @Int32()
  external int blendMode;

  @Uint32()
  external int shadowRgba;

  @Double()
  external double shadowBlur;

  @Double()
  external double shadowDx;

  @Double()
  external double shadowDy;

  @Uint32()
  external int glowRgba;

  @Double()
  external double glowBlur;

  @Double()
  external double glowWidth;

  @Int32()
  external int gradientStopCount;

  @Double()
  external double gradientX0;

  @Double()
  external double gradientY0;

  @Double()
  external double gradientX1;

  @Double()
  external double gradientY1;

  @Array(4)
  external Array<Double> gradientPositions;

  @Array(4)
  external Array<Uint32> gradientColors;
}

/// One command of a path.
final class DuiPathCommandStruct extends Struct {
  @Int32()
  external int operation;

  @Double()
  external double x1;

  @Double()
  external double y1;

  @Double()
  external double x2;

  @Double()
  external double y2;

  @Double()
  external double x3;

  @Double()
  external double y3;
}

final class DuiAccessibleNodeStruct extends Struct {
  @Uint32()
  external int structSize;

  @Int32()
  external int role;

  @Int32()
  external int parent;

  @Uint32()
  external int flags;

  @Double()
  external double left;

  @Double()
  external double top;

  @Double()
  external double width;

  @Double()
  external double height;

  external Pointer<Utf8> nameUtf8;

  external Pointer<Utf8> valueUtf8;
}

final class DuiAccessibleNodeInfoStruct extends Struct {
  @Uint32()
  external int structSize;

  @Int32()
  external int role;

  @Int32()
  external int parent;

  @Uint32()
  external int flags;

  @Double()
  external double left;

  @Double()
  external double top;

  @Double()
  external double width;

  @Double()
  external double height;

  @Int32()
  external int nameLength;

  @Int32()
  external int valueLength;
}

/// The information of a published accessible node.
final class NativeAccessibleNodeInfo {
  const NativeAccessibleNodeInfo({
    required this.role,
    required this.parent,
    required this.flags,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.nameLength,
    required this.valueLength,
  });

  final int role;
  final int parent;
  final int flags;
  final double left;
  final double top;
  final double width;
  final double height;
  final int nameLength;
  final int valueLength;
}

final class NativeTextMetrics {
  const NativeTextMetrics({
    required this.width,
    required this.height,
    required this.baseline,
  });

  final double width;
  final double height;
  final double baseline;
}

final class NativeImageSize {
  const NativeImageSize({required this.width, required this.height});

  final double width;
  final double height;
}

final class NativeRect {
  const NativeRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}

final class NativeEvent {
  const NativeEvent({
    required this.type,
    required this.windowId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.keyCode,
    required this.modifiers,
    required this.text,
    required this.compositionStart,
    required this.compositionLength,
    required this.scanCode,
  });

  final int type;
  final int windowId;
  final double x;
  final double y;
  final double width;
  final double height;
  final int keyCode;
  final int modifiers;
  final String? text;
  final int compositionStart;
  final int compositionLength;
  final int scanCode;
}

final class NativeWindowMetrics {
  const NativeWindowMetrics({
    required this.physicalWidth,
    required this.physicalHeight,
    required this.displayScale,
    required this.pixelDensity,
  });

  final int physicalWidth;
  final int physicalHeight;
  final double displayScale;
  final double pixelDensity;
}

/// The counters of the cache of the drawings of a window.
///
/// The counters tell how the native backend keeps the drawings of the shapes:
/// how many shapes it drew, how many of them took their drawing from the cache
/// and how many it had to draw at once, because their drawing does not fit the
/// cache. The counters are kept since the window was made.
final class NativeShapeCacheStats {
  const NativeShapeCacheStats({
    required this.draws,
    required this.hits,
    required this.misses,
    required this.direct,
    required this.evictions,
    required this.entries,
    required this.pixels,
  });

  /// The shapes with a shadow, a glow or a gradient that the window drew.
  final int draws;

  /// The shapes that took their drawing from the cache.
  final int hits;

  /// The shapes whose drawing was not in the cache.
  final int misses;

  /// The shapes that were drawn at once, because their drawing does not fit the
  /// cache.
  final int direct;

  /// The times the cache was emptied, because it grew over its budget.
  final int evictions;

  /// The drawings that the cache holds.
  final int entries;

  /// The pixels that the cache holds.
  final int pixels;

  @override
  String toString() {
    return 'Native shape cache: draws=$draws, hits=$hits, misses=$misses, '
        'direct=$direct, evictions=$evictions, entries=$entries, '
        'pixels=$pixels';
  }
}

typedef _AbiVersionNative = Uint32 Function();
typedef _PlatformNative = Uint32 Function();
typedef _LastErrorNative = Pointer<Utf8> Function();
typedef _ClipboardSetNative = Int32 Function(Pointer<Utf8>);
typedef _ClipboardGetNative = Pointer<Utf8> Function();
typedef _ClipboardFreeNative = Void Function(Pointer<Utf8>);
typedef _ClipboardSetDataNative =
    Int32 Function(
      Pointer<Pointer<Utf8>>,
      Pointer<Pointer<Uint8>>,
      Pointer<Size>,
      Size,
    );
typedef _ClipboardHasDataNative = Int32 Function(Pointer<Utf8>);
typedef _ClipboardGetDataNative =
    Pointer<Uint8> Function(Pointer<Utf8>, Pointer<Size>);
typedef _ClipboardFreeDataNative = Void Function(Pointer<Uint8>);
typedef _ClipboardClearNative = Int32 Function();
typedef _ClipboardGetMimeTypesNative =
    Pointer<Pointer<Utf8>> Function(Pointer<Size>);
typedef _ClipboardFreeMimeTypesNative =
    Void Function(Pointer<Pointer<Utf8>>, Size);
typedef _HostCreateNative = Pointer<DuiHostOpaque> Function();
typedef _HostDestroyNative = Void Function(Pointer<DuiHostOpaque>);
typedef _HostNextEventNative =
    Int32 Function(Pointer<DuiHostOpaque>, Pointer<DuiEventStruct>);
typedef _HostWaitEventNative =
    Int32 Function(Pointer<DuiHostOpaque>, Pointer<DuiEventStruct>, Int32);
typedef _HostWakeUpNative = Int32 Function(Pointer<DuiHostOpaque>);
typedef LiveResizeCallbackNative =
    Void Function(Pointer<Void>, Uint64, Double, Double);
typedef LiveResizeCallbackDart =
    void Function(Pointer<Void>, int, double, double);
typedef _HostSetLiveResizeCallbackNative =
    Int32 Function(
      Pointer<DuiHostOpaque>,
      Pointer<NativeFunction<LiveResizeCallbackNative>>,
      Pointer<Void>,
    );
typedef _HostSetLiveResizeCallbackDart =
    int Function(
      Pointer<DuiHostOpaque>,
      Pointer<NativeFunction<LiveResizeCallbackNative>>,
      Pointer<Void>,
    );
typedef _HostSetGpuEnabledNative =
    Int32 Function(Pointer<DuiHostOpaque>, Int32);
typedef _WindowCreateNative =
    Pointer<DuiWindowOpaque> Function(
      Pointer<DuiHostOpaque>,
      Pointer<Utf8>,
      Int32,
      Int32,
      Int32,
    );
typedef _WindowCreateChildNative =
    Pointer<DuiWindowOpaque> Function(
      Pointer<DuiHostOpaque>,
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Int32,
      Int32,
      Int32,
      Int32,
    );
typedef _WindowDestroyNative =
    Void Function(Pointer<DuiHostOpaque>, Pointer<DuiWindowOpaque>);
typedef _WindowSetSizeNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Int32, Int32);
typedef _WindowIdNative = Uint64 Function(Pointer<DuiWindowOpaque>);
typedef _WindowOpenFileDialogNative =
    Pointer<Utf8> Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<DuiFileDialogFilterStruct>,
      Size,
    );
typedef _WindowSaveFileDialogNative =
    Pointer<Utf8> Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<DuiFileDialogFilterStruct>,
      Size,
      Pointer<Utf8>,
    );
typedef _FileDialogFreePathNative = Void Function(Pointer<Utf8>);
typedef _WindowContentScaleNative = Double Function(Pointer<DuiWindowOpaque>);
typedef _WindowMetricsNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Pointer<DuiWindowMetricsStruct>);
typedef _ShapeCacheStatsNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Pointer<DuiShapeCacheStatsStruct>);
typedef _WindowBackgroundNative =
    Void Function(Pointer<DuiWindowOpaque>, Uint32);
typedef _WindowCursorNative = Int32 Function(Pointer<DuiWindowOpaque>, Int32);
typedef _WindowTitleNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Pointer<Utf8>);
typedef _WindowBorderedNative = Int32 Function(Pointer<DuiWindowOpaque>, Int32);
typedef _WindowDragRegionsNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Pointer<Double>, Int32);
typedef _WindowResizeBorderNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Double);
typedef _WindowStartDragNative = Int32 Function(Pointer<DuiWindowOpaque>);
typedef _WindowFullscreenNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Int32);
typedef _HostDisplayCountNative = Int32 Function(Pointer<DuiHostOpaque>);
typedef _HostDisplayBoundsNative =
    Int32 Function(Pointer<DuiHostOpaque>, Int32, Pointer<DuiRectStruct>);
typedef _WindowPositionNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Int32, Int32);
typedef _WindowGetPositionNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Pointer<Int32>, Pointer<Int32>);
typedef _FrameNative = Int32 Function(Pointer<DuiWindowOpaque>);
typedef _WindowPushClipNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Double, Double, Double, Double);
typedef _WindowPushClipRRectNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
    );
typedef _WindowSetCornerRadiusNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Double);
typedef _WindowPushClipSquircleNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
    );
typedef _WindowSetCornerSmoothingNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Double);
typedef _WindowPushTransformNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
    );
typedef _DrawRectNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawRoundedRectNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawSquircleRectNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawLineNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Pointer<DuiPaintStruct>,
    );
typedef _ImageCreateFromPngNative =
    Pointer<DuiImageOpaque> Function(Pointer<Uint8>, IntPtr);
typedef _ImageDestroyNative = Void Function(Pointer<DuiImageOpaque>);
typedef _ImageGetSizeNative =
    Int32 Function(Pointer<DuiImageOpaque>, Pointer<DuiImageSizeStruct>);
typedef _DrawImageNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiImageOpaque>,
      Double,
      Double,
      Double,
      Double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawPathNative =
    Void Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiPathCommandStruct>,
      Int32,
      Pointer<DuiPaintStruct>,
    );
typedef _SetAccessibilityTreeNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiAccessibleNodeStruct>,
      IntPtr,
    );
typedef _AccessibilityNodeCountNative =
    Int32 Function(Pointer<DuiWindowOpaque>);
typedef _AccessibilityNodeInfoNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Int32,
      Pointer<DuiAccessibleNodeInfoStruct>,
    );
typedef _AccessibilityNodeNameNative =
    Pointer<Utf8> Function(Pointer<DuiWindowOpaque>, Int32);
typedef _AccessibilityNodeValueNative =
    Pointer<Utf8> Function(Pointer<DuiWindowOpaque>, Int32);
typedef _DrawTextNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Double,
      Double,
      Double,
      Uint32,
      Int32,
      Pointer<Double>,
    );
typedef _TextLayoutCreateNative =
    Pointer<DuiTextLayoutOpaque> Function(Pointer<DuiTextLayoutOptionsStruct>);
typedef _TextLayoutDestroyNative = Void Function(Pointer<DuiTextLayoutOpaque>);
typedef _TextLayoutMeasureNative =
    Int32 Function(Pointer<DuiTextLayoutOpaque>, Pointer<DuiTextMetricsStruct>);
typedef _TextLayoutDrawNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiTextLayoutOpaque>,
      Double,
      Double,
      Uint32,
      Double,
    );
typedef _TextLayoutHitTestNative =
    Int32 Function(
      Pointer<DuiTextLayoutOpaque>,
      Double,
      Double,
      Pointer<DuiTextPositionStruct>,
    );
typedef _TextLayoutCaretRectNative =
    Int32 Function(
      Pointer<DuiTextLayoutOpaque>,
      Uint32,
      Pointer<DuiRectStruct>,
    );
typedef _TextLayoutSelectionRectsNative =
    Int32 Function(
      Pointer<DuiTextLayoutOpaque>,
      Uint32,
      Uint32,
      Pointer<DuiRectStruct>,
      Uint32,
      Pointer<Uint32>,
    );
typedef _TextLayoutSpanAtNative =
    Int32 Function(
      Pointer<DuiTextLayoutOpaque>,
      Double,
      Double,
      Pointer<Int32>,
    );
typedef _TextLayoutPlaceholderRectsNative =
    Int32 Function(
      Pointer<DuiTextLayoutOpaque>,
      Pointer<DuiRectStruct>,
      Uint32,
      Pointer<Uint32>,
    );

typedef _AbiVersionDart = int Function();
typedef _PlatformDart = int Function();
typedef _LastErrorDart = Pointer<Utf8> Function();
typedef _ClipboardSetDart = int Function(Pointer<Utf8>);
typedef _ClipboardGetDart = Pointer<Utf8> Function();
typedef _ClipboardFreeDart = void Function(Pointer<Utf8>);
typedef _ClipboardSetDataDart =
    int Function(
      Pointer<Pointer<Utf8>>,
      Pointer<Pointer<Uint8>>,
      Pointer<Size>,
      int,
    );
typedef _ClipboardHasDataDart = int Function(Pointer<Utf8>);
typedef _ClipboardGetDataDart =
    Pointer<Uint8> Function(Pointer<Utf8>, Pointer<Size>);
typedef _ClipboardFreeDataDart = void Function(Pointer<Uint8>);
typedef _ClipboardClearDart = int Function();
typedef _ClipboardGetMimeTypesDart =
    Pointer<Pointer<Utf8>> Function(Pointer<Size>);
typedef _ClipboardFreeMimeTypesDart =
    void Function(Pointer<Pointer<Utf8>>, int);
typedef _HostCreateDart = Pointer<DuiHostOpaque> Function();
typedef _HostDestroyDart = void Function(Pointer<DuiHostOpaque>);
typedef _HostNextEventDart =
    int Function(Pointer<DuiHostOpaque>, Pointer<DuiEventStruct>);
typedef _HostWaitEventDart =
    int Function(Pointer<DuiHostOpaque>, Pointer<DuiEventStruct>, int);
typedef _HostWakeUpDart = int Function(Pointer<DuiHostOpaque>);
typedef _WindowCreateDart =
    Pointer<DuiWindowOpaque> Function(
      Pointer<DuiHostOpaque>,
      Pointer<Utf8>,
      int,
      int,
      int,
    );
typedef _WindowCreateChildDart =
    Pointer<DuiWindowOpaque> Function(
      Pointer<DuiHostOpaque>,
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      int,
      int,
      int,
      int,
    );
typedef _WindowDestroyDart =
    void Function(Pointer<DuiHostOpaque>, Pointer<DuiWindowOpaque>);
typedef _WindowSetSizeDart = int Function(Pointer<DuiWindowOpaque>, int, int);
typedef _WindowIdDart = int Function(Pointer<DuiWindowOpaque>);
typedef _WindowOpenFileDialogDart =
    Pointer<Utf8> Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<DuiFileDialogFilterStruct>,
      int,
    );
typedef _WindowSaveFileDialogDart =
    Pointer<Utf8> Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<DuiFileDialogFilterStruct>,
      int,
      Pointer<Utf8>,
    );
typedef _FileDialogFreePathDart = void Function(Pointer<Utf8>);
typedef _WindowContentScaleDart = double Function(Pointer<DuiWindowOpaque>);
typedef _WindowMetricsDart =
    int Function(Pointer<DuiWindowOpaque>, Pointer<DuiWindowMetricsStruct>);
typedef _ShapeCacheStatsDart =
    int Function(Pointer<DuiWindowOpaque>, Pointer<DuiShapeCacheStatsStruct>);
typedef _WindowBackgroundDart = void Function(Pointer<DuiWindowOpaque>, int);
typedef _WindowCursorDart = int Function(Pointer<DuiWindowOpaque>, int);
typedef _WindowTitleDart =
    int Function(Pointer<DuiWindowOpaque>, Pointer<Utf8>);
typedef _WindowBorderedDart = int Function(Pointer<DuiWindowOpaque>, int);
typedef _WindowDragRegionsDart =
    int Function(Pointer<DuiWindowOpaque>, Pointer<Double>, int);
typedef _WindowResizeBorderDart =
    int Function(Pointer<DuiWindowOpaque>, double);
typedef _WindowStartDragDart = int Function(Pointer<DuiWindowOpaque>);
typedef _WindowFullscreenDart = int Function(Pointer<DuiWindowOpaque>, int);
typedef _HostDisplayCountDart = int Function(Pointer<DuiHostOpaque>);
typedef _HostDisplayBoundsDart =
    int Function(Pointer<DuiHostOpaque>, int, Pointer<DuiRectStruct>);
typedef _WindowPositionDart = int Function(Pointer<DuiWindowOpaque>, int, int);
typedef _WindowGetPositionDart =
    int Function(Pointer<DuiWindowOpaque>, Pointer<Int32>, Pointer<Int32>);
typedef _WindowTextInputAreaNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Double,
      Double,
      Double,
      Double,
      Double,
    );
typedef _WindowTextInputAreaDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
    );
typedef _WindowSetDamageNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Int32, Int32, Int32, Int32);
typedef _WindowSetDamageDart =
    int Function(Pointer<DuiWindowOpaque>, int, int, int, int);
typedef _WindowReadPixelsNative =
    Int32 Function(
      Pointer<DuiWindowOpaque>,
      Int32,
      Int32,
      Int32,
      Int32,
      Pointer<Uint32>,
    );
typedef _WindowReadPixelsDart =
    int Function(Pointer<DuiWindowOpaque>, int, int, int, int, Pointer<Uint32>);
typedef _WindowSetCacheEnabledNative =
    Int32 Function(Pointer<DuiWindowOpaque>, Int32);
typedef _WindowSetCacheEnabledDart =
    int Function(Pointer<DuiWindowOpaque>, int);
typedef _HostSetGpuEnabledDart = int Function(Pointer<DuiHostOpaque>, int);
typedef _FrameDart = int Function(Pointer<DuiWindowOpaque>);
typedef _WindowPushClipDart =
    int Function(Pointer<DuiWindowOpaque>, double, double, double, double);
typedef _WindowPushClipRRectDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
      double,
    );
typedef _WindowSetCornerRadiusDart =
    int Function(Pointer<DuiWindowOpaque>, double);
typedef _WindowPushClipSquircleDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
      double,
      double,
    );
typedef _WindowSetCornerSmoothingDart =
    int Function(Pointer<DuiWindowOpaque>, double);
typedef _WindowPushTransformDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
      double,
    );
typedef _DrawRectDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawRoundedRectDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
      double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawSquircleRectDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      double,
      double,
      double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawLineDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      double,
      double,
      double,
      double,
      Pointer<DuiPaintStruct>,
    );
typedef _ImageCreateFromPngDart =
    Pointer<DuiImageOpaque> Function(Pointer<Uint8>, int);
typedef _ImageDestroyDart = void Function(Pointer<DuiImageOpaque>);
typedef _ImageGetSizeDart =
    int Function(Pointer<DuiImageOpaque>, Pointer<DuiImageSizeStruct>);
typedef _DrawImageDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiImageOpaque>,
      double,
      double,
      double,
      double,
      Pointer<DuiPaintStruct>,
    );
typedef _DrawPathDart =
    void Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiPathCommandStruct>,
      int,
      Pointer<DuiPaintStruct>,
    );
typedef _SetAccessibilityTreeDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiAccessibleNodeStruct>,
      int,
    );
typedef _AccessibilityNodeCountDart = int Function(Pointer<DuiWindowOpaque>);
typedef _AccessibilityNodeInfoDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      int,
      Pointer<DuiAccessibleNodeInfoStruct>,
    );
typedef _AccessibilityNodeNameDart =
    Pointer<Utf8> Function(Pointer<DuiWindowOpaque>, int);
typedef _AccessibilityNodeValueDart =
    Pointer<Utf8> Function(Pointer<DuiWindowOpaque>, int);
typedef _DrawTextDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      Pointer<Utf8>,
      double,
      double,
      double,
      int,
      int,
      Pointer<Double>,
    );
typedef _TextLayoutCreateDart =
    Pointer<DuiTextLayoutOpaque> Function(Pointer<DuiTextLayoutOptionsStruct>);
typedef _TextLayoutDestroyDart = void Function(Pointer<DuiTextLayoutOpaque>);
typedef _TextLayoutMeasureDart =
    int Function(Pointer<DuiTextLayoutOpaque>, Pointer<DuiTextMetricsStruct>);
typedef _TextLayoutDrawDart =
    int Function(
      Pointer<DuiWindowOpaque>,
      Pointer<DuiTextLayoutOpaque>,
      double,
      double,
      int,
      double,
    );
typedef _TextLayoutHitTestDart =
    int Function(
      Pointer<DuiTextLayoutOpaque>,
      double,
      double,
      Pointer<DuiTextPositionStruct>,
    );
typedef _TextLayoutCaretRectDart =
    int Function(Pointer<DuiTextLayoutOpaque>, int, Pointer<DuiRectStruct>);
typedef _TextLayoutSelectionRectsDart =
    int Function(
      Pointer<DuiTextLayoutOpaque>,
      int,
      int,
      Pointer<DuiRectStruct>,
      int,
      Pointer<Uint32>,
    );
typedef _TextLayoutSpanAtDart =
    int Function(Pointer<DuiTextLayoutOpaque>, double, double, Pointer<Int32>);
typedef _TextLayoutPlaceholderRectsDart =
    int Function(
      Pointer<DuiTextLayoutOpaque>,
      Pointer<DuiRectStruct>,
      int,
      Pointer<Uint32>,
    );

final class NativeBindings {
  NativeBindings._(DynamicLibrary library, this.libraryPath)
    : abiVersion = library.lookupFunction<_AbiVersionNative, _AbiVersionDart>(
        'dui_abi_version',
      ),
      platform = library.lookupFunction<_PlatformNative, _PlatformDart>(
        'dui_platform',
      ),
      _lastError = library.lookupFunction<_LastErrorNative, _LastErrorDart>(
        'dui_last_error_message',
      ),
      _clipboardSet = library
          .lookupFunction<_ClipboardSetNative, _ClipboardSetDart>(
            'dui_clipboard_set_text',
          ),
      _clipboardGet = library
          .lookupFunction<_ClipboardGetNative, _ClipboardGetDart>(
            'dui_clipboard_get_text',
          ),
      _clipboardFree = library
          .lookupFunction<_ClipboardFreeNative, _ClipboardFreeDart>(
            'dui_clipboard_free_text',
          ),
      _clipboardSetData = library
          .lookupFunction<_ClipboardSetDataNative, _ClipboardSetDataDart>(
            'dui_clipboard_set_data',
          ),
      _clipboardHasData = library
          .lookupFunction<_ClipboardHasDataNative, _ClipboardHasDataDart>(
            'dui_clipboard_has_data',
          ),
      _clipboardGetData = library
          .lookupFunction<_ClipboardGetDataNative, _ClipboardGetDataDart>(
            'dui_clipboard_get_data',
          ),
      _clipboardFreeData = library
          .lookupFunction<_ClipboardFreeDataNative, _ClipboardFreeDataDart>(
            'dui_clipboard_free_data',
          ),
      _clipboardClear = library
          .lookupFunction<_ClipboardClearNative, _ClipboardClearDart>(
            'dui_clipboard_clear',
          ),
      _clipboardGetMimeTypes = library
          .lookupFunction<
            _ClipboardGetMimeTypesNative,
            _ClipboardGetMimeTypesDart
          >('dui_clipboard_get_mime_types'),
      _clipboardFreeMimeTypes = library
          .lookupFunction<
            _ClipboardFreeMimeTypesNative,
            _ClipboardFreeMimeTypesDart
          >('dui_clipboard_free_mime_types'),
      hostCreate = library.lookupFunction<_HostCreateNative, _HostCreateDart>(
        'dui_host_create',
      ),
      hostDestroy = library
          .lookupFunction<_HostDestroyNative, _HostDestroyDart>(
            'dui_host_destroy',
          ),
      hostNextEvent = library
          .lookupFunction<_HostNextEventNative, _HostNextEventDart>(
            'dui_host_next_event',
          ),
      hostWaitEvent = library
          .lookupFunction<_HostWaitEventNative, _HostWaitEventDart>(
            'dui_host_wait_event',
          ),
      hostWakeUp = library.lookupFunction<_HostWakeUpNative, _HostWakeUpDart>(
        'dui_host_wake_up',
      ),
      hostSetLiveResizeCallback = library
          .lookupFunction<
            _HostSetLiveResizeCallbackNative,
            _HostSetLiveResizeCallbackDart
          >('dui_host_set_live_resize_callback'),
      hostSetGpuEnabled = library
          .lookupFunction<_HostSetGpuEnabledNative, _HostSetGpuEnabledDart>(
            'dui_host_set_gpu_enabled',
          ),
      _windowCreate = library
          .lookupFunction<_WindowCreateNative, _WindowCreateDart>(
            'dui_window_create',
          ),
      _windowCreateChild = library
          .lookupFunction<_WindowCreateChildNative, _WindowCreateChildDart>(
            'dui_window_create_child',
          ),
      windowDestroy = library
          .lookupFunction<_WindowDestroyNative, _WindowDestroyDart>(
            'dui_window_destroy',
          ),
      windowSetSize = library
          .lookupFunction<_WindowSetSizeNative, _WindowSetSizeDart>(
            'dui_window_set_size',
          ),
      windowGetId = library.lookupFunction<_WindowIdNative, _WindowIdDart>(
        'dui_window_get_id',
      ),
      _windowOpenFileDialog = library
          .lookupFunction<
            _WindowOpenFileDialogNative,
            _WindowOpenFileDialogDart
          >('dui_window_open_file_dialog'),
      _windowSaveFileDialog = library
          .lookupFunction<
            _WindowSaveFileDialogNative,
            _WindowSaveFileDialogDart
          >('dui_window_save_file_dialog'),
      _fileDialogFreePath = library
          .lookupFunction<_FileDialogFreePathNative, _FileDialogFreePathDart>(
            'dui_file_dialog_free_path',
          ),
      windowGetContentScale = library
          .lookupFunction<_WindowContentScaleNative, _WindowContentScaleDart>(
            'dui_window_get_content_scale',
          ),
      windowIsGpu = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_is_gpu',
      ),
      _windowGetMetrics = library
          .lookupFunction<_WindowMetricsNative, _WindowMetricsDart>(
            'dui_window_get_metrics',
          ),
      _windowShapeCacheStats = library
          .lookupFunction<_ShapeCacheStatsNative, _ShapeCacheStatsDart>(
            'dui_window_shape_cache_stats',
          ),
      windowSetBackground = library
          .lookupFunction<_WindowBackgroundNative, _WindowBackgroundDart>(
            'dui_window_set_background',
          ),
      windowSetCursor = library
          .lookupFunction<_WindowCursorNative, _WindowCursorDart>(
            'dui_window_set_cursor',
          ),
      windowSetTitle = library
          .lookupFunction<_WindowTitleNative, _WindowTitleDart>(
            'dui_window_set_title',
          ),
      windowSetBordered = library
          .lookupFunction<_WindowBorderedNative, _WindowBorderedDart>(
            'dui_window_set_bordered',
          ),
      windowSetDragRegions = library
          .lookupFunction<_WindowDragRegionsNative, _WindowDragRegionsDart>(
            'dui_window_set_drag_regions',
          ),
      windowSetResizeBorder = library
          .lookupFunction<_WindowResizeBorderNative, _WindowResizeBorderDart>(
            'dui_window_set_resize_border',
          ),
      windowStartDrag = library
          .lookupFunction<_WindowStartDragNative, _WindowStartDragDart>(
            'dui_window_start_drag',
          ),
      windowMinimize = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_minimize',
      ),
      windowMaximize = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_maximize',
      ),
      windowRestore = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_restore',
      ),
      windowIsMaximized = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_is_maximized',
      ),
      windowIsVisible = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_is_visible',
      ),
      windowSetFullscreen = library
          .lookupFunction<_WindowFullscreenNative, _WindowFullscreenDart>(
            'dui_window_set_fullscreen',
          ),
      windowIsFullscreen = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_is_fullscreen',
      ),
      hostDisplayCount = library
          .lookupFunction<_HostDisplayCountNative, _HostDisplayCountDart>(
            'dui_host_display_count',
          ),
      _hostDisplayBounds = library
          .lookupFunction<_HostDisplayBoundsNative, _HostDisplayBoundsDart>(
            'dui_host_display_bounds',
          ),
      _windowSetPosition = library
          .lookupFunction<_WindowPositionNative, _WindowPositionDart>(
            'dui_window_set_position',
          ),
      _windowGetPosition = library
          .lookupFunction<_WindowGetPositionNative, _WindowGetPositionDart>(
            'dui_window_get_position',
          ),
      windowGetDisplay = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_get_display',
      ),
      windowStartTextInput = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_start_text_input',
      ),
      windowStopTextInput = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_stop_text_input',
      ),
      windowTextInputActive = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_text_input_active',
      ),
      windowSetTextInputArea = library
          .lookupFunction<_WindowTextInputAreaNative, _WindowTextInputAreaDart>(
            'dui_window_set_text_input_area',
          ),
      windowBeginFrame = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_begin_frame',
      ),
      windowSetDamage = library
          .lookupFunction<_WindowSetDamageNative, _WindowSetDamageDart>(
            'dui_window_set_damage',
          ),
      windowReadPixels = library
          .lookupFunction<_WindowReadPixelsNative, _WindowReadPixelsDart>(
            'dui_window_read_pixels',
          ),
      windowSetCacheEnabled = library
          .lookupFunction<
            _WindowSetCacheEnabledNative,
            _WindowSetCacheEnabledDart
          >('dui_window_set_cache_enabled'),
      _windowPushClip = library
          .lookupFunction<_WindowPushClipNative, _WindowPushClipDart>(
            'dui_window_push_clip_rect',
          ),
      _windowPushClipRRect = library
          .lookupFunction<_WindowPushClipRRectNative, _WindowPushClipRRectDart>(
            'dui_window_push_clip_rrect',
          ),
      _windowPushClipSquircle = library
          .lookupFunction<
            _WindowPushClipSquircleNative,
            _WindowPushClipSquircleDart
          >('dui_window_push_clip_squircle'),
      windowSetCornerRadius = library
          .lookupFunction<
            _WindowSetCornerRadiusNative,
            _WindowSetCornerRadiusDart
          >('dui_window_set_corner_radius'),
      windowSetCornerSmoothing = library
          .lookupFunction<
            _WindowSetCornerSmoothingNative,
            _WindowSetCornerSmoothingDart
          >('dui_window_set_corner_smoothing'),
      _windowPopClip = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_pop_clip',
      ),
      _windowPushTransform = library
          .lookupFunction<_WindowPushTransformNative, _WindowPushTransformDart>(
            'dui_window_push_transform',
          ),
      _windowPopTransform = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_pop_transform',
      ),
      drawRect = library.lookupFunction<_DrawRectNative, _DrawRectDart>(
        'dui_draw_rect',
      ),
      drawRoundedRect = library
          .lookupFunction<_DrawRoundedRectNative, _DrawRoundedRectDart>(
            'dui_draw_rounded_rect',
          ),
      drawSquircleRect = library
          .lookupFunction<_DrawSquircleRectNative, _DrawSquircleRectDart>(
            'dui_draw_squircle_rect',
          ),
      drawLine = library.lookupFunction<_DrawLineNative, _DrawLineDart>(
        'dui_draw_line',
      ),
      _drawPath = library.lookupFunction<_DrawPathNative, _DrawPathDart>(
        'dui_draw_path',
      ),
      _imageCreateFromPng = library
          .lookupFunction<_ImageCreateFromPngNative, _ImageCreateFromPngDart>(
            'dui_image_create_from_png',
          ),
      _imageDestroy = library
          .lookupFunction<_ImageDestroyNative, _ImageDestroyDart>(
            'dui_image_destroy',
          ),
      _imageGetSize = library
          .lookupFunction<_ImageGetSizeNative, _ImageGetSizeDart>(
            'dui_image_get_size',
          ),
      _drawImage = library.lookupFunction<_DrawImageNative, _DrawImageDart>(
        'dui_draw_image',
      ),
      _setAccessibilityTree = library
          .lookupFunction<
            _SetAccessibilityTreeNative,
            _SetAccessibilityTreeDart
          >('dui_window_set_accessibility_tree'),
      _accessibilityNodeCount = library
          .lookupFunction<
            _AccessibilityNodeCountNative,
            _AccessibilityNodeCountDart
          >('dui_window_get_accessibility_node_count'),
      _accessibilityNodeInfo = library
          .lookupFunction<
            _AccessibilityNodeInfoNative,
            _AccessibilityNodeInfoDart
          >('dui_window_get_accessibility_node_info'),
      _accessibilityNodeName = library
          .lookupFunction<
            _AccessibilityNodeNameNative,
            _AccessibilityNodeNameDart
          >('dui_window_get_accessibility_node_name'),
      _accessibilityNodeValue = library
          .lookupFunction<
            _AccessibilityNodeValueNative,
            _AccessibilityNodeValueDart
          >('dui_window_get_accessibility_node_value'),
      _drawText = library.lookupFunction<_DrawTextNative, _DrawTextDart>(
        'dui_draw_text',
      ),
      _textLayoutCreate = library
          .lookupFunction<_TextLayoutCreateNative, _TextLayoutCreateDart>(
            'dui_text_layout_create',
          ),
      textLayoutDestroy = library
          .lookupFunction<_TextLayoutDestroyNative, _TextLayoutDestroyDart>(
            'dui_text_layout_destroy',
          ),
      _textLayoutMeasure = library
          .lookupFunction<_TextLayoutMeasureNative, _TextLayoutMeasureDart>(
            'dui_text_layout_measure',
          ),
      _textLayoutDraw = library
          .lookupFunction<_TextLayoutDrawNative, _TextLayoutDrawDart>(
            'dui_text_layout_draw',
          ),
      _textLayoutHitTest = library
          .lookupFunction<_TextLayoutHitTestNative, _TextLayoutHitTestDart>(
            'dui_text_layout_hit_test',
          ),
      _textLayoutCaretRect = library
          .lookupFunction<_TextLayoutCaretRectNative, _TextLayoutCaretRectDart>(
            'dui_text_layout_caret_rect',
          ),
      _textLayoutSelectionRects = library
          .lookupFunction<
            _TextLayoutSelectionRectsNative,
            _TextLayoutSelectionRectsDart
          >('dui_text_layout_selection_rects'),
      _textLayoutSpanAt = library
          .lookupFunction<_TextLayoutSpanAtNative, _TextLayoutSpanAtDart>(
            'dui_text_layout_span_at',
          ),
      _textLayoutPlaceholderRects = library
          .lookupFunction<
            _TextLayoutPlaceholderRectsNative,
            _TextLayoutPlaceholderRectsDart
          >('dui_text_layout_placeholder_rects'),
      windowPresent = library.lookupFunction<_FrameNative, _FrameDart>(
        'dui_window_present',
      ) {
    if (abiVersion() != expectedAbiVersion) {
      throw StateError('Unsupported dui_native ABI version: ${abiVersion()}.');
    }
  }

  /// The ABI version that the Dart side expects from the native library.
  ///
  /// The version is stated in one place, so the tools that load the library
  /// and the tests that check it read the same number.
  static const int expectedAbiVersion = 32;

  final _AbiVersionDart abiVersion;

  /// The platform the library runs on.
  ///
  /// The answer is a number of the native part: 1 is macOS, 2 is Windows and
  /// 3 is the rest of the systems.
  final _PlatformDart platform;

  /// The path the native library was loaded from.
  ///
  /// It shows whether the library came from the installed package, from the
  /// folder of the executable or from an explicit path.
  final String libraryPath;

  final _LastErrorDart _lastError;
  final _ClipboardSetDart _clipboardSet;
  final _ClipboardGetDart _clipboardGet;
  final _ClipboardFreeDart _clipboardFree;
  final _ClipboardSetDataDart _clipboardSetData;
  final _ClipboardHasDataDart _clipboardHasData;
  final _ClipboardGetDataDart _clipboardGetData;
  final _ClipboardFreeDataDart _clipboardFreeData;
  final _ClipboardClearDart _clipboardClear;
  final _ClipboardGetMimeTypesDart _clipboardGetMimeTypes;
  final _ClipboardFreeMimeTypesDart _clipboardFreeMimeTypes;
  final _HostCreateDart hostCreate;
  final _HostDestroyDart hostDestroy;
  final _HostNextEventDart hostNextEvent;
  final _HostWaitEventDart hostWaitEvent;
  final _HostWakeUpDart hostWakeUp;
  final _HostSetLiveResizeCallbackDart hostSetLiveResizeCallback;
  final _HostSetGpuEnabledDart hostSetGpuEnabled;
  final _WindowCreateDart _windowCreate;
  final _WindowCreateChildDart _windowCreateChild;
  final _WindowDestroyDart windowDestroy;
  final _WindowSetSizeDart windowSetSize;
  final _WindowIdDart windowGetId;
  final _WindowOpenFileDialogDart _windowOpenFileDialog;
  final _WindowSaveFileDialogDart _windowSaveFileDialog;
  final _FileDialogFreePathDart _fileDialogFreePath;
  final _WindowContentScaleDart windowGetContentScale;
  final _FrameDart windowIsGpu;
  final _WindowMetricsDart _windowGetMetrics;
  final _ShapeCacheStatsDart _windowShapeCacheStats;
  final _WindowBackgroundDart windowSetBackground;
  final _WindowCursorDart windowSetCursor;
  final _WindowTitleDart windowSetTitle;
  final _WindowBorderedDart windowSetBordered;
  final _WindowDragRegionsDart windowSetDragRegions;
  final _WindowResizeBorderDart windowSetResizeBorder;
  final _WindowStartDragDart windowStartDrag;
  final _FrameDart windowMinimize;
  final _FrameDart windowMaximize;
  final _FrameDart windowRestore;
  final _FrameDart windowIsMaximized;
  final _FrameDart windowIsVisible;
  final _WindowFullscreenDart windowSetFullscreen;
  final _FrameDart windowIsFullscreen;
  final _HostDisplayCountDart hostDisplayCount;
  final _HostDisplayBoundsDart _hostDisplayBounds;
  final _WindowPositionDart _windowSetPosition;
  final _WindowGetPositionDart _windowGetPosition;
  final _FrameDart windowGetDisplay;
  final _FrameDart windowStartTextInput;
  final _FrameDart windowStopTextInput;
  final _FrameDart windowTextInputActive;
  final _WindowTextInputAreaDart windowSetTextInputArea;
  final _FrameDart windowBeginFrame;
  final _WindowSetDamageDart windowSetDamage;
  final _WindowReadPixelsDart windowReadPixels;
  final _WindowSetCacheEnabledDart windowSetCacheEnabled;
  final _WindowPushClipDart _windowPushClip;
  final _WindowPushClipRRectDart _windowPushClipRRect;
  final _WindowPushClipSquircleDart _windowPushClipSquircle;
  final _WindowSetCornerRadiusDart windowSetCornerRadius;
  final _WindowSetCornerSmoothingDart windowSetCornerSmoothing;
  final _FrameDart _windowPopClip;
  final _WindowPushTransformDart _windowPushTransform;
  final _FrameDart _windowPopTransform;
  final _DrawRectDart drawRect;
  final _DrawRoundedRectDart drawRoundedRect;
  final _DrawSquircleRectDart drawSquircleRect;
  final _DrawLineDart drawLine;
  final _DrawPathDart _drawPath;
  final _ImageCreateFromPngDart _imageCreateFromPng;
  final _ImageDestroyDart _imageDestroy;
  final _ImageGetSizeDart _imageGetSize;
  final _DrawImageDart _drawImage;
  final _SetAccessibilityTreeDart _setAccessibilityTree;
  final _AccessibilityNodeCountDart _accessibilityNodeCount;
  final _AccessibilityNodeInfoDart _accessibilityNodeInfo;
  final _AccessibilityNodeNameDart _accessibilityNodeName;
  final _AccessibilityNodeValueDart _accessibilityNodeValue;
  final _DrawTextDart _drawText;
  final _TextLayoutCreateDart _textLayoutCreate;
  final _TextLayoutDestroyDart textLayoutDestroy;
  final _TextLayoutMeasureDart _textLayoutMeasure;
  final _TextLayoutDrawDart _textLayoutDraw;
  final _TextLayoutHitTestDart _textLayoutHitTest;
  final _TextLayoutCaretRectDart _textLayoutCaretRect;
  final _TextLayoutSelectionRectsDart _textLayoutSelectionRects;
  final _TextLayoutSpanAtDart _textLayoutSpanAt;
  final _TextLayoutPlaceholderRectsDart _textLayoutPlaceholderRects;
  final _FrameDart windowPresent;

  String get lastError {
    final pointer = _lastError();
    return pointer == nullptr
        ? 'Unknown native error.'
        : pointer.toDartString();
  }

  /// Makes a window of the system.
  ///
  /// A transparent window draws into a buffer that keeps the alpha of every
  /// pixel, so the corners of the window can be round and smooth: the desktop
  /// shows through the pixels that are clear. The system of the window needs to
  /// know it when the window is made, so the answer cannot change later.
  Pointer<DuiWindowOpaque> windowCreate(
    Pointer<DuiHostOpaque> host,
    Pointer<Utf8> title,
    int width,
    int height, [
    int transparent = 0,
  ]) => _windowCreate(host, title, width, height, transparent);

  /// Makes a window of the system that belongs to another window.
  ///
  /// A modal child takes the input of the parent for itself. The child is
  /// transparent when the answer says so.
  Pointer<DuiWindowOpaque> windowCreateChild(
    Pointer<DuiHostOpaque> host,
    Pointer<DuiWindowOpaque> parent,
    Pointer<Utf8> title,
    int width,
    int height,
    int modal, [
    int transparent = 0,
  ]) => _windowCreateChild(
    host,
    parent,
    title,
    width,
    height,
    modal,
    transparent,
  );

  String? openFileDialog(
    Pointer<DuiWindowOpaque> window, {
    String? title,
    String? initialDirectory,
    List<FileDialogFilter> filters = const [],
  }) {
    return using<String?>((arena) {
      final path = _windowOpenFileDialog(
        window,
        title?.toNativeUtf8(allocator: arena) ?? nullptr,
        initialDirectory?.toNativeUtf8(allocator: arena) ?? nullptr,
        _nativeFilters(arena, filters),
        filters.length,
      );
      return _dialogPath(path, 'open-file');
    });
  }

  /// Shows the save-file dialog of the system and returns the path of the
  /// file that the user chose.
  ///
  /// The name of the file that the dialog opens with is the name of the
  /// default. The result is null when the user closed the dialog without
  /// choosing a file.
  String? saveFileDialog(
    Pointer<DuiWindowOpaque> window, {
    String? title,
    String? initialDirectory,
    String? defaultName,
    List<FileDialogFilter> filters = const [],
  }) {
    return using<String?>((arena) {
      final path = _windowSaveFileDialog(
        window,
        title?.toNativeUtf8(allocator: arena) ?? nullptr,
        initialDirectory?.toNativeUtf8(allocator: arena) ?? nullptr,
        _nativeFilters(arena, filters),
        filters.length,
        defaultName?.toNativeUtf8(allocator: arena) ?? nullptr,
      );
      return _dialogPath(path, 'save-file');
    });
  }

  /// Reads the path of the file that the user chose.
  String? _dialogPath(Pointer<Utf8> path, String kind) {
    if (path == nullptr) {
      final error = lastError;
      if (error.isNotEmpty) {
        throw StateError('Could not show $kind dialog: $error');
      }
      return null;
    }
    try {
      return path.toDartString();
    } finally {
      _fileDialogFreePath(path);
    }
  }

  /// Puts the filters of the dialog into the memory of the native part.
  Pointer<DuiFileDialogFilterStruct> _nativeFilters(
    Arena arena,
    List<FileDialogFilter> filters,
  ) {
    if (filters.isEmpty) return nullptr;
    final Pointer<DuiFileDialogFilterStruct> nativeFilters = arena(
      filters.length,
    );
    for (var index = 0; index < filters.length; index++) {
      final filter = filters[index];
      if (filter.name.trim().isEmpty || filter.extensions.isEmpty) {
        throw ArgumentError.value(
          filter,
          'filters',
          'Each filter needs a name and at least one extension.',
        );
      }
      final spec = filter.extensions
          .map((extension) {
            final normalized = extension.startsWith('.')
                ? extension.substring(1)
                : extension;
            if (normalized == '*') return '*.*';
            if (normalized.isEmpty ||
                normalized.contains(RegExp(r'[*?;/\\]'))) {
              throw ArgumentError.value(
                extension,
                'filters',
                'Invalid file extension.',
              );
            }
            return '*.$normalized';
          })
          .join(';');
      nativeFilters[index]
        ..nameUtf8 = filter.name.toNativeUtf8(allocator: arena)
        ..specUtf8 = spec.toNativeUtf8(allocator: arena);
    }
    return nativeFilters;
  }

  void pushClipRect(
    Pointer<DuiWindowOpaque> window,
    double x,
    double y,
    double width,
    double height,
  ) {
    if (_windowPushClip(window, x, y, width, height) == 0) {
      throw StateError('Could not push native clip: $lastError');
    }
  }

  /// Cuts the drawing that follows to the rounded rectangle.
  void pushClipRRect(
    Pointer<DuiWindowOpaque> window,
    double x,
    double y,
    double width,
    double height,
    double radiusX,
    double radiusY,
  ) {
    if (_windowPushClipRRect(window, x, y, width, height, radiusX, radiusY) ==
        0) {
      throw StateError('Could not push native clip: $lastError');
    }
  }

  /// Cuts the drawing that follows to the squircle.
  void pushClipSquircle(
    Pointer<DuiWindowOpaque> window,
    double x,
    double y,
    double width,
    double height,
    double radiusX,
    double radiusY,
    double smoothing,
  ) {
    if (_windowPushClipSquircle(
          window,
          x,
          y,
          width,
          height,
          radiusX,
          radiusY,
          smoothing,
        ) ==
        0) {
      throw StateError('Could not push native clip: $lastError');
    }
  }

  /// Rounds the corners of the window of the system.
  void setCornerRadius(Pointer<DuiWindowOpaque> window, double radius) {
    if (windowSetCornerRadius(window, radius) == 0) {
      throw StateError('Could not set the corners of the window: $lastError');
    }
  }

  /// Sets the smoothing of the corners of the window.
  void setCornerSmoothing(Pointer<DuiWindowOpaque> window, double smoothing) {
    if (windowSetCornerSmoothing(window, smoothing) == 0) {
      throw StateError(
        'Could not set the smoothing of the corners of the window: $lastError',
      );
    }
  }

  void popClip(Pointer<DuiWindowOpaque> window) {
    if (_windowPopClip(window) == 0) {
      throw StateError('Could not restore native clip: $lastError');
    }
  }

  void pushTransform(Pointer<DuiWindowOpaque> window, Matrix matrix) {
    if (_windowPushTransform(
          window,
          matrix.a,
          matrix.b,
          matrix.c,
          matrix.d,
          matrix.e,
          matrix.f,
        ) ==
        0) {
      throw StateError('Could not push native transform: $lastError');
    }
  }

  void popTransform(Pointer<DuiWindowOpaque> window) {
    if (_windowPopTransform(window) == 0) {
      throw StateError('Could not restore native transform: $lastError');
    }
  }

  bool writeClipboardText(String text) {
    final pointer = text.toNativeUtf8();
    try {
      if (_clipboardSet(pointer) == 0) {
        throw StateError('Could not write clipboard text: $lastError');
      }
      return true;
    } finally {
      calloc.free(pointer);
    }
  }

  String? readClipboardText() {
    final pointer = _clipboardGet();
    if (pointer == nullptr) return null;
    try {
      final text = pointer.toDartString();
      return text.isEmpty ? null : text;
    } finally {
      _clipboardFree(pointer);
    }
  }

  bool writeClipboardData(Map<String, List<int>> formats) {
    if (formats.isEmpty) {
      throw ArgumentError.value(formats, 'formats', 'Must not be empty.');
    }
    using((arena) {
      final mimeTypes = arena<Pointer<Utf8>>(formats.length);
      final data = arena<Pointer<Uint8>>(formats.length);
      final sizes = arena<Size>(formats.length);
      var index = 0;
      for (final entry in formats.entries) {
        if (entry.key.isEmpty) {
          throw ArgumentError.value(entry.key, 'formats', 'Empty MIME type.');
        }
        final bytes = arena<Uint8>(
          entry.value.isEmpty ? 1 : entry.value.length,
        );
        bytes.asTypedList(entry.value.length).setAll(0, entry.value);
        mimeTypes[index] = entry.key.toNativeUtf8(allocator: arena);
        data[index] = bytes;
        sizes[index] = entry.value.length;
        index++;
      }
      if (_clipboardSetData(mimeTypes, data, sizes, formats.length) == 0) {
        throw StateError('Could not write formatted clipboard: $lastError');
      }
    });
    return true;
  }

  bool hasClipboardData(String mimeType) {
    final pointer = mimeType.toNativeUtf8();
    try {
      return _clipboardHasData(pointer) != 0;
    } finally {
      calloc.free(pointer);
    }
  }

  Uint8List? readClipboardData(String mimeType) {
    return using<Uint8List?>((arena) {
      final mime = mimeType.toNativeUtf8(allocator: arena);
      final size = arena<Size>();
      final data = _clipboardGetData(mime, size);
      if (data == nullptr) return null;
      try {
        return Uint8List.fromList(data.asTypedList(size.value));
      } finally {
        _clipboardFreeData(data);
      }
    });
  }

  bool clearClipboard() {
    if (_clipboardClear() == 0) {
      throw StateError('Could not clear clipboard: $lastError');
    }
    return true;
  }

  List<String> readClipboardMimeTypes() {
    return using<List<String>>((arena) {
      final count = arena<Size>();
      final types = _clipboardGetMimeTypes(count);
      if (types == nullptr) {
        throw StateError('Could not read clipboard MIME types: $lastError');
      }
      try {
        return List<String>.unmodifiable(
          List<String>.generate(
            count.value,
            (index) => types[index].toDartString(),
          ),
        );
      } finally {
        _clipboardFreeMimeTypes(types, count.value);
      }
    });
  }

  NativeWindowMetrics windowMetrics(
    Pointer<DuiWindowOpaque> window,
    Arena arena,
  ) {
    final metrics = arena<DuiWindowMetricsStruct>();
    if (_windowGetMetrics(window, metrics) == 0) {
      throw StateError('Could not read native window metrics: $lastError');
    }
    final value = metrics.ref;
    return NativeWindowMetrics(
      physicalWidth: value.physicalWidth,
      physicalHeight: value.physicalHeight,
      displayScale: value.displayScale,
      pixelDensity: value.pixelDensity,
    );
  }

  NativeShapeCacheStats shapeCacheStats(
    Pointer<DuiWindowOpaque> window,
    Arena arena,
  ) {
    final stats = arena<DuiShapeCacheStatsStruct>();
    if (_windowShapeCacheStats(window, stats) == 0) {
      throw StateError(
        'Could not read native shape cache statistics: $lastError',
      );
    }
    final value = stats.ref;
    return NativeShapeCacheStats(
      draws: value.draws,
      hits: value.hits,
      misses: value.misses,
      direct: value.direct,
      evictions: value.evictions,
      entries: value.entries,
      pixels: value.pixels,
    );
  }

  /// The number of the displays of the system.
  int displayCount(Pointer<DuiHostOpaque> host) => hostDisplayCount(host);

  /// The bounds of a display in the coordinates of the desktop.
  NativeRect displayBounds(
    Pointer<DuiHostOpaque> host,
    int index,
    Arena arena,
  ) {
    final rect = arena<DuiRectStruct>();
    if (_hostDisplayBounds(host, index, rect) == 0) {
      throw StateError('Could not read the bounds of the display: $lastError');
    }
    return _nativeRect(rect.ref);
  }

  /// Moves the window to a place of the desktop.
  void moveWindow(Pointer<DuiWindowOpaque> window, int x, int y) {
    if (_windowSetPosition(window, x, y) == 0) {
      throw StateError('Could not move the native window: $lastError');
    }
  }

  /// The place of the window in the coordinates of the desktop.
  (int, int) windowPosition(Pointer<DuiWindowOpaque> window, Arena arena) {
    final x = arena<Int32>();
    final y = arena<Int32>();
    if (_windowGetPosition(window, x, y) == 0) {
      throw StateError(
        'Could not read the position of the native window: $lastError',
      );
    }
    return (x.value, y.value);
  }

  /// The index of the display the window stands on.
  int windowDisplayIndex(Pointer<DuiWindowOpaque> window) {
    final index = windowGetDisplay(window);
    if (index < 0) {
      throw StateError(
        'Could not read the display of the native window: $lastError',
      );
    }
    return index;
  }

  NativeEvent? nextEvent(Pointer<DuiHostOpaque> host, Arena arena) {
    final event = arena<DuiEventStruct>();
    final result = hostNextEvent(host, event);
    return _decodeEvent(event, result);
  }

  NativeEvent? waitEvent(
    Pointer<DuiHostOpaque> host,
    Arena arena, {
    int timeoutMs = -1,
  }) {
    final event = arena<DuiEventStruct>();
    final result = hostWaitEvent(host, event, timeoutMs);
    return _decodeEvent(event, result);
  }

  void wakeUp(Pointer<DuiHostOpaque> host) {
    if (hostWakeUp(host) == 0) {
      throw StateError('Could not wake up SDL host: $lastError');
    }
  }

  NativeEvent? _decodeEvent(Pointer<DuiEventStruct> event, int result) {
    if (result < 0) throw StateError(lastError);
    if (result == 0) return null;
    final value = event.ref;
    return NativeEvent(
      type: value.type,
      windowId: value.windowId,
      x: value.x,
      y: value.y,
      width: value.width,
      height: value.height,
      keyCode: value.keyCode,
      modifiers: value.modifiers,
      text: value.textUtf8 == nullptr ? null : value.textUtf8.toDartString(),
      compositionStart: value.compositionStart,
      compositionLength: value.compositionLength,
      scanCode: value.scanCode,
    );
  }

  /// Draws shaped text through the native backend.
  ///
  /// Returns the logical width of the drawn text, or -1 when the native draw
  /// failed. The anchor point depends on the alignment: start uses the left
  /// edge of the text, center its middle and end its right edge.
  double drawText(
    Pointer<DuiWindowOpaque> window,
    Pointer<Utf8> text,
    double x,
    double y,
    double fontSize,
    int color,
    int alignment,
  ) {
    return using((arena) {
      final width = arena<Double>();
      final result = _drawText(
        window,
        text,
        x,
        y,
        fontSize,
        color,
        alignment,
        width,
      );
      return result == 0 ? -1.0 : width.value;
    });
  }

  Pointer<DuiTextLayoutOpaque> textLayoutCreate({
    required String text,
    required double fontSize,
    required double maxWidth,
    required double scale,
    required Arena arena,
    String? fontFamily,
    int fontWeight = TextLayoutOptions.normalFontWeight,
    int alignment = 0,
    int direction = 0,
    int ellipsize = 0,
    List<TextLayoutSpan> spans = const [],
    List<TextLayoutPlaceholder> placeholders = const [],
  }) {
    final textUtf8 = text.toNativeUtf8(allocator: arena);
    final familyUtf8 = fontFamily?.toNativeUtf8(allocator: arena);
    final options = arena<DuiTextLayoutOptionsStruct>();
    final value = options.ref;
    value.structSize = sizeOf<DuiTextLayoutOptionsStruct>();
    value.textUtf8 = textUtf8;
    value.textLength = utf8.encode(text).length;
    value.fontFamilyUtf8 = familyUtf8 ?? nullptr;
    value.fontFamilyLength = fontFamily == null
        ? 0
        : utf8.encode(fontFamily).length;
    value.fontSize = fontSize;
    value.maxWidth = maxWidth;
    value.scale = scale;
    value.alignment = alignment;
    value.direction = direction;
    value.ellipsize = ellipsize;
    value.spans = _writeSpans(spans, arena);
    value.spanCount = spans.length;
    value.placeholders = _writePlaceholders(placeholders, arena);
    value.placeholderCount = placeholders.length;
    value.fontWeight = fontWeight;
    final layout = _textLayoutCreate(options);
    if (layout == nullptr) {
      throw StateError('Could not create native text layout: $lastError');
    }
    return layout;
  }

  /// Writes the places of a text into the memory of the arena.
  ///
  /// The offsets of the places are the offsets of the text in UTF-16 code
  /// units, the same offsets the rest of the text ABI uses.
  static Pointer<DuiTextPlaceholderStruct> _writePlaceholders(
    List<TextLayoutPlaceholder> placeholders,
    Arena arena,
  ) {
    if (placeholders.isEmpty) return nullptr;
    final buffer = arena<DuiTextPlaceholderStruct>(placeholders.length);
    for (var index = 0; index < placeholders.length; index++) {
      final placeholder = placeholders[index];
      final value = (buffer + index).ref;
      value.structSize = sizeOf<DuiTextPlaceholderStruct>();
      value.startUtf16 = placeholder.start;
      value.endUtf16 = placeholder.end;
      value.width = placeholder.width;
      value.height = placeholder.height;
    }
    return buffer;
  }

  /// Writes the spans of a text into the memory of the arena.
  ///
  /// The offsets of the spans are the offsets of the text in UTF-16 code units,
  /// the same offsets the rest of the text ABI uses.
  static Pointer<DuiTextSpanStruct> _writeSpans(
    List<TextLayoutSpan> spans,
    Arena arena,
  ) {
    if (spans.isEmpty) return nullptr;
    final buffer = arena<DuiTextSpanStruct>(spans.length);
    for (var index = 0; index < spans.length; index++) {
      final span = spans[index];
      final value = (buffer + index).ref;
      value.structSize = sizeOf<DuiTextSpanStruct>();
      value.startUtf16 = span.start;
      value.endUtf16 = span.end;
      value.rgba = span.color?.value ?? 0;
      value.flags = spanFlags(span);
    }
    return buffer;
  }

  NativeTextMetrics textLayoutMeasure(
    Pointer<DuiTextLayoutOpaque> layout,
    Arena arena,
  ) {
    final metrics = arena<DuiTextMetricsStruct>();
    if (_textLayoutMeasure(layout, metrics) == 0) {
      throw StateError('Could not measure native text layout: $lastError');
    }
    final value = metrics.ref;
    return NativeTextMetrics(
      width: value.width,
      height: value.height,
      baseline: value.baseline,
    );
  }

  void textLayoutDraw(
    Pointer<DuiWindowOpaque> window,
    Pointer<DuiTextLayoutOpaque> layout,
    double x,
    double y,
    int rgba,
    double opacity,
  ) {
    if (_textLayoutDraw(window, layout, x, y, rgba, opacity) == 0) {
      throw StateError('Could not draw native text layout: $lastError');
    }
  }

  int textLayoutHitTest(
    Pointer<DuiTextLayoutOpaque> layout,
    double x,
    double y,
    Arena arena,
  ) {
    final position = arena<DuiTextPositionStruct>();
    if (_textLayoutHitTest(layout, x, y, position) == 0) {
      throw StateError('Could not hit test native text layout: $lastError');
    }
    return position.ref.offsetUtf16;
  }

  NativeRect textLayoutCaretRect(
    Pointer<DuiTextLayoutOpaque> layout,
    int offsetUtf16,
    Arena arena,
  ) {
    final rect = arena<DuiRectStruct>();
    if (_textLayoutCaretRect(layout, offsetUtf16, rect) == 0) {
      throw StateError('Could not get native caret rectangle: $lastError');
    }
    return _nativeRect(rect.ref);
  }

  List<NativeRect> textLayoutSelectionRects(
    Pointer<DuiTextLayoutOpaque> layout,
    int startUtf16,
    int endUtf16,
    Arena arena,
  ) {
    final count = arena<Uint32>();
    if (_textLayoutSelectionRects(
          layout,
          startUtf16,
          endUtf16,
          nullptr,
          0,
          count,
        ) ==
        0) {
      throw StateError(
        'Could not count native selection rectangles: $lastError',
      );
    }
    final requiredCount = count.value;
    if (requiredCount == 0) return const [];
    final rects = arena<DuiRectStruct>(requiredCount);
    if (_textLayoutSelectionRects(
          layout,
          startUtf16,
          endUtf16,
          rects,
          requiredCount,
          count,
        ) ==
        0) {
      throw StateError(
        'Could not read native selection rectangles: $lastError',
      );
    }
    return List<NativeRect>.generate(
      count.value,
      (index) => _nativeRect((rects + index).ref),
      growable: false,
    );
  }

  /// The place of the span of the text under the point.
  ///
  /// The place is the number the span had in the list of the spans of the
  /// layout, and it is -1 when the point stands outside of the spans.
  int textLayoutSpanAt(
    Pointer<DuiTextLayoutOpaque> layout,
    double x,
    double y,
    Arena arena,
  ) {
    final index = arena<Int32>();
    if (_textLayoutSpanAt(layout, x, y, index) == 0) {
      throw StateError(
        'Could not find the native span under the point: $lastError',
      );
    }
    return index.value;
  }

  /// The boxes of the objects of the text.
  ///
  /// The boxes stand in the order of the places of the objects in the text.
  List<NativeRect> textLayoutPlaceholderRects(
    Pointer<DuiTextLayoutOpaque> layout,
    Arena arena,
  ) {
    final count = arena<Uint32>();
    if (_textLayoutPlaceholderRects(layout, nullptr, 0, count) == 0) {
      throw StateError(
        'Could not count native placeholder rectangles: $lastError',
      );
    }
    final requiredCount = count.value;
    if (requiredCount == 0) return const [];
    final rects = arena<DuiRectStruct>(requiredCount);
    if (_textLayoutPlaceholderRects(layout, rects, requiredCount, count) == 0) {
      throw StateError(
        'Could not read native placeholder rectangles: $lastError',
      );
    }
    return List<NativeRect>.generate(
      count.value,
      (index) => _nativeRect((rects + index).ref),
      growable: false,
    );
  }

  static NativeRect _nativeRect(DuiRectStruct value) => NativeRect(
    left: value.left,
    top: value.top,
    width: value.width,
    height: value.height,
  );

  /// Decodes a PNG image from the given bytes.
  ///
  /// Returns a null pointer when the data is not a readable PNG; the reason is
  /// available through [lastError].
  Pointer<DuiImageOpaque> imageCreateFromPng(Uint8List bytes) {
    final data = calloc<Uint8>(bytes.length);
    try {
      data.asTypedList(bytes.length).setAll(0, bytes);
      return _imageCreateFromPng(data, bytes.length);
    } finally {
      calloc.free(data);
    }
  }

  /// Reads the pixel size of an image.
  NativeImageSize imageGetSize(Pointer<DuiImageOpaque> image, Arena arena) {
    final size = arena<DuiImageSizeStruct>();
    if (_imageGetSize(image, size) == 0) {
      throw StateError('Could not read the native image size: $lastError');
    }
    final value = size.ref;
    return NativeImageSize(width: value.width, height: value.height);
  }

  /// Releases an image.
  void imageDestroy(Pointer<DuiImageOpaque> image) => _imageDestroy(image);

  /// Draws an image into the destination rectangle.
  void drawImage(
    Pointer<DuiWindowOpaque> window,
    Pointer<DuiImageOpaque> image,
    double x,
    double y,
    double width,
    double height,
    Pointer<DuiPaintStruct> paint,
  ) {
    _drawImage(window, image, x, y, width, height, paint);
  }

  /// Draws a path.
  ///
  /// The commands are read in the order they are given.
  void drawPath(
    Pointer<DuiWindowOpaque> window,
    Pointer<DuiPathCommandStruct> commands,
    int count,
    Pointer<DuiPaintStruct> paint,
  ) {
    _drawPath(window, commands, count, paint);
  }

  /// Publishes the semantics tree of the window.
  void windowSetAccessibilityTree(
    Pointer<DuiWindowOpaque> window,
    Pointer<DuiAccessibleNodeStruct> nodes,
    int count,
  ) {
    if (_setAccessibilityTree(window, nodes, count) == 0) {
      throw StateError('Could not publish the accessibility tree: $lastError');
    }
  }

  /// The number of the published accessible nodes.
  int windowGetAccessibilityNodeCount(Pointer<DuiWindowOpaque> window) {
    final count = _accessibilityNodeCount(window);
    if (count == 0 && lastError.isNotEmpty) {
      throw StateError('Could not read the accessibility tree: $lastError');
    }
    return count;
  }

  /// The information of a published accessible node.
  NativeAccessibleNodeInfo windowGetAccessibilityNodeInfo(
    Pointer<DuiWindowOpaque> window,
    int index,
    Arena arena,
  ) {
    final info = arena<DuiAccessibleNodeInfoStruct>();
    if (_accessibilityNodeInfo(window, index, info) == 0) {
      throw StateError('Could not read the accessible node $index: $lastError');
    }
    final value = info.ref;
    return NativeAccessibleNodeInfo(
      role: value.role,
      parent: value.parent,
      flags: value.flags,
      left: value.left,
      top: value.top,
      width: value.width,
      height: value.height,
      nameLength: value.nameLength,
      valueLength: value.valueLength,
    );
  }

  /// The name of a published accessible node.
  ///
  /// The returned pointer stays valid until the next call on the same thread.
  Pointer<Utf8> windowGetAccessibilityNodeName(
    Pointer<DuiWindowOpaque> window,
    int index,
  ) => _accessibilityNodeName(window, index);

  /// The value of a published accessible node.
  ///
  /// The returned pointer stays valid until the next call on the same thread.
  Pointer<Utf8> windowGetAccessibilityNodeValue(
    Pointer<DuiWindowOpaque> window,
    int index,
  ) => _accessibilityNodeValue(window, index);

  static NativeBindings open({
    String? libraryPath,
    List<String> additionalCandidates = const [],
  }) {
    final candidates = <String>[
      if (libraryPath != null) libraryPath,
      if (Platform.environment['DUI_NATIVE_LIBRARY'] case final path?) path,
      ...additionalCandidates,
      ...defaultLibraryCandidates,
    ];
    final errors = <String>[];
    for (final candidate in candidates) {
      try {
        return NativeBindings._(DynamicLibrary.open(candidate), candidate);
      } catch (error) {
        errors.add('$candidate: $error');
      }
    }
    throw StateError(
      'Could not load dui_native. Set DUI_NATIVE_LIBRARY or pass libraryPath.\n'
      '${errors.join('\n')}',
    );
  }

  /// Opens the native library and looks for it inside the installed package.
  ///
  /// A package that is installed from pub.dev carries the prebuilt library in
  /// `native/bin/<platform>-<arch>/`, so the application finds it without
  /// building anything. The package directory is only known while the code
  /// runs from source: a compiled executable keeps no package configuration,
  /// and the library has to sit next to the executable there.
  static Future<NativeBindings> openAsync({String? libraryPath}) async {
    final directory = await packageDirectory();
    return open(
      libraryPath: libraryPath,
      additionalCandidates: directory == null
          ? const []
          : packageLibraryCandidates(directory),
    );
  }

  /// The directory of the installed package, or null when it is unknown.
  ///
  /// The lookup only works while the code runs from source. A compiled
  /// executable has no package configuration, so it returns null there.
  static Future<String?> packageDirectory() async {
    try {
      final resolved = await Isolate.resolvePackageUri(
        Uri.parse('package:$_packageName/dui.dart'),
      );
      if (resolved == null) return null;
      final library = File.fromUri(resolved).parent;
      if (library.path.endsWith('${Platform.pathSeparator}lib')) {
        return library.parent.path;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// The library candidates inside an installed package.
  static List<String> packageLibraryCandidates(String packageDirectory) {
    final folder =
        '$packageDirectory${Platform.pathSeparator}native'
        '${Platform.pathSeparator}bin${Platform.pathSeparator}$platformKey';
    if (Platform.isWindows) {
      return ['$folder${Platform.pathSeparator}dui_native.dll'];
    }
    if (Platform.isMacOS) {
      return ['$folder${Platform.pathSeparator}libdui_native.dylib'];
    }
    return ['$folder${Platform.pathSeparator}libdui_native.so'];
  }

  /// The name of this package, used to resolve its own location.
  static const _packageName = 'duix';

  /// The folder name of the current platform inside `native/bin`.
  static String get platformKey {
    final system = Platform.isWindows
        ? 'windows'
        : Platform.isMacOS
        ? 'macos'
        : 'linux';
    final architecture = switch (Abi.current()) {
      Abi.windowsArm64 ||
      Abi.macosArm64 ||
      Abi.linuxArm64 ||
      Abi.androidArm64 ||
      Abi.iosArm64 => 'arm64',
      _ => 'x64',
    };
    return '$system-$architecture';
  }

  static List<String> get defaultLibraryCandidates {
    final directory = _executableDirectory();
    if (Platform.isWindows) {
      return [
        if (directory != null) '$directory\\dui_native.dll',
        'dui_native.dll',
        'native/build/bin/dui_native.dll',
        'native/build/bin/Release/dui_native.dll',
      ];
    }
    if (Platform.isMacOS) {
      return [
        if (directory != null) '$directory/libdui_native.dylib',
        'libdui_native.dylib',
        'native/build/bin/libdui_native.dylib',
      ];
    }
    return [
      if (directory != null) '$directory/libdui_native.so',
      'libdui_native.so',
      'native/build/bin/libdui_native.so',
    ];
  }

  /// The directory of the running executable, where a packaged application
  /// keeps its native library.
  static String? _executableDirectory() {
    final executable = Platform.resolvedExecutable;
    if (executable.isEmpty) return null;
    final directory = File(executable).parent.path;
    return directory.isEmpty ? null : directory;
  }
}
