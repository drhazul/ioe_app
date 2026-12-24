import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/cotizacion_creacion_pendiente.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guarda solicitud por usuario y recupera su clave', () async {
    final storage = CotizacionCreacionStorage();
    const pending = CotizacionCreacionPendiente(
      requestId: 'id',
      suc: 'DF01',
      opv: '5001',
      terminal: 'T1',
      cliente: 10463030002,
    );
    await storage.save(1, pending);
    expect((await storage.load(1))?.toJson(), pending.toJson());
    expect(await storage.load(2), isNull);
    await storage.clear(1);
    expect(await storage.load(1), isNull);
  });

  test('no elimina solicitud almacenada dañada', () async {
    SharedPreferences.setMockInitialValues({
      'pv_cotizacion_creacion_pendiente_v1_1': '{invalid',
    });
    final storage = CotizacionCreacionStorage();
    await expectLater(storage.load(1), throwsFormatException);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('pv_cotizacion_creacion_pendiente_v1_1'),
      '{invalid',
    );
  });
}
