import 'dart:io';
import 'dart:typed_data';

///file_picker: ^11.0.2
import 'package:file_picker/file_picker.dart' as file_picker;

///https://pub.dev/packages/file_picker
class FilePicker {
  Future<File?> pickFile({
    FileType? fileType,
    List<String>? allowedExtensions,
  }) async {
    final result = await file_picker.FilePicker.pickFiles(
      type: allowedExtensions == null
          ? _convertFileType(fileType)
          : _convertFileType(FileType.custom),
      allowedExtensions: allowedExtensions,
    );

    final pickedFile = result?.files.firstOrNull;

    if (pickedFile?.path != null) {
      File file = File(pickedFile!.path!);

      //Uint8List fileBytes = result.files.first.bytes;
      //   String fileName = result.files.first.name;

      //print(file.name);
      //   print(file.bytes);
      //   print(file.size);
      //   print(file.extension);
      //   print(file.path);
      return file;
    }
    //
    else {
      return null;
    }
  }

  Future<List<File>> pickFiles({
    FileType? fileType,
    List<String>? allowedExtensions,
  }) async {
    final result =
        await file_picker.FilePicker.pickFiles(
          allowMultiple: true,
          type: allowedExtensions == null
              ? _convertFileType(fileType)
              : _convertFileType(FileType.custom),
          allowedExtensions: allowedExtensions,
        );

    final pickedFiles = result?.files;

    if (pickedFiles?.isNotEmpty == true) {
      List<File> files = pickedFiles!.map((file) => File(file.path!)).toList();
      return files;
    } else {
      return [];
    }
  }

  Future<Uri?> openSaveDialog({
    String? pickerTitle,
    required String fileName,
    required Uint8List? bytes,
  }) async {
    //Uri? outputFile = await file_picker.FilePicker.saveFile(
    final result = await file_picker.FilePicker.saveFile(
      dialogTitle: pickerTitle,
      fileName: fileName,
      bytes: bytes ?? Uint8List(0),
    );

    return result == null ? null : Uri.parse(result);
  }

  file_picker.FileType _convertFileType(FileType? fileType) {
    if (fileType == FileType.media) return file_picker.FileType.media;
    if (fileType == FileType.image) return file_picker.FileType.image;
    if (fileType == FileType.video) return file_picker.FileType.video;
    if (fileType == FileType.audio) return file_picker.FileType.audio;
    if (fileType == FileType.custom) return file_picker.FileType.custom;

    return file_picker.FileType.any;
  }
}

enum FileType { any, media, image, video, audio, custom }
