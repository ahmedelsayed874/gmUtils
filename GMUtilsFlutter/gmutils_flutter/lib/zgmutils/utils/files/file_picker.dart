import 'dart:io';
import 'dart:typed_data';

///file_picker: ^13.6.3
import 'package:file_picker/file_picker.dart' as file_picker;

///https://pub.dev/packages/file_picker
class FilePicker {
  Future<File?> pickFile({
    FileType? fileType,
    List<String>? allowedExtensions,
  }) async {
    final pickedFile = await file_picker.FilePicker.pickFile(
      type: allowedExtensions == null
          ? _convertFileType(fileType)
          : _convertFileType(FileType.custom),
      allowedExtensions: allowedExtensions,
    );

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
    //v13+: pickFiles() always allows multiple selection, returns [] on cancel
    final pickedFiles = await file_picker.FilePicker.pickFiles(
      type: allowedExtensions == null
          ? _convertFileType(fileType)
          : _convertFileType(FileType.custom),
      allowedExtensions: allowedExtensions,
    );

    return pickedFiles
        .where((file) => file.path != null)
        .map((file) => File(file.path!))
        .toList();
  }

  Future<Uri?> openSaveDialog({
    String? pickerTitle,
    required String fileName,
    required Uint8List? bytes,
  }) async {
    //v13+: saveFile() returns the saved file's Uri directly
    return await file_picker.FilePicker.saveFile(
      dialogTitle: pickerTitle,
      fileName: fileName,
      bytes: bytes ?? Uint8List(0),
    );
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
