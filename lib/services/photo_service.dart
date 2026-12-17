import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models.dart';

/// 사진은 앱 전용 폴더에만 저장한다. 휴대폰 사진첩이나 서버에는 올리지 않는다.
class PhotoService {
  PhotoService._(this._folder);

  final Directory _folder;

  static Future<PhotoService> open() async {
    final documents = await getApplicationDocumentsDirectory();
    final folder = Directory('${documents.path}/photos');
    await folder.create(recursive: true);
    return PhotoService._(folder);
  }

  /// iOS는 앱을 업데이트하면 폴더 경로가 바뀌므로 파일 이름만 저장해 둔다.
  File file(String name) => File('${_folder.path}/$name');

  /// 사진을 찍거나 골라서 저장하고 파일 이름을 돌려준다. 취소하면 null.
  Future<String?> pick(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    final name = '${newId()}.jpg';
    await picked.saveTo(file(name).path);
    return name;
  }

  /// 어느 기록에서도 쓰지 않는 사진을 지운다.
  Future<void> cleanUp(Set<String> used) async {
    await for (final entry in _folder.list()) {
      if (entry is File && !used.contains(entry.uri.pathSegments.last)) {
        await entry.delete();
      }
    }
  }
}
