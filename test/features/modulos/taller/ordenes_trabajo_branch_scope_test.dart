import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/taller/ordenes_trabajo/ordenes_trabajo_models.dart';

void main() {
  const options = <OrdenTrabajoSucursalOption>[
    OrdenTrabajoSucursalOption(suc: 'DF01', label: 'DF01', desc: ''),
    OrdenTrabajoSucursalOption(suc: 'DF04', label: 'DF04', desc: ''),
  ];

  OrdenTrabajoPanelResponse panel(Map<String, dynamic> overrides) =>
      OrdenTrabajoPanelResponse.fromJson({
        'page': 1,
        'pageSize': 20,
        'total': 0,
        'roleCode': 'ADMIN',
        'panelMode': 'operativo',
        'allowedActions': const [],
        'flowStatusOptions': const [],
        'incidenciaOptions': const [],
        'laboratorios': const [],
        'otrosOptions': const [],
        'items': const [],
        ...overrides,
      });

  test('non-total scope limits branch options to explicit assignments', () {
    final result = panel({
      'accesoTotal': false,
      'allowedSucs': ['df01'],
    }).visibleSucursalOptions(options);

    expect(result.map((item) => item.suc), ['DF01']);
  });

  test('empty non-total scope does not expose all branch options', () {
    final response = panel({'accesoTotal': false, 'allowedSucs': const []});

    expect(response.visibleSucursalOptions(options), isEmpty);
    expect(response.allowsSucursal('DF01'), isFalse);
  });

  test('explicit total access exposes all branch options', () {
    final response = panel({'accesoTotal': true, 'allowedSucs': const []});

    expect(response.visibleSucursalOptions(options), options);
    expect(response.allowsSucursal('DF04'), isTrue);
  });
}
