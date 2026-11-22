import 'dart:typed_data';
import '../helpers/constants.dart';
import '../helpers/locator.dart';
import '../services/http_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Use Flutter's image decoder consistently on web and mobile. In-memory
/// image caching is provided by Flutter, without the legacy web codec loader.
class AppNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width, height;
  final BoxFit? fit;
  final Widget Function(BuildContext, String)? placeholder;
  final Widget Function(BuildContext, String, Object)? errorWidget;
  const AppNetworkImage(
      {super.key,
      required this.imageUrl,
      this.width,
      this.height,
      this.fit,
      this.placeholder,
      this.errorWidget});

  @override
  Widget build(BuildContext context) {
    Widget failure(Object error) =>
        errorWidget?.call(context, imageUrl, error) ??
        const Center(child: Icon(Icons.pets));
    String targetUrl = imageUrl.trim();
    if (targetUrl.isEmpty) {
      return SizedBox(
          width: width,
          height: height,
          child: failure(StateError('No image provided')));
    }
    if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
      targetUrl = '$server_url/${targetUrl.replaceFirst(RegExp(r"^/"), "")}';
    }
    final uri = Uri.tryParse(targetUrl);
    if (uri?.queryParameters.containsKey('signature') == true) {
      return _PrivatePhoto(
          url: targetUrl,
          width: width,
          height: height,
          fit: fit,
          failure: failure,
          placeholder: placeholder?.call(context, targetUrl));
    }
    return Image.network(
      targetUrl,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stack) => failure(error),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : SizedBox(
              width: width,
              height: height,
              child: placeholder?.call(context, targetUrl) ??
                  const Center(
                    child: CupertinoActivityIndicator(
                      radius: 12,
                      color: Color(0xFF3E2723),
                    ),
                  )),
    );
  }
}

class _PrivatePhoto extends StatefulWidget {
  final String url;
  final double? width, height;
  final BoxFit? fit;
  final Widget Function(Object) failure;
  final Widget? placeholder;
  const _PrivatePhoto(
      {required this.url,
      this.width,
      this.height,
      this.fit,
      required this.failure,
      this.placeholder});
  @override
  State<_PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<_PrivatePhoto> {
  late Future<Uint8List> bytes;
  Future<Uint8List> load() async {
    final uri = Uri.parse(widget.url);
    final response = await locator<HttpService>()
        .getData('${uri.path.replaceFirst(RegExp(r"^/"), "")}?${uri.query}');
    if (response.statusCode != 200) {
      throw StateError(
          'This document is private or the link expired. Refresh your own verification page.');
    }
    return response.bodyBytes;
  }

  @override
  void initState() {
    super.initState();
    bytes = load();
  }

  @override
  void didUpdateWidget(covariant _PrivatePhoto old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) bytes = load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
      future: bytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) return widget.failure(snapshot.error!);
        if (!snapshot.hasData) {
          return SizedBox(
              width: widget.width,
              height: widget.height,
              child: widget.placeholder ??
                  const Center(
                    child: CupertinoActivityIndicator(
                      radius: 12,
                      color: Color(0xFF3E2723),
                    ),
                  ));
        }
        return Image.memory(snapshot.data!,
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            errorBuilder: (_, error, __) => widget.failure(error));
      });
}
