import 'dart:typed_data';

class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile({required this.name, required this.bytes});
}

abstract class PendingWindow {
  bool navigate(String url);
  void close();
}

String removeUrlQueryParam(String href, String name) {
  String strip(String part) {
    final q = part.indexOf('?');
    if (q < 0) return part;
    final params = part.substring(q + 1).split('&');
    final kept = params.where((p) {
      final eq = p.indexOf('=');
      final key = eq < 0 ? p : p.substring(0, eq);
      try {
        return Uri.decodeQueryComponent(key) != name;
      } catch (_) {
        return true;
      }
    }).toList();
    if (kept.length == params.length) return part;
    final base = part.substring(0, q);
    return kept.isEmpty ? base : '$base?${kept.join('&')}';
  }

  final hash = href.indexOf('#');
  if (hash < 0) return strip(href);
  return '${strip(href.substring(0, hash))}#${strip(href.substring(hash + 1))}';
}
