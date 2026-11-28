import 'dart:io';
import 'dart:typed_data';

/// The width and height of a PNG, from its header.
(int, int) pngSize(String path) {
  final header = ByteData.sublistView(File(path).readAsBytesSync(), 16, 24);
  return (header.getUint32(0), header.getUint32(4));
}
