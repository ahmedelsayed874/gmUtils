//shared_preferences: ^2.0.7
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart' as shared_pref;

import '../../utils/date_op2.dart';
import '../../gm_main.dart';
import '../../utils/logs.dart';
import '../utils/device_data_security.dart';
import '../utils/mappable.dart';

abstract class IAccount {
  get account_id;

  get token_;
}

abstract class IAccountStorage<Account extends IAccount> {
  Mappable<Account> accountMapper;

  IAccountStorage(this.accountMapper);

  Future<bool> saveAccount(
    Account account,
    String username,
    String password,
  );

  ///keeps the account in memory only, until the second factor (OTP) is verified
  void holdPendingAccount(Account account, String username, String password);

  ///saves the account which was held by [holdPendingAccount]
  Future<bool> confirmPendingAccount(Account account);

  Future<bool> saveUserNameAndPassword(String username, String newPassword);

  Future<bool> updatePassword(String newPassword);

  Future<bool> updateAccount(Account account);

  Future<Account?> get account;

  Account? get cachedAccount;

  Future<String?> getUserName();

  Future<String?> getPassword();

  Future<String?> getLastSaveTime();

  Future<bool> clear();
}

class AccountStorage<Account extends IAccount>
    extends IAccountStorage<Account> {
  static const KEY_ACCOUNT = "AccountStorage.ACCOUNT";
  static const KEY_USER_NAME = "AccountStorage.USER_NAME";
  static const KEY_PASSWORD = "AccountStorage.PASSWORD";
  static const KEY_LAST_SAVE_TIME = "AccountStorage.LAST_SAVE_TIME";

  shared_pref.SharedPreferences? __prefs;
  static IAccount? cached_account;
  static String? cached_username;

  //static: every data source instance creates its own AccountStorage
  static String? _pendingUsername;
  static String? _pendingPassword;

  AccountStorage(super.accountMapper);

  Future<shared_pref.SharedPreferences> get _prefs async {
    __prefs ??= await shared_pref.SharedPreferences.getInstance();
    return __prefs!;
  }

  //----------------------------------------------------------------------------

  @override
  Future<bool> saveAccount(
    Account account,
    String username,
    String password,
  ) async {
    var pref = await _prefs;

    _clearPending();
    cached_account = account;
    cached_username = username;

    var accountJson = jsonEncode(accountMapper.toMap(account));

    var b1 = await _write(KEY_ACCOUNT, accountJson);
    var b2 = await saveUserNameAndPassword(username, password);

    await pref.setString(
      KEY_LAST_SAVE_TIME,
      DateOp2.fromDateTime(DateTime.now()).formatForDatabase(
        dateOnly: false,
      ),
    );

    AccountStorage.callObservers(account);

    return b1 && b2;
  }

  @override
  void holdPendingAccount(Account account, String username, String password) {
    cached_account = account;
    _pendingUsername = username;
    _pendingPassword = password;
  }

  @override
  Future<bool> confirmPendingAccount(Account account) async {
    final username = _pendingUsername;
    final password = _pendingPassword;
    if (username == null || password == null) return updateAccount(account);
    return saveAccount(account, username, password);
  }

  static void _clearPending() {
    _pendingUsername = null;
    _pendingPassword = null;
  }

  @override
  Future<bool> saveUserNameAndPassword(
    String username,
    String password,
  ) async {
    cached_username = username;

    var b2 = await _write(KEY_USER_NAME, username);
    var b3 = await updatePassword(password);

    return b2 && b3;
  }

  @override
  Future<bool> updatePassword(String newPassword) async {
    return _write(KEY_PASSWORD, newPassword);
  }

  @override
  Future<bool> updateAccount(Account account) async {
    String? un = await getUserName();
    String? pw = await getPassword();
    if (un != null && pw != null) {
      return await saveAccount(account, un, pw);
    }
    return false;
  }

  //----------------------------------------------------------------------------

  @override
  Future<Account?> get account async {
    if (cached_account == null) {
      var accountJson = await _read(KEY_ACCOUNT);
      if (accountJson != null) {
        var map = jsonDecode(accountJson);
        try {
          cached_account = accountMapper.fromMap(map);
        } catch (e) {
          Logs.print(() =>
              'AccountStorage.get account ---> Exception $e ----> at parsing account data');
        }
      }
    }
    return cached_account as Account?;
  }

  @override
  Account? get cachedAccount => AccountStorage.cached_account as Account?;

  //----------------------------------------------------------------------------

  @override
  Future<String?> getUserName() async {
    var un = await _read(KEY_USER_NAME);
    cached_username = un;
    return un;
  }

  @override
  Future<String?> getPassword() async {
    return _read(KEY_PASSWORD);
  }

  //----------------------------------------------------------------------------

  @override
  Future<String?> getLastSaveTime() async {
    var pref = await _prefs;
    return pref.getString(KEY_LAST_SAVE_TIME);
  }

  //----------------------------------------------------------------------------

  @override
  Future<bool> clear() async {
    var pref = await _prefs;

    _clearPending();
    cached_account = null;
    cached_username = null;

    var b1 = await pref.setString(KEY_ACCOUNT, '');
    var b2 = await pref.setString(KEY_USER_NAME, '');
    var b3 = await pref.setString(KEY_PASSWORD, '');

    AccountStorage.callObservers(null);

    return b1 && b2 && b3;
  }

  //----------------------------------------------------------------------------

  static void addObserver(String name, ObserverDelegate observer) {
    App.addObserver(
        category: 'AccountCache', observerName: name, observer: observer);
  }

  static void callObservers(IAccount? account) {
    App.callObservers(category: 'AccountCache', args: account);
  }

  static void removeObserver(String name) {
    App.removeObserver(category: 'AccountCache', observerName: name);
  }

  //----------------------------------------------------------------------------

  final _security = DeviceDataSecurity();

  Future<bool> _write(String key, String text) async {
    var pref = await _prefs;
    try {
      return await pref.setString(key, await _security.encrypt(text));
    } catch (e) {
      //never save it unprotected, the user will login again on the next launch
      Logs.print(() => 'AccountStorage._write($key) ---> Exception $e');
      await pref.remove(key);
      return false;
    }
  }

  ///returns null if there is no saved value, or it can't be decrypted
  Future<String?> _read(String key) async {
    var pref = await _prefs;
    var saved = pref.getString(key);
    if (saved == null || saved.isEmpty) return null;

    String text;
    try {
      text = await _security.decrypt(saved);
    } catch (e) {
      Logs.print(() => 'AccountStorage._read($key) ---> Exception $e');
      return null;
    }

    //saved by an older app version (fixed key)
    if (DeviceDataSecurity.isLegacy(saved)) {
      try {
        var encrypted = await _security.encrypt(text);
        //skip if it was changed or cleared meanwhile
        if (pref.getString(key) == saved) await pref.setString(key, encrypted);
      } catch (e) {
        Logs.print(() => 'AccountStorage._read($key) ---> Exception $e');
      }
    }

    return text;
  }
}
