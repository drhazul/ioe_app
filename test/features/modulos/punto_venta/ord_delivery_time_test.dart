import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/cotizaciones/detalle_cot/ord_delivery_time.dart';

void main() {
  test('recupera hora comercial sin convertir zona', () {
    expect(ordDeliveryTime('9:05:00'), '09:05');
    expect(ordDeliveryTime('2026-12-20T14:30:00.000Z'), '14:30');
    expect(ordDeliveryTime('2026-12-20T14:30:00-06:00'), '14:30');
    expect(ordDeliveryTime('25:00'), isNull);
    expect(ordDeliveryTime(null), isNull);
  });
}
