// Browser object URLs make the download attribute work across API origins.
// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

bool get supported => true;
Future<String?> savePhoto(Uint8List bytes, String filename, String mime) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], mime));
  try {
    final anchor = html.AnchorElement(href: url)..download = filename;
    anchor.style.display = 'none';
    html.document.body!.append(anchor);
    anchor.click();
    anchor.remove();
  } finally {
    // Give the browser time to take ownership of the download before revoking.
    Timer(const Duration(seconds: 30), () => html.Url.revokeObjectUrl(url));
  }
  return null;
}
