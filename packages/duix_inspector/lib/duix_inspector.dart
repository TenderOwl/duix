/// The inspector of a duix window.
///
/// The package shows the tree of the elements of a window in a window of its
/// own, marks the chosen element in the window of the program and lets a
/// person choose an element with the pointer.
///
/// ```dart
/// import 'package:duix/dui.dart';
/// import 'package:duix/native.dart';
/// import 'package:duix_inspector/duix_inspector.dart';
///
/// Future<void> main() async {
///   final host = await SdlSkiaHost.initialize();
///   final application = Application(host: host);
///   final window = Window(title: 'Program', content: Label(text: 'Hello'));
///   // The hotkey F12 opens the inspector.
///   Inspector(target: window, application: application);
///   await application.run(window);
/// }
/// ```
library;

export 'src/element_highlight.dart';
export 'src/element_property.dart';
export 'src/element_tree.dart';
export 'src/inspector.dart';
export 'src/mirrored_property.dart';
export 'src/property_panel.dart';
