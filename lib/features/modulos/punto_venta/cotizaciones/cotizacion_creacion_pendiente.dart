import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class CotizacionCreacionPendiente {
  const CotizacionCreacionPendiente({
    required this.requestId,
    required this.suc,
    required this.opv,
    required this.terminal,
    required this.cliente,
  });

  final String requestId;
  final String suc;
  final String opv;
  final String terminal;
  final int cliente;

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'suc': suc,
    'opv': opv,
    'terminal': terminal,
    'cliente': cliente,
  };

  factory CotizacionCreacionPendiente.fromJson(Map<String, dynamic> json) {
    final requestId = json['requestId'];
    final suc = json['suc'];
    final opv = json['opv'];
    final terminal = json['terminal'];
    final cliente = json['cliente'];
    if (requestId is! String ||
        requestId.isEmpty ||
        suc is! String ||
        suc.isEmpty ||
        opv is! String ||
        opv.isEmpty ||
        terminal is! String ||
        cliente is! int ||
        cliente <= 0) {
      throw const FormatException('La solicitud pendiente está incompleta');
    }
    return CotizacionCreacionPendiente(
      requestId: requestId,
      suc: suc,
      opv: opv,
      terminal: terminal,
      cliente: cliente,
    );
  }
}

class CotizacionCreacionStorage {
  String _key(int userId) => 'pv_cotizacion_creacion_pendiente_v1_$userId';

  Future<CotizacionCreacionPendiente?> load(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Solicitud pendiente inválida');
    }
    return CotizacionCreacionPendiente.fromJson(decoded);
  }

  Future<void> save(int userId, CotizacionCreacionPendiente pending) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key(userId), jsonEncode(pending.toJson()))) {
      throw StateError('No se pudo guardar la solicitud de recuperación');
    }
  }

  Future<void> clear(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key(userId))) {
      throw StateError('No se pudo cerrar la solicitud de recuperación');
    }
  }
}
