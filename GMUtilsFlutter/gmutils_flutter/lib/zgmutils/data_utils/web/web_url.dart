import 'dart:convert';
import 'dart:io';

import '../utils/mappable.dart';
import 'log_redactor.dart';
import 'web_response.dart';

///RDT: Response Data Type
abstract class Url<RDT> {
  final String domain;
  final String fragments;
  final String endPoint;

  final Map<String, String> headers = {};
  final Map<String, String>? queries;

  final Mappable<RDT>? responseMapper;
  final WebResponse<RDT> Function(Url, dynamic response)? customResponseHandler;

  final String? logsName;
  final List<ObscureLogOption>? obscureLogOptions;

  ///override it with true for sensitive data, to never log the response body
  bool get hideResponseInLogs => false;

  Url({
    required this.domain,
    required this.fragments,
    required this.endPoint,
    required Map<String, String>? headers,
    required this.queries,
    //
    required this.responseMapper,
    required this.customResponseHandler,
    //
    required this.logsName,
    required this.obscureLogOptions,
  }) {
    if (headers != null) {
      this.headers.addAll(headers);
    }
  }

  void addHeader(String key, String value) {
    headers[key] = value;
  }

  void addHeaderIfNotExist(String key, String value) {
    if (headers.containsKey(key)) return;
    addHeader(key, value);
  }

  void removeHeader(String key) {
    headers.remove(key);
  }

  String get uriAsString {
    var url = '$domain$fragments$endPoint';

    if (queries?.isNotEmpty == true) {
      String q = '';
      queries!.forEach((key, value) {
        if (q.isNotEmpty) q += '&';
        q += '$key=$value';
      });
      url += '?$q';
    }

    return url;
  }

  Uri get uri => Uri.parse(Uri.encodeFull(uriAsString));

  WebResponse<RDT> encodeResponse(String response) {
    if (responseMapper == null && customResponseHandler == null) {
      throw Exception(
        'Internal error: either '
        '"Url.responseMapper" or '
        '"Url.customResponseHandler" or '
        'should has value',
      );
    }

    response = response.trim();
    dynamic data;

    if ((response.startsWith('{') && response.endsWith('}')) ||
        (response.startsWith('[') && response.endsWith(']'))) {
      data = jsonDecode(response);
    }
    //
    else {
      data = response;
    }

    if (customResponseHandler != null) {
      var response2 = customResponseHandler!(this, data);
      return response2;
    }
    //
    else {
      final responseObj = WebResponseMapper(responseMapper!).from(data).copy(
            url: this,
          );

      /*//to do remove
      print(
        "*************API-RESPONSE:::>> "
        "\n---> rawResponse: '${responseObj.rawResponse}' "
        "\n---> runtimeType: ${responseObj.runtimeType} "
        "\n---> data.runtimeType: ${responseObj.data?.runtimeType} "
        "\n---> data: ${responseObj.data?.toString()} "
        "\n---> error: ${responseObj.error} "
        "\n---> responseObj: ${responseObj.toString()}",
      );*/

      return responseObj;

      /*return WebResponse<RDT>(
        url: responseObj.url,
        data: responseObj.data,
        error: responseObj.error,
        rawResponse: responseObj.rawResponse,
        httpCode: responseObj.httpCode,
        responseHeader: responseObj.responseHeader,
      );*/
    }
  }

  String get signature {
    String s = '';
    s += domain.hashCode.toString();
    s += fragments.hashCode.toString();
    s += endPoint.hashCode.toString();

    queries?.forEach((key, value) {
      s += key.hashCode.toString();
      s += value.hashCode.toString();
    });

    headers.forEach((key, value) {
      s += key.hashCode.toString();
      s += value.hashCode.toString();
    });

    return s;
  }

  Url<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  });

  //-----------------------------------------------

  Map<String, ObscureLogOption>? get _obscureLogOptionsMap {
    if (obscureLogOptions == null) return null;

    Map<String, ObscureLogOption> m = {};

    for (var value in obscureLogOptions!) {
      m[value.keyName] = value;
    }

    return m;
  }

  Map? _obscureMap(Map? m) {
    if (m == null) return m;
    final obscureLogOptionsMap = _obscureLogOptionsMap ?? {};

    Map h = {};

    for (var key in m.keys) {
      var value = m[key];

      if (obscureLogOptionsMap.containsKey(key)) {
        final v = obscureLogOptionsMap[key]?.obscure('$value');
        if (v != null) {
          h[key] = v;
        }
        //
        else {
          h[key] = '$value';
        }
      }
      //
      else if (value != null && LogRedactor.isSecret(key)) {
        h[key] = LogRedactor.mask;
      }
      //
      else if (value is Map) {
        h[key] = _obscureMap(value);
      }
      //
      else if (value is List) {
        h[key] = _obscureList(value);
      }
      //
      else {
        h[key] = value;
      }
    }

    return h;
  }

  List _obscureList(List value) {
    List newList = [];

    for (var lstItem in value) {
      if (lstItem is Map) {
        newList.add(_obscureMap(lstItem));
      }
      //
      else {
        newList.add(lstItem);
      }
    }

    return newList;
  }

  get obscuredHeaders => _obscureMap(headers);

  get obscuredQueries => _obscureMap(queries);

  String get obscuredUriAsString {
    var url = '$domain$fragments$endPoint';

    final _obscuredQueries = obscuredQueries;
    if (_obscuredQueries?.isNotEmpty == true) {
      String q = '';
      _obscuredQueries!.forEach((key, value) {
        if (q.isNotEmpty) q += '&';
        q += '$key=$value';
      });
      url += '?$q';
    }

    return url;
  }

  Uri get obscuredUri => Uri.parse(
        Uri.encodeFull(obscuredUriAsString),
      );

  @override
  String toString() {
    return '$runtimeType{\n'
        'domain: $domain,\n'
        'fragments: $fragments,\n'
        'endPoint: $endPoint,\n'
        'headers: $obscuredHeaders,\n'
        'queries: $obscuredQueries'
        '}';
  }
}

class GetUrl<RDT> extends Url<RDT> {
  GetUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  GetUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      GetUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
      );
}

//-----------------------------------------------------

class _DataUrl<RDT> extends Url<RDT> {
  ///Map<String, dynamic> or List or String or num or null
  final dynamic params;
  final bool asJson;

  _DataUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    this.params,
    this.asJson = true,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  }) {
    if (params != null) {
      if (asJson) {
        addHeaderIfNotExist('Content-Type', 'application/json');
        addHeaderIfNotExist('Accept', 'application/json');
      }
      //
      else {
        assert(
          params is Map,
          'for POST/PATCH/PUT only Map is allowed when using asJson = false',
        );

        addHeaderIfNotExist(
          'Content-Type',
          'application/x-www-form-urlencoded',
        );
      }
    }
  }

  Object get postObject {
    if (params != null) {
      if (asJson) {
        try {
          final json = jsonEncode(params);
          return json;
        } catch (_) {
          var b = false;
          if (params is String) {
            b = true;
          } else if (params is num) {
            b = true;
          } else if (params is bool) {
            b = true;
          }
          assert(
            b,
            'for POST/PATCH/PUT only '
            'Map<String, dynamic>, '
            'List, '
            'String, '
            'num, '
            'bool '
            'is allowed when using asJson = true, '
            'provided params type is: ${params.runtimeType}, '
            'provided params value is: $params',
          );

          return params;
        }
      }
      //
      else {
        String q = '';
        params!.forEach((key, value) {
          if (q.isNotEmpty) q += '&';
          q += '$key=$value';
        });
        return q;
      }
    }
    //
    else {
      return '';
    }
  }

  @override
  String get signature {
    var s = super.signature;
    if (params is Map) {
      params?.forEach((key, value) {
        s += key.hashCode.toString();
        s += '$value'.hashCode.toString();
      });
    }
    //
    else if (params is List) {
      params?.forEach((value) {
        s += '$value'.hashCode.toString();
      });
    }
    //
    else if (params != null) {
      s += '$params'.hashCode.toString();
    }
    s += '$asJson'.hashCode.toString();
    return s;
  }

  @override
  _DataUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      this;

  _DataUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    dynamic overriddenParams,
    bool? overriddenAsJson,
  }) =>
      this;

  //-----------------------------------------

  get obscuredParams {
    if (params is Map) {
      return _obscureMap(params);
    }
    //
    else if (params is List) {
      return _obscureList(params);
    }
    //
    else {
      return params;
    }
  }

  get obscuredPostObject {
    if (obscuredParams?.isNotEmpty == true) {
      if (asJson) {
        try {
          final json = jsonEncode(obscuredParams);
          return json;
        } catch (_) {
          return obscuredParams;
        }
      }
      //
      else {
        String q = '';
        obscuredParams!.forEach((key, value) {
          if (q.isNotEmpty) q += '&';
          q += '$key=$value';
        });
        return q;
      }
    }
    //
    else {
      return '';
    }
  }

  @override
  String toString() {
    var t = super.toString();
    t = t.substring(0, t.length - 1);
    t += ',\n'
        'params: $obscuredParams,\n'
        'asJson: $asJson'
        '}';
    return t;
  }
}

class PostUrl<RDT> extends _DataUrl<RDT> {
  PostUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    super.params,
    super.asJson,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  PostUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      PostUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: params,
        asJson: asJson,
      );

  @override
  PostUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    dynamic overriddenParams,
    bool? overriddenAsJson,
  }) =>
      PostUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: overriddenParams ?? params,
        asJson: overriddenAsJson ?? asJson,
      );

  @override
  String toString() {
    return 'PostUrl{${super.toString()}}';
  }
}

class PatchUrl<RDT> extends _DataUrl<RDT> {
  PatchUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    super.params,
    super.asJson,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  PatchUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      PatchUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: params,
        asJson: asJson,
      );

  @override
  PatchUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    dynamic overriddenParams,
    bool? overriddenAsJson,
  }) =>
      PatchUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: overriddenParams ?? params,
        asJson: overriddenAsJson ?? asJson,
      );

  @override
  String toString() {
    return 'PatchUrl{${super.toString()}}';
  }
}

class PutUrl<RDT> extends _DataUrl<RDT> {
  PutUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    super.params,
    super.asJson,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  PutUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      PutUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: params,
        asJson: asJson,
      );

  @override
  PutUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    dynamic overriddenParams,
    bool? overriddenAsJson,
  }) =>
      PutUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: overriddenParams ?? params,
        asJson: overriddenAsJson ?? asJson,
      );

  @override
  String toString() {
    return 'PutUrl{${super.toString()}}';
  }
}

class DeleteUrl<RDT> extends _DataUrl<RDT> {
  DeleteUrl({
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    super.params,
    super.asJson,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  DeleteUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      DeleteUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,

        //
        params: params,
        asJson: asJson,
      );

  @override
  DeleteUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    dynamic overriddenParams,
    bool? overriddenAsJson,
  }) =>
      DeleteUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        //
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,
        //
        params: overriddenParams ?? params,
        asJson: overriddenAsJson ?? asJson,
      );

  @override
  String toString() {
    return 'DeleteUrl{${super.toString()}}';
  }
}

//-----------------------------------------------------

enum MultiPartMethod { POST, PATCH, PUT }

class MultiPartFile {
  final String mappedKey;
  final File file;
  final String? customFileName;
  final String? mimeType;

  MultiPartFile({
    required this.mappedKey,
    required this.file,
    this.customFileName,
    this.mimeType,
  });

  List<int>? _fileBytes;

  List<int> get fileBytes => _fileBytes ??= file.readAsBytesSync();

  dynamic get fileBytesLength {
    try {
      return fileBytes.length;
    } catch (e) {
      return e;
    }
  }

  String get fileName {
    if (customFileName?.isNotEmpty == true) {
      return customFileName!;
    }

    int i = file.path.lastIndexOf('/');
    if (i < 0) i = file.path.lastIndexOf('\\');

    if (i >= 0) {
      return file.path.substring(i + 1);
    }
    //
    else {
      var d = DateTime.now();
      return 'file'
          '${d.year}'
          '${_compensate(d.month)}'
          '${_compensate(d.day)}'
          '${_compensate(d.hour)}'
          '${_compensate(d.minute)}'
          '${_compensate(d.second)}'
          '.${_compensate(d.millisecond)}'
          '';
    }
  }

  String _compensate(int n) {
    return n < 10 ? '0$n' : '$n';
  }

  String get signature {
    var s = '';
    s += mappedKey.hashCode.toString();
    s += file.path.hashCode.toString();
    try {
      s += file.lengthSync().toString();
      s += file.lastModifiedSync().millisecondsSinceEpoch.toString();
    } catch (e) {
      s += e.toString();
    }
    if (mimeType != null) {
      s += mimeType.hashCode.toString();
    }
    return s;
  }
}

class MultiPartRequestUrl<RDT> extends Url<RDT> {
  final MultiPartMethod method;
  final List<MultiPartFile> files;
  final Map<String, String>? formFields;

  MultiPartRequestUrl({
    required this.method,
    //
    required super.domain,
    required super.fragments,
    required super.endPoint,
    super.headers,
    super.queries,
    //
    required this.files,
    this.formFields,
    //
    required super.responseMapper,
    super.customResponseHandler,
    //
    super.logsName,
    super.obscureLogOptions,
  });

  @override
  String get signature {
    var s = super.signature;
    for (var file in files) {
      s += file.signature;
    }
    formFields?.forEach((key, value) {
      s += key.hashCode.toString();
      s += value.hashCode.toString();
    });
    return s;
  }

  @override
  MultiPartRequestUrl<RDT> clone({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
  }) =>
      MultiPartRequestUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,

        method: method,
        //
        files: files,
        formFields: formFields,
      );

  MultiPartRequestUrl<RDT> clone2({
    String? overriddenDomain,
    String? overriddenFragments,
    String? overriddenEndPoint,
    //
    Map<String, String>? overriddenHeaders,
    Map<String, String>? overriddenQueries,
    //
    Mappable<RDT>? overriddenResponseMapper,
    WebResponse<RDT> Function(Url, dynamic response)?
        overriddenCustomResponseHandler,
    //
    String? overriddenLogsName,
    List<ObscureLogOption>? overriddenObscureLogOptions,
    //
    MultiPartMethod? overriddenMethod,
    List<MultiPartFile>? overriddenFiles,
    Map<String, String>? overriddenFormFields,
  }) =>
      MultiPartRequestUrl(
        domain: overriddenDomain ?? domain,
        fragments: overriddenFragments ?? fragments,
        endPoint: overriddenEndPoint ?? endPoint,
        headers: overriddenHeaders ?? headers,
        queries: overriddenQueries ?? queries,
        //
        responseMapper: overriddenResponseMapper ?? responseMapper,
        customResponseHandler:
            overriddenCustomResponseHandler ?? customResponseHandler,
        //
        logsName: overriddenLogsName ?? logsName,
        obscureLogOptions: overriddenObscureLogOptions ?? obscureLogOptions,

        method: overriddenMethod ?? method,
        //
        files: overriddenFiles ?? files,
        formFields: overriddenFormFields ?? formFields,
      );

  //--------------------------------------------

  get obscuredFormFields => _obscureMap(formFields);

  @override
  String toString() {
    var t = super.toString();
    t = t.substring(0, t.length - 1);

    for (var file in files) {
      t += ',\n'
          'fileMappedKey: ${file.mappedKey},\n'
          'file: $file,\n'
          'customFileName: ${file.customFileName},\n'
          'fileMimeType: ${file.mimeType},\n';
    }

    t += 'formFields: $obscuredFormFields';
    t += '}';
    return t;
  }
}

//-----------------------------------------------------------------------------

class ObscureLogOption {
  final String keyName;
  final bool? fromLeading;
  final double withPercent;
  final String? secretKey;
  final String? replacement;

  ObscureLogOption.allValueOf(this.keyName)
      : fromLeading = true,
        withPercent = 1,
        secretKey = null,
        replacement = null;

  ObscureLogOption.firstHalfOfValueOf(this.keyName)
      : fromLeading = true,
        withPercent = 0.5,
        secretKey = null,
        replacement = null;

  ObscureLogOption.secondHalfOfValueOf(this.keyName)
      : fromLeading = false,
        withPercent = 0.5,
        secretKey = null,
        replacement = null;

  ObscureLogOption.firstOfValueOf(this.keyName, {required this.withPercent})
      : fromLeading = true,
        secretKey = null,
        replacement = null;

  ObscureLogOption.lastOfValueOf(this.keyName, {required this.withPercent})
      : fromLeading = false,
        secretKey = null,
        replacement = null;

  ObscureLogOption.encryptValueOf(this.keyName, {required this.secretKey})
      : fromLeading = null,
        withPercent = 1,
        replacement = null;

  ObscureLogOption.replaceValueOf(this.keyName, {required this.replacement})
      : fromLeading = null,
        secretKey = null,
        withPercent = 1;

  String obscure(value) {
    value = '$value';

    if (fromLeading == true) {
      //password ---> ****word
      int end = (value.length * withPercent).ceil();

      String t = '';

      for (var i = 0; i < end; i++) {
        t += '*';
      }

      if (end < value.length) {
        t += value.substring(end);
      }

      return t;
    }

    //
    else if (fromLeading == false) {
      //password ---> pass****
      int end = (value.length * (1.0 - withPercent)).floor();

      String t = '';

      if (end > 0 && end < value.length) {
        t = value.substring(0, end);
      }

      for (var i = end; i < value.length; i++) {
        t += '*';
      }

      return t;
    }

    //
    else if (secretKey?.isNotEmpty == true) {
      final v = utf8.encode(value);
      return base64Encode(v);
    }

    //
    else if (replacement?.isNotEmpty == true) {
      return replacement!;
    }

    //
    else {
      throw 'obscuring type is unknown';
    }
  }
}
