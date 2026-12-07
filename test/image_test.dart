import 'dart:typed_data';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Image', () {
    test('the image asks for the size of the picture', () {
      final picture = _FakeImage(40, 30);
      final image = Image(source: DecodedImageSource(picture));
      final window = Window(width: 200, height: 100, content: image);

      window.updateLayout();

      expect(image.desiredSize, const Size(40, 30));
      expect(image.pictureSize, const Size(40, 30));
    });

    test('the picture keeps its size on a screen with a bigger scale', () {
      final picture = _FakeImage(40, 30);
      final image = Image(source: DecodedImageSource(picture));
      final window = Window(width: 200, height: 100, content: image);

      window.updateDevicePixelRatio(2);
      window.updateLayout();

      expect(image.pictureSize, const Size(20, 15));
      expect(image.desiredSize, const Size(20, 15));
    });

    test('the picture is not bigger than the free space', () {
      final picture = _FakeImage(400, 300);
      final image = Image(source: DecodedImageSource(picture));
      final window = Window(width: 200, height: 100, content: image);

      window.updateLayout();

      expect(image.desiredSize.width, lessThanOrEqualTo(200));
      expect(image.desiredSize.height, lessThanOrEqualTo(100));
    });

    test('the picture is stretched to the box', () async {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        fit: ImageFit.fill,
      );
      final window = Window(width: 200, height: 100, content: image);

      final command = await _drawImage(image, window);

      expect(command.rect, const Rect.fromLTWH(0, 0, 200, 100));
    });

    test('the picture keeps its proportions inside the box', () async {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        fit: ImageFit.contain,
      );
      final window = Window(width: 200, height: 100, content: image);

      final command = await _drawImage(image, window);

      expect(command.rect.height, 100);
      expect(command.rect.width, closeTo(133.333, 0.01));
      expect(command.rect.left, closeTo(33.333, 0.01));
      expect(command.rect.top, 0);
    });

    test('the picture covers the box and is cut off', () async {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        fit: ImageFit.cover,
      );
      final window = Window(width: 200, height: 100, content: image);
      final renderer = RecordingDrawingContext();

      await window.show();
      window.updateLayout();
      window.renderFrame(renderer);

      final command = renderer.commands.whereType<DrawImageCommand>().single;
      expect(command.rect.width, 200);
      expect(command.rect.height, 150);
      expect(command.rect.top, -25);
      final clips = renderer.commands.whereType<PushClipRectCommand>().toList();
      expect(clips, hasLength(1));
      expect(clips.single.rect, const Rect.fromLTWH(0, 0, 200, 100));
    });

    test('the picture keeps its own size', () async {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        fit: ImageFit.none,
      );
      final window = Window(width: 200, height: 100, content: image);

      final command = await _drawImage(image, window);

      expect(command.rect, const Rect.fromLTWH(80, 35, 40, 30));
    });

    test('a small picture is not made bigger', () async {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        fit: ImageFit.scaleDown,
      );
      final window = Window(width: 200, height: 100, content: image);

      final command = await _drawImage(image, window);

      expect(command.rect, const Rect.fromLTWH(80, 35, 40, 30));
    });

    test('the bytes of a PNG are decoded by the backend of the window', () {
      final picture = _FakeImage(40, 30);
      final factory = _FakeFactory(picture);
      final image = Image(
        source: PngImageSource(Uint8List.fromList([1, 2, 3])),
      );
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        content: image,
      );

      window.updateLayout();

      expect(factory.decodeCount, 1);
      expect((image.picture! as RasterPicture).image, same(picture));
      expect(image.desiredSize, const Size(40, 30));
    });

    test('the picture is decoded once for the same source', () {
      final factory = _FakeFactory(_FakeImage(40, 30));
      final source = PngImageSource(Uint8List.fromList([1, 2, 3]));
      final image = Image(source: source);
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        content: image,
      );

      window.updateLayout();
      window.updateLayout();

      expect(factory.decodeCount, 1);
    });

    test('the control releases the picture it decoded', () {
      final picture = _FakeImage(40, 30);
      final factory = _FakeFactory(picture);
      final image = Image(
        source: PngImageSource(Uint8List.fromList([1, 2, 3])),
      );
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        content: image,
      );
      window.updateLayout();

      image.source = PngImageSource(Uint8List.fromList([4, 5, 6]));

      expect(picture.isDisposed, isTrue);
    });

    test('the control keeps a picture that it does not own', () {
      final picture = _FakeImage(40, 30);
      final image = Image(source: DecodedImageSource(picture));
      final window = Window(width: 200, height: 100, content: image);
      window.updateLayout();

      image.dispose();

      expect(picture.isDisposed, isFalse);
    });

    test('the picture has a name in the semantics tree', () {
      final picture = _FakeImage(40, 30);
      final image = Image(
        source: DecodedImageSource(picture),
        name: 'Company logo',
      );

      final tree = SemanticsTree.fromElement(image);

      final node = tree.nodeFor(image);
      expect(node, isNotNull);
      expect(node!.role, SemanticsRole.image);
      expect(node.name, 'Company logo');
    });

    test('the window reads the file with the picture', () async {
      final picture = _FakeImage(40, 30);
      final factory = _FakeFactory(picture);
      final reader = _FakeReader(Uint8List.fromList([1, 2, 3]));
      final image = Image(source: FileImageSource('picture.png'));
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        fileReader: reader,
        content: image,
      );

      window.updateLayout();
      expect(image.picture, isNull, reason: 'the file is still being read');
      expect(image.isLoading, isTrue);

      await _pump();
      window.updateLayout();

      expect(reader.paths, ['picture.png']);
      expect(image.isLoading, isFalse);
      expect((image.picture! as RasterPicture).image, same(picture));
      expect(image.desiredSize, const Size(40, 30));
    });

    test('the file is read when the window gets a reader', () async {
      final picture = _FakeImage(40, 30);
      final reader = _FakeReader(Uint8List.fromList([1, 2, 3]));
      final image = Image(source: FileImageSource('picture.png'));
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: _FakeFactory(picture),
        content: image,
      );

      window.updateLayout();
      await _pump();
      expect(image.picture, isNull);
      expect(image.error, isNotNull, reason: 'the window cannot read files');

      window.fileReader = reader;
      window.updateLayout();
      await _pump();
      window.updateLayout();

      expect(reader.paths, ['picture.png']);
      expect((image.picture! as RasterPicture).image, same(picture));
    });

    test('the picture of a file is decoded once', () async {
      final factory = _FakeFactory(_FakeImage(40, 30));
      final reader = _FakeReader(Uint8List.fromList([1, 2, 3]));
      final image = Image(source: FileImageSource('picture.png'));
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        fileReader: reader,
        content: image,
      );

      window.updateLayout();
      await _pump();
      window.updateLayout();
      window.updateLayout();

      expect(factory.decodeCount, 1);
      expect(reader.paths, hasLength(1));
    });

    test('a file that cannot be read is reported', () async {
      final reader = _FakeReader(
        Uint8List(0),
        error: StateError('There is no such file.'),
      );
      final image = Image(source: FileImageSource('missing.png'));
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: _FakeFactory(_FakeImage(40, 30)),
        fileReader: reader,
        content: image,
      );

      window.updateLayout();
      await _pump();
      window.updateLayout();

      expect(image.picture, isNull);
      expect(image.error, isA<StateError>());
      expect(image.isLoading, isFalse);
    });

    test('a picture that cannot be decoded is reported', () {
      final factory = _FakeFactory(
        _FakeImage(40, 30),
        error: StateError('Not a PNG.'),
      );
      final image = Image(
        source: PngImageSource(Uint8List.fromList([1, 2, 3])),
      );
      final window = Window(
        width: 200,
        height: 100,
        imageFactory: factory,
        content: image,
      );

      window.updateLayout();

      expect(image.picture, isNull);
      expect(image.error, isA<StateError>());
    });
  });

  group('Icon', () {
    test('the icon stands in a square', () {
      final picture = _FakeImage(40, 30);
      final icon = Icon(source: DecodedImageSource(picture));
      final window = Window(width: 200, height: 100, content: icon);

      window.updateLayout();

      expect(icon.desiredSize, const Size(16, 16));
    });

    test('the size of the icon is a property', () {
      final picture = _FakeImage(40, 30);
      final icon = Icon(source: DecodedImageSource(picture), size: 24);
      final window = Window(width: 200, height: 100, content: icon);

      window.updateLayout();

      expect(icon.desiredSize, const Size(24, 24));
    });

    test('the icon keeps the proportions of the picture', () async {
      final picture = _FakeImage(40, 30);
      final icon = Icon(source: DecodedImageSource(picture), size: 32)
        ..horizontalAlignment = HorizontalAlignment.center
        ..verticalAlignment = VerticalAlignment.center;
      final window = Window(width: 200, height: 100, content: icon);

      final command = await _drawImage(icon, window);

      expect(command.rect.width, closeTo(32, 0.01));
      expect(command.rect.height, 24);
      expect(command.rect.left, closeTo(84, 0.01));
      expect(command.rect.top, closeTo(38, 0.01));
    });
  });
}

/// Draws the control in a frame and returns the command of the picture.
Future<DrawImageCommand> _drawImage(UIElement element, Window window) async {
  await window.show();
  window.updateLayout();
  final renderer = RecordingDrawingContext();
  window.renderFrame(renderer);
  expect(element, isNotNull);
  return renderer.commands.whereType<DrawImageCommand>().single;
}

/// Lets the pending futures of the test run.
Future<void> _pump() => Future<void>.delayed(Duration.zero);

/// A picture of a backend that is not involved in the test.
final class _FakeImage implements DrawableImage {
  _FakeImage(this.width, this.height);

  @override
  final double width;
  @override
  final double height;
  bool _isDisposed = false;

  @override
  bool get isDisposed => _isDisposed;

  @override
  void dispose() {
    _isDisposed = true;
  }
}

/// A factory that hands out the picture it was given.
final class _FakeFactory implements ImageFactory {
  _FakeFactory(this.image, {this.error});

  final DrawableImage image;
  final Object? error;
  int decodeCount = 0;

  @override
  DrawableImage decodePng(Uint8List bytes) {
    decodeCount++;
    final failure = error;
    if (failure != null) throw failure;
    return image;
  }
}

/// A reader that hands out the bytes it was given.
final class _FakeReader implements FileReader {
  _FakeReader(this.bytes, {this.error});

  final Uint8List bytes;
  final Object? error;
  final paths = <String>[];

  @override
  Future<Uint8List> read(String path) async {
    paths.add(path);
    final failure = error;
    if (failure != null) throw failure;
    return bytes;
  }
}
