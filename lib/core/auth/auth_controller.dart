import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api_error.dart';
import '../env.dart';
import '../storage.dart';
import 'auth_state.dart';

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(ref);
  },
);

class AuthController extends StateNotifier<AuthState> {
  static const _jwtExpiryLeeway = Duration(seconds: 30);
  static const _proactiveRefreshBeforeExpiry = Duration(minutes: 2);
  static const _defaultIdleTimeout = Duration(minutes: 15);
  static const _idleCheckWhileBusy = Duration(seconds: 30);
  static const _activityPersistMinInterval = Duration(seconds: 15);
  static const _activitySyncMinInterval = Duration(seconds: 15);

  final Ref ref;
  final StreamController<AuthState> _controller =
      StreamController<AuthState>.broadcast();
  Dio? _httpClient;
  Future<String?>? _refreshInFlight;
  Future<void>? _activitySyncInFlight;
  Timer? _refreshTimer;
  Timer? _idleTimer;
  Duration? _idleTimeout = _defaultIdleTimeout;
  String? _activeAccessToken;
  int _inFlightProtectedRequests = 0;
  DateTime? _lastUserActivityAtUtc;
  DateTime? _lastPersistedActivityAtUtc;
  DateTime? _lastActivitySyncAtUtc;
  Duration _serverClockOffset = Duration.zero;
  String? _activeTransferResumeLocation;
  String? _pendingTransferResumeLocation;

  @override
  Stream<AuthState> get stream => _controller.stream;

  AuthController(this.ref) : super(AuthState.initial()) {
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final storage = ref.read(storageProvider);
    final persistedLastActivity = await storage.getLastActivityAt();
    _lastUserActivityAtUtc = persistedLastActivity;
    _lastPersistedActivityAtUtc = persistedLastActivity;

    await ensureValidAccessToken();

    if (state.isAuthenticated) {
      await refreshSessionPolicy();
    }
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    final dio = _authClient();
    final storage = ref.read(storageProvider);

    try {
      final res = await dio.post(
        '/auth/login',
        data: {'username': username, 'password': password},
        options: Options(
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );

      final status = res.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw Exception('Respuesta inesperada del servidor');
      }

      final access = _readTokenValue(res.data, 'accessToken');
      final refresh = _readTokenValue(res.data, 'refreshToken');
      if (access == null || refresh == null) {
        throw Exception('Respuesta de autenticación inválida');
      }

      await storage.saveTokens(access: access, refresh: refresh);
      _applySessionPolicy(_readMapValue(res.data, 'sessionPolicy'));
      _setAuthenticatedFromToken(access);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401) {
        throw Exception('Usuario o contraseña incorrectos');
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw Exception('No se pudo conectar con el servidor');
      }
      final msg = apiErrorMessage(e, fallback: 'No se pudo iniciar sesión');
      throw Exception(msg);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final storage = ref.read(storageProvider);
    final accessToken = await ensureValidAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('No hay sesión activa para cambiar contraseña');
    }

    try {
      final res = await _authClient().post(
        '/auth/change-password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
        options: Options(
          headers: {'Authorization': 'Bearer $accessToken'},
          validateStatus: (status) =>
              status != null && status >= 200 && status < 500,
        ),
      );

      final status = res.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw Exception('No se pudo actualizar la contraseña');
      }

      final access = _readTokenValue(res.data, 'accessToken');
      final refresh = _readTokenValue(res.data, 'refreshToken');
      if (access == null || refresh == null) {
        throw Exception('Respuesta inválida al cambiar contraseña');
      }

      await storage.saveTokens(access: access, refresh: refresh);
      _applySessionPolicy(_readMapValue(res.data, 'sessionPolicy'));
      _setAuthenticatedFromToken(access);
    } on DioException catch (e) {
      final msg = apiErrorMessage(
        e,
        fallback: 'No se pudo actualizar la contraseña',
      );
      throw Exception(msg);
    }
  }

  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async {
    final storage = ref.read(storageProvider);
    final access = await storage.getAccessToken();

    if (!forceRefresh && _isAccessTokenUsable(access)) {
      _setAuthenticatedFromToken(access!);
      return access;
    }

    final refreshedAccess = await _refreshAccessToken();
    if (_isAccessTokenUsable(refreshedAccess)) {
      _setAuthenticatedFromToken(refreshedAccess!);
      return refreshedAccess;
    }

    await storage.clear();
    _setUnauthenticated();
    return null;
  }

  void registerUserActivity() {
    if (!state.isAuthenticated) return;

    final now = _serverNowUtc();
    _lastUserActivityAtUtc = now;
    _scheduleIdleCheck();

    final canPersist =
        _lastPersistedActivityAtUtc == null ||
        now.difference(_lastPersistedActivityAtUtc!) >=
            _activityPersistMinInterval;
    if (canPersist) {
      _lastPersistedActivityAtUtc = now;
      unawaited(ref.read(storageProvider).saveLastActivityAt(now));
    }
    if (_shouldSyncActivity(now)) {
      _lastActivitySyncAtUtc = now;
      unawaited(_syncSessionActivity());
    }
  }

  void protectedRequestStarted() {
    _inFlightProtectedRequests += 1;
  }

  void protectedRequestFinished() {
    if (_inFlightProtectedRequests > 0) {
      _inFlightProtectedRequests -= 1;
    }
  }

  Future<void> logout() async {
    _activeTransferResumeLocation = null;
    _pendingTransferResumeLocation = null;
    var token = await ref.read(storageProvider).getAccessToken();
    if (!_isAccessTokenUsable(token)) {
      token = await _refreshAccessToken();
    }
    if (token != null && token.isNotEmpty) {
      try {
        await _authClient().post(
          '/auth/logout',
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
            receiveTimeout: const Duration(seconds: 3),
            sendTimeout: const Duration(seconds: 3),
            validateStatus: (status) => status != null && status < 500,
          ),
        );
      } catch (_) {}
    }
    await ref.read(storageProvider).clear();
    _setUnauthenticated();
  }

  Future<void> onAppResumed() async {
    if (!state.isAuthenticated) return;
    await refreshSessionPolicy();
  }

  void registerTransferResumeLocation(String location) {
    final normalized = location.trim();
    if (!RegExp(r'^/modulos/transferencias/[^/?#]+$').hasMatch(normalized)) {
      return;
    }
    _activeTransferResumeLocation = normalized;
  }

  void clearTransferResumeLocation(String location) {
    if (_activeTransferResumeLocation == location.trim()) {
      _activeTransferResumeLocation = null;
    }
  }

  String? takePendingTransferResumeLocation() {
    final location = _pendingTransferResumeLocation;
    _pendingTransferResumeLocation = null;
    return location;
  }

  Future<String?> _refreshAccessToken() async {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;

    final future = _runRefreshAccessToken();
    _refreshInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    }
  }

  Future<String?> _runRefreshAccessToken() async {
    final storage = ref.read(storageProvider);
    final refreshToken = await storage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;

    try {
      final res = await _authClient().post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(
          validateStatus: (status) =>
              status != null && status >= 200 && status < 500,
        ),
      );

      final status = res.statusCode ?? 0;
      if (status < 200 || status >= 300) return null;

      final newAccess = _readTokenValue(res.data, 'accessToken');
      final newRefresh = _readTokenValue(res.data, 'refreshToken');
      if (newAccess == null || newRefresh == null) return null;

      await storage.saveTokens(access: newAccess, refresh: newRefresh);
      _applySessionPolicy(_readMapValue(res.data, 'sessionPolicy'));
      return newAccess;
    } on DioException {
      return null;
    }
  }

  Dio _authClient() {
    return _httpClient ??= Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
      ),
    );
  }

  bool _shouldSyncActivity(DateTime now) {
    final previous = _lastActivitySyncAtUtc;
    return previous == null ||
        now.difference(previous) >= _activitySyncMinInterval;
  }

  Future<void> _syncSessionActivity() async {
    final inFlight = _activitySyncInFlight;
    if (inFlight != null) return inFlight;
    final future = _sendSessionActivity();
    _activitySyncInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_activitySyncInFlight, future)) {
        _activitySyncInFlight = null;
      }
    }
  }

  Future<void> _sendSessionActivity() async {
    if (!state.isAuthenticated) return;
    final token = await _accessTokenForSessionCheck();
    if (token == null || token.isEmpty) return;
    try {
      final response = await _authClient().post(
        '/session-timeout/activity',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300) {
        _applySessionPolicy(response.data);
      } else if (status == 401 || status == 403) {
        await _expireLocalSession();
      }
    } on DioException {
      // Backend remains authority; local timer still provides responsive UX.
    }
  }

  Future<void> refreshSessionPolicy() async {
    if (!state.isAuthenticated) return;
    final token = await _accessTokenForSessionCheck();
    if (token == null || token.isEmpty) return;
    try {
      final response = await _authClient().get(
        '/session-timeout/effective',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300) {
        _applySessionPolicy(response.data);
      } else if (status == 401 || status == 403) {
        await _expireLocalSession();
      }
    } on DioException {
      // Keep local state through a network interruption; next request rechecks server.
    }
  }

  void _applySessionPolicy(dynamic value) {
    if (value is! Map) return;
    final policy = Map<String, dynamic>.from(value);
    final enabled = _asBool(policy['enabled']);
    final minutes = _asInt(policy['durationMinutes']);
    if (enabled != null && minutes != null && minutes >= 1 && minutes <= 1440) {
      _idleTimeout = enabled ? Duration(minutes: minutes) : null;
    }
    final rawServerNow = policy['serverNowUtc']?.toString();
    final serverNow = rawServerNow == null
        ? null
        : DateTime.tryParse(rawServerNow)?.toUtc();
    if (serverNow != null) {
      _serverClockOffset = serverNow.difference(DateTime.now().toUtc());
    }
    final rawActivity = policy['lastActivityAtUtc']?.toString();
    final serverActivity = rawActivity == null
        ? null
        : DateTime.tryParse(rawActivity)?.toUtc();
    if (serverActivity != null &&
        (_lastUserActivityAtUtc == null ||
            !serverActivity.isBefore(_lastUserActivityAtUtc!))) {
      _lastUserActivityAtUtc = serverActivity;
      _lastPersistedActivityAtUtc = serverActivity;
      unawaited(ref.read(storageProvider).saveLastActivityAt(serverActivity));
    }
    if (state.isAuthenticated) _scheduleIdleCheck();
  }

  Future<String?> _accessTokenForSessionCheck() async {
    final access = await ref.read(storageProvider).getAccessToken();
    if (_isAccessTokenUsable(access)) return access;
    return ensureValidAccessToken(forceRefresh: true);
  }

  DateTime _serverNowUtc() {
    return DateTime.now().toUtc().add(_serverClockOffset);
  }

  Future<void> _expireLocalSession() async {
    if (!state.isAuthenticated) return;
    _pendingTransferResumeLocation = _activeTransferResumeLocation;
    await ref.read(storageProvider).clear();
    _setUnauthenticated();
  }

  String? _readTokenValue(dynamic data, String key) {
    if (data is! Map) return null;
    final value = data[key];
    if (value is! String || value.isEmpty) return null;
    return value;
  }

  bool _isAccessTokenUsable(String? token) {
    if (token == null || token.isEmpty) return false;
    return !_isJwtExpired(token);
  }

  bool _isJwtExpired(String token) {
    final payload = _decodeJwt(token);
    final exp = _asInt(payload['exp']);
    if (exp == null) {
      // Si no trae claim exp, no se puede validar localmente; dejamos que el backend responda 401.
      return false;
    }

    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
      exp * 1000,
      isUtc: true,
    );
    final nowWithLeeway = DateTime.now().toUtc().add(_jwtExpiryLeeway);
    return nowWithLeeway.isAfter(expiresAt);
  }

  DateTime? _readJwtExpiry(String token) {
    final payload = _decodeJwt(token);
    final exp = _asInt(payload['exp']);
    if (exp == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
  }

  void _setAuthenticatedFromToken(String token) {
    _activeAccessToken = token;
    _scheduleProactiveRefresh(token);
    _ensureActivityTimestamp();
    _scheduleIdleCheck();

    final payload = _decodeJwt(token);
    _setState(
      AuthState(
        isLoading: false,
        isAuthenticated: true,
        userId: _asInt(payload['sub']),
        username: payload['username'] as String?,
        suc: payload['suc'] as String?,
        roleId: _asInt(payload['roleId']),
        mustChangePassword: _asBool(payload['mustChangePassword']) ?? false,
      ),
    );
  }

  void _setUnauthenticated() {
    _clearRuntimeSessionState();
    _setState(
      const AuthState(
        isLoading: false,
        isAuthenticated: false,
        userId: null,
        username: null,
        suc: null,
        roleId: null,
        mustChangePassword: false,
      ),
    );
  }

  void _setState(AuthState next) {
    final current = state;
    final unchanged =
        current.isLoading == next.isLoading &&
        current.isAuthenticated == next.isAuthenticated &&
        current.userId == next.userId &&
        current.username == next.username &&
        current.suc == next.suc &&
        current.roleId == next.roleId &&
        current.mustChangePassword == next.mustChangePassword;
    if (unchanged) return;

    state = next;
    _controller.add(state);
  }

  void _scheduleProactiveRefresh(String token) {
    _refreshTimer?.cancel();
    final expiresAt = _readJwtExpiry(token);
    if (expiresAt == null) return;

    final target = expiresAt.subtract(_proactiveRefreshBeforeExpiry);
    var delay = target.difference(DateTime.now().toUtc());
    if (delay <= Duration.zero) {
      delay = const Duration(seconds: 5);
    }

    _refreshTimer = Timer(delay, () async {
      if (!state.isAuthenticated) return;

      final currentToken = _activeAccessToken;
      if (currentToken == null || currentToken != token) return;

      await ensureValidAccessToken(forceRefresh: true);
    });
  }

  void _scheduleIdleCheck() {
    _idleTimer?.cancel();
    if (!state.isAuthenticated) return;
    final idleTimeout = _idleTimeout;
    if (idleTimeout == null) return;

    final now = _serverNowUtc();
    final lastActivity = _lastUserActivityAtUtc ?? now;
    final idle = now.difference(lastActivity);

    if (idle >= idleTimeout) {
      _handleIdleTimeout();
      return;
    }

    _idleTimer = Timer(idleTimeout - idle, _handleIdleTimeout);
  }

  Future<void> _handleIdleTimeout() async {
    if (!state.isAuthenticated) return;
    if (_idleTimeout == null) return;

    final now = _serverNowUtc();
    final lastActivity = _lastUserActivityAtUtc ?? now;
    final idle = now.difference(lastActivity);

    if (idle < _idleTimeout!) {
      _scheduleIdleCheck();
      return;
    }

    if (_inFlightProtectedRequests > 0) {
      _idleTimer = Timer(_idleCheckWhileBusy, _handleIdleTimeout);
      return;
    }

    await refreshSessionPolicy();
    if (!state.isAuthenticated) return;
    if (!_isIdleExpired(_lastUserActivityAtUtc)) {
      _scheduleIdleCheck();
      return;
    }
    await _expireLocalSession();
  }

  bool _isIdleExpired(DateTime? lastActivityUtc) {
    if (lastActivityUtc == null) return false;
    final idleTimeout = _idleTimeout;
    if (idleTimeout == null) return false;
    final now = _serverNowUtc();
    return now.difference(lastActivityUtc) >= idleTimeout;
  }

  void _ensureActivityTimestamp() {
    if (_lastUserActivityAtUtc != null) return;
    final now = DateTime.now().toUtc();
    _lastUserActivityAtUtc = now;
    _lastPersistedActivityAtUtc = now;
    unawaited(ref.read(storageProvider).saveLastActivityAt(now));
  }

  void _clearRuntimeSessionState() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _idleTimer?.cancel();
    _idleTimer = null;
    _activeAccessToken = null;
    _idleTimeout = _defaultIdleTimeout;
    _activitySyncInFlight = null;
    _inFlightProtectedRequests = 0;
    _lastUserActivityAtUtc = null;
    _lastPersistedActivityAtUtc = null;
    _lastActivitySyncAtUtc = null;
    _serverClockOffset = Duration.zero;
    _activeTransferResumeLocation = null;
  }

  Map<String, dynamic> _decodeJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return {};
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      return Map<String, dynamic>.from(json.decode(payload) as Map);
    } catch (_) {
      return {};
    }
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  Map<String, dynamic>? _readMapValue(dynamic data, String key) {
    if (data is! Map || data[key] is! Map) return null;
    return Map<String, dynamic>.from(data[key] as Map);
  }

  bool? _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return null;
  }

  @override
  void dispose() {
    _clearRuntimeSessionState();
    _httpClient?.close(force: true);
    _controller.close();
    super.dispose();
  }
}
