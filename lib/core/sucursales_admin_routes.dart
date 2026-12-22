import 'package:go_router/go_router.dart';

import '../features/masterdata/masterdata_page.dart';
import '../features/masterdata/sucursales/sucursal_form_page.dart';
import '../features/masterdata/sucursales/sucursales_page.dart';

/// Direct maintenance routes for Sucursales. Every URL is admin-only.
List<GoRoute> sucursalesAdminRoutes() => [
  GoRoute(
    path: 'sucursales',
    builder: (context, state) => const TotalAccessPage(
      SucursalesPage(embedded: false, allowConfiguration: true),
    ),
    routes: [
      GoRoute(
        path: 'new',
        builder: (context, state) => const TotalAccessPage(SucursalFormPage()),
      ),
      GoRoute(
        path: ':suc',
        builder: (context, state) =>
            TotalAccessPage(SucursalFormPage(suc: state.pathParameters['suc'])),
      ),
    ],
  ),
];
