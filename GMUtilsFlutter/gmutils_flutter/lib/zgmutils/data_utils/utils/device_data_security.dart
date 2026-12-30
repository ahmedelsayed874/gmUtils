//flutter_secure_storage: ^11.2.0
import 'package:encrypt/encrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'data_security.dart';

///Encrypts by a random key which is created on the device and kept in the
///Android Keystore / iOS Keychain (AES-GCM, new IV for every value).
class DeviceDataSecurity {
  static const _prefix = 'v2:';
  static const _keyName = 'DeviceDataSecurity.KEY';

  static const _secureStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      //not moved to other devices by backups
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  //static: all instances must share the same key
  static Future<Key>? _key;

  static Future<Key> get _deviceKey async {
    try {
      return await (_key ??= _loadOrCreateKey());
    } catch (_) {
      _key = null; //allow trying again
      rethrow;
    }
  }

  static Future<Key> _loadOrCreateKey() async {
    var saved = await _secureStorage.read(key: _keyName);
    if (saved != null) return Key.fromBase64(saved);

    var key = Key.fromSecureRandom(32);
    await _secureStorage.write(key: _keyName, value: key.base64);
    return key;
  }

  ///for unit tests only
  static void forgetCachedKey() => _key = null;

  //----------------------------------------------------------------------------

  ///true if the value was encrypted by the old fixed key ([DataSecurity])
  static bool isLegacy(String encryptedText) =>
      !encryptedText.startsWith(_prefix);

  Future<String> encrypt(String plainText) async {
    final aes = Encrypter(AES(await _deviceKey, mode: AESMode.gcm));
    final iv = IV.fromSecureRandom(12);
    return '$_prefix${iv.base64}:${aes.encrypt(plainText, iv: iv).base64}';
  }

  ///throws if the key was lost or the value was changed
  Future<String> decrypt(String encryptedText) async {
    if (isLegacy(encryptedText)) return DataSecurity().decrypt(encryptedText);

    final parts = encryptedText.substring(_prefix.length).split(':');
    final aes = Encrypter(AES(await _deviceKey, mode: AESMode.gcm));
    return aes.decrypt(
      Encrypted.fromBase64(parts[1]),
      iv: IV.fromBase64(parts[0]),
    );
  }
}
