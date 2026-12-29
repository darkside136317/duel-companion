import 'dart:io';

import 'package:http/http.dart' as http;

import 'files.dart';

/// Asks for the picture at [url], with status 304 when it is the same as it was
/// at [since].
Future<http.Response> getPicture(
  http.Client client,
  String url, {
  DateTime? since,
}) => client
    .get(
      Uri.parse(url),
      headers: {
        ...httpHeaders,
        if (since != null) 'If-Modified-Since': HttpDate.format(since),
      },
    )
    .timeout(const Duration(seconds: 30));

/// These pictures are ordinary files here, see `ImageStore`.
bool get allPicturesFit => true;
bool get picturesFull => false;
Future<int> picturesSize() async => 0;
Future<void> forgetPictures() async {}
