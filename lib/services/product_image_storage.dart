import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// ImagePicker may return a temporary path. Copy to a stable app folder
/// before writing its path to SQLite so the photo survives app restarts.
class ProductImageStorage {
  final String ownerKey;

  ProductImageStorage({this.ownerKey = 'anonymous'});

  String get _ownerFolder => base64Url
      .encode(utf8.encode(ownerKey.trim().toLowerCase()))
      .replaceAll('=', '');

  Future<String> keep(String path) async {
    if (path.isEmpty) return '';
    if (path.startsWith('https://') || path.startsWith('http://')) return path;
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory(
      '${docs.path}${Platform.pathSeparator}product_photos${Platform.pathSeparator}$_ownerFolder',
    );
    await folder.create(recursive: true);
    final prefix = '${folder.path}${Platform.pathSeparator}';
    if (path.startsWith(prefix)) {
      return path;
    }
    final original = File(path);
    if (!await original.exists()) {
      throw FileSystemException('Selected image is missing', path);
    }
    final extension = path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
    final destination =
        '$prefix${DateTime.now().microsecondsSinceEpoch}.$extension';
    await original.copy(destination);
    return destination;
  }

  Future<void> removeIfManaged(String path) async {
    if (path.isEmpty) return;
    final docs = await getApplicationDocumentsDirectory();
    final folder =
        '${docs.path}${Platform.pathSeparator}product_photos${Platform.pathSeparator}$_ownerFolder${Platform.pathSeparator}';
    if (!path.startsWith(folder)) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
