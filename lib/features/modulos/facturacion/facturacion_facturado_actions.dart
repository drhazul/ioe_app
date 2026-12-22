import 'package:flutter/material.dart';

class FacturacionFacturadoActions extends StatelessWidget {
  const FacturacionFacturadoActions({
    super.key,
    required this.canManage,
    required this.selectedIdFol,
    required this.onRefresh,
    required this.onResend,
    required this.onCancel,
  });

  final bool canManage;
  final String? selectedIdFol;
  final VoidCallback onRefresh;
  final VoidCallback onResend;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    if (!canManage) return const SizedBox.shrink();
    final enabled = selectedIdFol != null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton(
          onPressed: enabled ? onRefresh : null,
          child: const Text('REFRESCAR ESTADO'),
        ),
        OutlinedButton(
          onPressed: enabled ? onResend : null,
          child: const Text('REENVIAR XML/PDF'),
        ),
        OutlinedButton(
          onPressed: enabled ? onCancel : null,
          child: const Text('CANCELAR'),
        ),
      ],
    );
  }
}
