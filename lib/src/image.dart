import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'colors.dart';
import 'control_template.dart';
import 'drawable_image.dart';
import 'drawing.dart';
import 'file_reader.dart';
import 'geometry.dart';
import 'icon_theme.dart';
import 'picture.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'svg.dart';
import 'templated_control.dart';

/// Where the picture of an [Image] control comes from.
///
/// A source is either a picture that is already decoded or the bytes of a PNG
/// that the backend of the window decodes when the control needs the picture.
sealed class ImageSource {
  const ImageSource();
}

/// A picture that is already decoded.
///
/// The control draws the picture as it is and never releases it: the owner of
/// the picture keeps it.
final class DecodedImageSource extends ImageSource {
  const DecodedImageSource(this.image);

  /// The picture of the source.
  final DrawableImage image;
}

/// The bytes of a PNG picture.
///
/// The backend of the window decodes the bytes the first time the control
/// needs the picture. The control releases the decoded picture when the
/// source changes or when the control is disposed.
final class PngImageSource extends ImageSource {
  const PngImageSource(this.bytes);

  /// The bytes of the PNG file.
  final Uint8List bytes;
}

/// A picture that comes from a file on disk.
///
/// The window reads the file, so the control shows nothing until the file is
/// read. The control reads the file again when the window gets a reader that
/// can read files.
final class FileImageSource extends ImageSource {
  const FileImageSource(this.path);

  /// The path of the file with the picture.
  final String path;
}

/// The markup of an SVG picture.
///
/// The toolkit parses the markup and draws the shapes itself, so the picture
/// keeps its sharpness at every size. A file with a picture can hold SVG too:
/// the control looks at the contents of the file.
final class SvgImageSource extends ImageSource {
  const SvgImageSource(this.markup);

  /// The markup of the picture.
  final String markup;
}

/// How a picture fills the box of the control.
enum ImageFit {
  /// The picture keeps its own size and stands in the middle of the box.
  none,

  /// The picture is scaled to fit into the box and keeps its proportions.
  /// The free space stays around the picture.
  contain,

  /// The picture is scaled to cover the box and keeps its proportions. The
  /// parts that stick out are cut off.
  cover,

  /// The picture is stretched to the whole box, so the proportions are lost.
  fill,

  /// The picture is scaled to fit into the box, but it never becomes bigger
  /// than its own size.
  scaleDown,
}

/// A control that shows a picture.
///
/// The picture comes from a source: either a picture that is already decoded
/// or the bytes of a PNG that the backend of the window decodes. The control
/// asks for the size of the picture and draws it in its box, so [fit] decides
/// how the picture fills the box.
///
/// The template owns the look of the control: it draws the picture in its own
/// way and reacts to the source and to the fit of the control.
class Image extends TemplatedControl {
  Image({
    ImageSource? source,
    ImageFit fit = ImageFit.contain,
    double opacity = 1,
    String name = '',
  }) : super(templateProperty: templateProperty) {
    setValue(sourceProperty, source);
    setValue(fitProperty, fit);
    setValue(opacityProperty, opacity);
    setValue(nameProperty, name);
  }

  static const templateProperty = DuiProperty<Image, ControlTemplate<Image>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The source of the picture of the control.
  static const sourceProperty = DuiProperty<Image, ImageSource?>(
    name: 'source',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The way the picture fills the box of the control.
  static const fitProperty = DuiProperty<Image, ImageFit>(
    name: 'fit',
    defaultValue: ImageFit.contain,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The transparency of the picture.
  static const opacityProperty = DuiProperty<Image, double>(
    name: 'opacity',
    defaultValue: 1,
    affectsPaint: true,
  );

  /// The accessible name of the picture.
  static const nameProperty = DuiProperty<Image, String>(
    name: 'name',
    defaultValue: '',
    affectsPaint: true,
  );

  /// The source of the picture of the control.
  ImageSource? get source => getValue(sourceProperty);
  set source(ImageSource? value) => setValue(sourceProperty, value);

  /// The way the picture fills the box of the control.
  ImageFit get fit => getValue(fitProperty);
  set fit(ImageFit value) => setValue(fitProperty, value);

  /// The transparency of the picture.
  double get opacity => getValue(opacityProperty);
  set opacity(double value) => setValue(opacityProperty, value);

  /// The accessible name of the picture.
  String get name => getValue(nameProperty);
  set name(String value) => setValue(nameProperty, value);

  DrawableImage? _decodedPicture;
  Object? _decodedSource;
  ImageFactory? _decodedFactory;
  SvgPicture? _vectorPicture;
  Object? _vectorSource;
  String? _vectorMarkup;
  Color? _vectorColor;

  FileImageSource? _fileSource;
  Uint8List? _fileBytes;
  FileReader? _fileReader;
  bool _isLoadingFile = false;
  Object? _error;

  /// The picture the control shows, if it has one.
  ///
  /// The bytes of a PNG are decoded by the backend of the window and the
  /// markup of an SVG is parsed by the toolkit, so both kinds of picture come
  /// to the control the same way.
  ///
  /// A subclass can answer with another picture: the icon of the theme does.
  Picture? get picture => _resolvePicture();

  /// The error of the last attempt to get the picture, if it failed.
  ///
  /// A file that cannot be read, a picture that cannot be decoded and
  /// markup that cannot be parsed end up here, and the control draws nothing.
  Object? get error => _error;

  /// Whether the control waits for a file with the picture.
  bool get isLoading => _isLoadingFile;

  /// The size of the picture in logical units.
  ///
  /// The size of the picture in pixels is divided by the display scale of the
  /// window, so the picture keeps its size on every screen.
  Size get pictureSize {
    final picture = this.picture;
    if (picture == null) return Size.zero;
    return picture.naturalSize(window?.displayScale ?? 1);
  }

  /// The rectangle where the picture is drawn.
  ///
  /// The rectangle is empty when the control has no picture.
  Rect get pictureRect {
    final picture = this.picture;
    if (picture == null) return Rect.zero;
    final box = Rect.fromLTWH(
      bounds.left,
      bounds.top,
      bounds.width,
      bounds.height,
    );
    return _pictureRect(pictureSize, box);
  }

  /// The template of the control.
  ///
  /// The template owns the look of the control: it draws the picture and
  /// reacts to the source and to the fit of the control.
  @override
  ControlTemplate<Image>? get template =>
      super.template as ControlTemplate<Image>?;

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.image;

  @override
  String get semanticsName => name;

  @override
  Size measureContentCore(Size availableSize) {
    final picture = this.picture;
    if (picture == null) return Size.zero;
    return _fitInside(pictureSize, availableSize);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final picture = this.picture;
    if (picture == null) return;
    final rect = pictureRect;
    if (rect.width <= 0 || rect.height <= 0) return;
    final box = Rect.fromLTWH(
      bounds.left,
      bounds.top,
      bounds.width,
      bounds.height,
    );
    // A picture that is bigger than the box is cut off at the edges of the
    // box, so the control never draws outside of itself.
    final isClipped =
        rect.left < box.left ||
        rect.top < box.top ||
        rect.right > box.right ||
        rect.bottom > box.bottom;
    if (isClipped) context.pushClipRect(box);
    picture.draw(context, rect, Paint(Colors.black, opacity: opacity));
    if (isClipped) context.popClip();
  }

  @override
  void onMounted() {
    _startFileLoad();
    invalidateMeasure();
  }

  @override
  void onUnmounted() {
    _releasePicture();
    invalidateMeasure();
  }

  @override
  void onDisposed() => _releasePicture();

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (identical(property, sourceProperty)) {
      _releasePicture();
      _error = null;
      _startFileLoad();
      invalidateMeasure();
    }
  }

  Picture? _resolvePicture() {
    final source = this.source;
    if (source == null) {
      _releasePicture();
      return null;
    }
    switch (source) {
      case DecodedImageSource(:final image):
        _releasePicture();
        if (image.isDisposed) return null;
        return RasterPicture(image);
      case PngImageSource(:final bytes):
        return _decode(source, bytes);
      case FileImageSource():
        // The window may have got a reader since the last time, so the load
        // is checked before the bytes are used.
        _startFileLoad();
        final bytes = _fileBytes;
        if (bytes == null) return null;
        return _pictureFromBytes(source, bytes);
      case SvgImageSource(:final markup):
        return _vectorPictureFor(source, markup);
    }
  }

  /// The picture of the bytes, whether they hold a PNG or the markup of an
  /// SVG.
  Picture? _pictureFromBytes(Object source, Uint8List bytes) {
    if (_isMarkup(bytes)) {
      return _vectorPictureFor(
        source,
        utf8.decode(bytes, allowMalformed: true),
      );
    }
    return _decode(source, bytes);
  }

  /// Whether the bytes hold the markup of a picture.
  bool _isMarkup(Uint8List bytes) {
    for (final byte in bytes) {
      if (byte == 0x3C) return true;
      if (byte == 0xEF || byte == 0xBB || byte == 0xBF) continue;
      if (byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D) {
        continue;
      }
      return false;
    }
    return false;
  }

  Picture? _decode(Object source, Uint8List bytes) {
    final factory = window?.imageFactory;
    if (identical(_decodedSource, source) &&
        identical(_decodedFactory, factory)) {
      final picture = _decodedPicture;
      if (picture == null || !picture.isDisposed) {
        return picture == null ? null : RasterPicture(picture);
      }
    }
    _releasePicture();
    _decodedSource = source;
    _decodedFactory = factory;
    if (factory == null) return null;
    try {
      final picture = factory.decodePng(bytes);
      _decodedPicture = picture;
      return RasterPicture(picture);
    } catch (error) {
      _error = error;
      return null;
    }
  }

  /// The picture of the markup, parsed by the toolkit.
  ///
  /// The [color] is the color of `currentColor`, so the same markup gives a
  /// picture of any color.
  Picture? _vectorPictureFor(Object source, String markup, {Color? color}) {
    if (_vectorSource == source &&
        _vectorMarkup == markup &&
        _vectorColor == color) {
      return _vectorPicture;
    }
    _releaseVectorPicture();
    _vectorSource = source;
    _vectorMarkup = markup;
    _vectorColor = color;
    try {
      final picture = parseSvg(markup, color: color);
      _vectorPicture = picture;
      return picture;
    } catch (error) {
      _error = error;
      return null;
    }
  }

  /// Starts the load of a file with the picture, if the source is a file.
  ///
  /// The file is read again when the window gets another reader, so a window
  /// that gets its reader after the control was mounted still gets the
  /// picture.
  void _startFileLoad() {
    final source = this.source;
    if (source is! FileImageSource) {
      _fileSource = null;
      _fileBytes = null;
      _fileReader = null;
      _isLoadingFile = false;
      return;
    }
    final reader = window?.fileReader;
    if (identical(_fileSource, source) && identical(_fileReader, reader)) {
      return;
    }
    _fileSource = source;
    _fileBytes = null;
    _fileReader = reader;
    _isLoadingFile = true;
    _error = null;
    _releasePicture();
    if (reader == null) {
      _isLoadingFile = false;
      _error = StateError('The window cannot read files.');
      return;
    }
    _readFile(source, reader);
  }

  Future<void> _readFile(FileImageSource source, FileReader reader) async {
    try {
      final bytes = await reader.read(source.path);
      if (!identical(_fileSource, source)) return;
      _fileBytes = bytes;
    } catch (error) {
      if (!identical(_fileSource, source)) return;
      _error = error;
    } finally {
      if (identical(_fileSource, source)) {
        _isLoadingFile = false;
        invalidateMeasure();
      }
    }
  }

  void _releasePicture() {
    final picture = _decodedPicture;
    if (picture != null) picture.dispose();
    _decodedPicture = null;
    _decodedSource = null;
    _decodedFactory = null;
    _releaseVectorPicture();
  }

  void _releaseVectorPicture() {
    _vectorPicture = null;
    _vectorSource = null;
    _vectorMarkup = null;
    _vectorColor = null;
  }

  Rect _pictureRect(Size natural, Rect box) {
    if (natural.width <= 0 || natural.height <= 0) return Rect.zero;
    switch (fit) {
      case ImageFit.fill:
        return box;
      case ImageFit.none:
        return _centered(natural, box);
      case ImageFit.contain:
        return _centered(_scaledToFit(natural, box.size), box);
      case ImageFit.cover:
        return _centered(_scaledToCover(natural, box.size), box);
      case ImageFit.scaleDown:
        return _centered(_scaledDown(natural, box.size), box);
    }
  }

  /// The size of the picture scaled to fit into the box.
  Size _scaledToFit(Size natural, Size box) {
    final scale = math.min(
      box.width / natural.width,
      box.height / natural.height,
    );
    return Size(natural.width * scale, natural.height * scale);
  }

  /// The size of the picture scaled to cover the box.
  Size _scaledToCover(Size natural, Size box) {
    final scale = math.max(
      box.width / natural.width,
      box.height / natural.height,
    );
    return Size(natural.width * scale, natural.height * scale);
  }

  /// The size of the picture scaled to fit into the box, but not bigger than
  /// the picture itself.
  Size _scaledDown(Size natural, Size box) {
    final scale = math.min(1.0, _fitScale(natural, box));
    return Size(natural.width * scale, natural.height * scale);
  }

  /// The size the picture asks for, but not bigger than the free space.
  Size _fitInside(Size natural, Size available) {
    if (natural.width <= 0 || natural.height <= 0) return Size.zero;
    if (!available.width.isFinite || !available.height.isFinite) return natural;
    final scale = _fitScale(natural, available);
    if (scale >= 1) return natural;
    return Size(natural.width * scale, natural.height * scale);
  }

  double _fitScale(Size natural, Size box) =>
      math.min(box.width / natural.width, box.height / natural.height);

  Rect _centered(Size size, Rect box) => Rect.fromLTWH(
    box.left + (box.width - size.width) / 2,
    box.top + (box.height - size.height) / 2,
    size.width,
    size.height,
  );
}

/// A small picture of the theme of the icons.
///
/// The icon is named: the program gives the name of the icon, and the theme of
/// the window gives the picture of it. The icon stands in a square of [size]
/// and keeps the proportions of the picture.
///
/// The icon takes the color of the control that holds it, so a theme paints the
/// icons of its controls the way it paints their text. The weight of the icon
/// tells which picture of the theme to take: a set of icons can hold the same
/// icon in several weights.
///
/// An icon with a [source] shows that picture instead of the icon of the theme,
/// so a control can show a picture of its own in the place of an icon.
final class Icon extends Image {
  Icon({
    String iconName = '',
    IconWeight weight = IconWeight.regular,
    super.source,
    double size = defaultSize,
    StateValue<Color>? color,
    super.opacity = 1,
    super.name = '',
  }) : super(fit: ImageFit.contain) {
    setValue(iconNameProperty, iconName);
    setValue(weightProperty, weight);
    setValue(sizeProperty, size);
    if (color != null) setValue(colorProperty, color);
  }

  /// The size of an icon.
  static const double defaultSize = 16;

  /// The name of the icon in the theme of the icons.
  ///
  /// The name is empty when the icon has no name, and then the icon shows the
  /// picture of its source, if it has one.
  static const iconNameProperty = DuiProperty<Icon, String>(
    name: 'iconName',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The weight of the icon.
  ///
  /// The theme gives the picture of the weight, and the usual weight of the
  /// icon, when it has no picture of the weight that was asked for.
  static const weightProperty = DuiProperty<Icon, IconWeight>(
    name: 'weight',
    defaultValue: IconWeight.regular,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the icon.
  ///
  /// The value holds the color in every state of the control, so a theme can
  /// tell how the icon looks under the pointer and under a pressed pointer.
  static const colorProperty = DuiProperty<Icon, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The color of an icon that rests.
  static const defaultColor = StateValue.constant(Color(0xFF000000));

  /// The size of the icon.
  static const sizeProperty = DuiProperty<Icon, double>(
    name: 'size',
    defaultValue: defaultSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The name of the icon in the theme of the icons.
  String get iconName => getValue(iconNameProperty);
  set iconName(String value) => setValue(iconNameProperty, value);

  /// The weight of the icon.
  IconWeight get weight => getValue(weightProperty);
  set weight(IconWeight value) => setValue(weightProperty, value);

  /// The color of the icon.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the icon that fits the state of the control right now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF000000);

  /// The size of the icon.
  double get size => getValue(sizeProperty);
  set size(double value) => setValue(sizeProperty, value);

  /// The picture of the icon of the theme, if the theme has it.
  ///
  /// The icon of the theme wins over the picture of the source, and the source
  /// shows itself when the theme has no icon of that name.
  @override
  Picture? get picture {
    final markup = _themeMarkup();
    if (markup == null) return super.picture;
    return _vectorPictureFor(
      _ThemeIconKey(window, iconName, weight),
      markup,
      color: resolvedColor,
    );
  }

  /// The markup of the icon of the theme, if the theme has it.
  String? _themeMarkup() {
    final name = iconName;
    if (name.isEmpty) return null;
    return window?.iconMarkup(name, weight: weight);
  }

  @override
  Size measureContentCore(Size availableSize) {
    var side = size;
    if (availableSize.width.isFinite && availableSize.width < side) {
      side = availableSize.width;
    }
    if (availableSize.height.isFinite && availableSize.height < side) {
      side = availableSize.height;
    }
    return Size(side < 0 ? 0 : side, side < 0 ? 0 : side);
  }
}

/// The key of the picture of an icon of the theme.
///
/// The key holds the window of the icon, so the picture of the icon is parsed
/// again when the window changes its theme.
final class _ThemeIconKey {
  const _ThemeIconKey(this.window, this.name, this.weight);

  final Object? window;
  final String name;
  final IconWeight weight;

  @override
  bool operator ==(Object other) =>
      other is _ThemeIconKey &&
      identical(other.window, window) &&
      other.name == name &&
      other.weight == weight;

  @override
  int get hashCode => Object.hash(identityHashCode(window), name, weight);
}
