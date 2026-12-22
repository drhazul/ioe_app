import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';

void main() {
  test('change and merma actions are limited to the operational panel', () {
    expect(
      OrdenesTrabajoPanelMode.operativo.allowsCambioMermaMutations,
      isTrue,
    );
    expect(OrdenesTrabajoPanelMode.estado.allowsCambioMermaMutations, isFalse);
    expect(
      OrdenesTrabajoPanelMode.anulados.allowsCambioMermaMutations,
      isFalse,
    );
    expect(
      OrdenesTrabajoPanelMode.entregadas.allowsCambioMermaMutations,
      isFalse,
    );
  });
}
