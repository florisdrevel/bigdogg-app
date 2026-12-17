import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:js_interop';
import 'dart:typed_data';
import 'web_io_types.dart';
export 'web_io_types.dart';

String getUserAgent() => html.window.navigator.userAgent;

/// True when the page is already running installed (Added to Home Screen /
/// launched as a standalone PWA) rather than inside a normal browser tab.
bool isStandaloneWebApp() =>
    html.window.matchMedia('(display-mode: standalone)').matches;

/// Trigger a browser download of in-memory bytes (e.g. a PDF fetched from
/// the backend). Web-only; the native stub is a no-op.
void downloadBytes(String filename, Uint8List bytes,
    {String mimeType = 'application/octet-stream'}) {
  final blob = html.Blob(<Uint8List>[bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', filename)
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}

/// Web: open the PDF in a new browser tab for viewing. (On web, callers
/// normally hand off to launchUrl before reaching this; kept for parity.)
Future<void> openPdfFile(String filename, Uint8List bytes) async {
  final blob = html.Blob(<Uint8List>[bytes], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
}

@JS('open')
external _JSWindow? _windowOpen(String url, String target);

@JS('location')
external _JSLocation get _location;

@JS('history')
external _JSHistory get _history;

extension type _JSWindow._(JSObject _) implements JSObject {
  external set opener(JSAny? value);
  external _JSLocation get location;
  external void close();
}

extension type _JSLocation._(JSObject _) implements JSObject {
  external String get href;
  external set href(String value);
}

extension type _JSHistory._(JSObject _) implements JSObject {
  external JSAny? get state;
  external void replaceState(JSAny? data, String unused, String url);
}

class _WebPendingWindow implements PendingWindow {
  final _JSWindow _window;
  _WebPendingWindow(this._window);

  @override
  bool navigate(String url) {
    try {
      _window.location.href = url;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void close() {
    try {
      _window.close();
    } catch (_) {}
  }
}

/// Opens an empty tab synchronously, while the click's user activation is
/// still valid, so it can be pointed at a URL that needs an async lookup
/// first without being caught by the popup blocker. Null when blocked.
PendingWindow? openPendingWindow() {
  try {
    final win = _windowOpen('', '_blank');
    if (win == null) return null;
    try {
      win.opener = null;
    } catch (_) {}
    return _WebPendingWindow(win);
  } catch (_) {
    return null;
  }
}

void stripUrlQueryParam(String name) {
  try {
    final href = _location.href;
    final cleaned = removeUrlQueryParam(href, name);
    if (cleaned == href) return;
    _history.replaceState(_history.state, '', cleaned);
  } catch (_) {}
}

Future<List<PickedFile>?> pickFiles({
  bool camera = false,
  String accept = '*/*',
  bool multiple = false,
}) async {
  final completer = Completer<List<PickedFile>?>();
  final input = html.FileUploadInputElement();
  input.accept = accept;
  if (camera) input.setAttribute('capture', 'environment');
  input.multiple = multiple;
  input.click();
  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      completer.complete(null);
      return;
    }
    final result = <PickedFile>[];
    for (final file in files) {
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      await reader.onLoad.first;
      result.add(PickedFile(
        name: file.name,
        bytes: Uint8List.fromList(reader.result as List<int>),
      ));
    }
    completer.complete(result);
  });
  return completer.future;
}
