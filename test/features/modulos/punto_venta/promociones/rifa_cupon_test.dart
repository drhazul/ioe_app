import 'package:flutter_test/flutter_test.dart';
import 'package:ioe_app/features/modulos/punto_venta/promociones/rifa_cupon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RifaCupon crear(List<int> folios) => RifaCupon(
    promocion: 'Rifa',
    descripcion: 'Condiciones',
    sucursal: 'DF01',
    fechaComercial: '2026-12-01',
    idfol: 'VENTA-1',
    idPromocion: 7,
    folios: folios.map(BigInt.from).toList(),
  );

  test('rango incluye solamente folios consecutivos', () {
    expect(crear([3, 1, 2]).lineasFolios, ['Del: 7-1', 'Al:  7-3']);
    expect(crear([1, 3]).lineasFolios, ['7-1', '7-3']);
    expect(crear([9]).lineasFolios, ['7-9']);
  });

  test('rechaza duplicados y ausencia de folios', () {
    expect(() => crear([1, 1]), throwsArgumentError);
    expect(() => crear([]), throwsArgumentError);
  });
  test('interpreta folios grandes recibidos como texto', () {
    final cupon = RifaCupon.fromJson({
      'promocion': 'Rifa', 'descripcion': 'Detalle', 'sucursal': '01',
      'fechaComercial': '2026-12-01', 'idfol': 'VF-1', 'idPromocion': 7,
      'folios': ['9007199254740993', '9007199254740994'],
    });
    expect(cupon.lineasFolios, ['Del: 7-9007199254740993', 'Al:  7-9007199254740994']);
  });

  test('genera PDF sin alterar folios', () async {
    final cupon = crear([1, 3]);
    final bytes = await crearPdfCuponRifa(cupon, anchoMm: 58);
    expect(bytes.take(4).toList(), [37, 80, 68, 70]);
    expect(cupon.lineasFolios, ['7-1', '7-3']);
  });

  test('acepta descripción larga con acentos y papel de 80 mm', () async {
    final cupon = RifaCupon(
      promocion: 'Promoción',
      descripcion: List.filled(250, 'Participación válida.').join(' '),
      sucursal: 'DF01',
      fechaComercial: '2026-12-01',
      idfol: 'VENTA-1',
      idPromocion: 7,
      folios: [BigInt.one],
    );
    expect((await crearPdfCuponRifa(cupon)).length, greaterThan(100));
  });
}
