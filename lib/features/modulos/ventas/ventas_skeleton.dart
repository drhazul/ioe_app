import 'package:material_ui/material_ui.dart';

class VentasSkeleton extends StatelessWidget {
  const VentasSkeleton({super.key, this.matriz = false});

  final bool matriz;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _box(height: matriz ? 180 : 92, radius: 14),
        const SizedBox(height: 16),
        if (matriz)
          Row(
            children: [
              Expanded(child: _box(height: 74, radius: 12)),
              const SizedBox(width: 12),
              Expanded(child: _box(height: 74, radius: 12)),
            ],
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: List.generate(
              4,
              (_) => SizedBox(width: 230, child: _box(height: 92, radius: 12)),
            ),
          ),
        const SizedBox(height: 18),
        _box(height: matriz ? 420 : 280, radius: 14),
        if (!matriz) ...[
          const SizedBox(height: 18),
          _box(height: 220, radius: 14),
        ],
      ],
    );
  }

  Widget _box({required double height, required double radius}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xffe3e9f1),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
