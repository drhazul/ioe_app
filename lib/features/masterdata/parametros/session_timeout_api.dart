import 'package:dio/dio.dart';

class SessionTimeoutConfig {
  const SessionTimeoutConfig({
    required this.enabled,
    required this.durationMinutes,
    this.updatedAtUtc,
  });

  final bool enabled;
  final int durationMinutes;
  final String? updatedAtUtc;

  factory SessionTimeoutConfig.fromJson(Map<String, dynamic> json) {
    final enabledRaw = json['enabled'];
    final enabled = enabledRaw == true ||
        enabledRaw == 1 ||
        enabledRaw?.toString().toLowerCase() == 'true';
    final duration = int.tryParse(
      (json['durationMinutes'] ?? '').toString(),
    );
    return SessionTimeoutConfig(
      enabled: enabled,
      durationMinutes: duration ?? 15,
      updatedAtUtc: json['updatedAtUtc']?.toString(),
    );
  }
}

class SessionTimeoutApi {
  SessionTimeoutApi(this.dio);

  final Dio dio;

  Future<SessionTimeoutConfig> fetchGlobal() async {
    final response = await dio.get('/session-timeout/global');
    if (response.data is! Map) {
      throw Exception('Respuesta inválida de configuración de sesión');
    }
    return SessionTimeoutConfig.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<SessionTimeoutConfig> updateGlobal({
    required bool enabled,
    required int durationMinutes,
  }) async {
    final response = await dio.put(
      '/session-timeout/global',
      data: {
        'enabled': enabled,
        'durationMinutes': durationMinutes,
      },
    );
    if (response.data is! Map) {
      throw Exception('Respuesta inválida al guardar parámetros');
    }
    return SessionTimeoutConfig.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
