part of 'api_client.dart';

/// Read-only workbench resource endpoints provided by TIanxiao-OAS.
extension ApiClientResourcesX on ApiClient {
  /// Builds an absolute URL for a backend-served currency icon.
  String workbenchIconUrl(String key) {
    final base = _baseUri();
    return base
        .replace(
          pathSegments: [
            ...base.pathSegments.where((segment) => segment.isNotEmpty),
            'workbench',
            'paz',
            'icon',
            key,
          ],
          queryParameters: const {'v': '2'},
        )
        .toString();
  }

  /// Builds the URL to open the standalone Workbench web UI.
  Uri buildWorkbenchUiUri({String fragment = 'asset-sec'}) {
    final base = _baseUri();
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((segment) => segment.isNotEmpty),
        'workbench',
        'ui',
      ],
      fragment: fragment,
    );
  }

  /// Loads available Workbench configs and latest live snapshot.
  Future<Map<String, dynamic>> getWorkbenchAssetsConfigs() async {
    final res = await request(
      () => get(
        '/workbench/assets/configs',
        options: _noCacheOptions(),
      ),
    );
    if (!res.isSuccess || res.data is! Map) {
      return <String, dynamic>{};
    }
    return _jsonMap(res.data);
  }

  /// Loads stored asset snapshot + yesterday delta for one config.
  /// Returns null when the backend has no snapshot yet (e.g. HTTP 404).
  Future<Map<String, dynamic>?> getWorkbenchAssetsLive(String config) async {
    final normalized = config.trim();
    if (normalized.isEmpty) {
      return null;
    }
    final res = await request(
      () => get(
        '/workbench/assets/live',
        queryParameters: {'config': normalized},
        options: _noCacheOptions(),
      ),
      onError: (_, _) {},
    );
    if (!res.isSuccess || res.data is! Map) {
      return null;
    }
    return _jsonMap(res.data);
  }

  /// Loads Workbench overview (soul counts, slot distribution, realm cards, deltas).
  Future<Map<String, dynamic>?> getWorkbenchOverview({String config = ''}) async {
    final normalized = config.trim();
    final res = await request(
      () => get(
        '/workbench/overview',
        queryParameters: normalized.isEmpty ? null : {'config': normalized},
        options: _noCacheOptions(),
      ),
      onError: (_, _) {},
    );
    if (!res.isSuccess || res.data is! Map) {
      return null;
    }
    return _jsonMap(res.data);
  }

  /// Probes whether MuMu emulator or Windows desktop game process is ready.
  Future<Map<String, dynamic>?> getWorkbenchPazLiveStatus({
    String serial = '',
  }) async {
    final trimmed = serial.trim();
    final res = await request(
      () => get(
        '/workbench/paz-live/status',
        queryParameters: trimmed.isEmpty ? null : {'serial': trimmed},
        options: _noCacheOptions(),
      ),
      onError: (_, _) {},
    );
    if (!res.isSuccess || res.data is! Map) {
      return null;
    }
    return _jsonMap(res.data);
  }

  /// Triggers one read-only direct live read (MuMu / PC) on the backend.
  Future<Map<String, dynamic>> triggerWorkbenchLiveRead({
    required String config,
    String? serial,
    String target = 'auto',
  }) async {
    final body = <String, dynamic>{
      'config': config.trim(),
      'target': target,
    };
    final trimmedSerial = serial?.trim() ?? '';
    if (trimmedSerial.isNotEmpty) {
      body['serial'] = trimmedSerial;
    }
    final res = await request(
      () => post(
        '/workbench/paz-live/read',
        data: body,
        options: _noCacheOptions().copyWith(
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 65),
        ),
      ),
      onError: (_, _) {},
    );
    if (res.data is Map) {
      return _jsonMap(res.data);
    }
    return <String, dynamic>{
      'ok': false,
      'status': 'error',
      'error': res.error ?? '直连读取请求失败',
    };
  }
}
