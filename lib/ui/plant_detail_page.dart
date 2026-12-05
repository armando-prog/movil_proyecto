import 'package:flutter/material.dart';

import '../data/models.dart';
import 'components.dart';
import 'theme.dart';

class PlantDetailPage extends StatelessWidget {
  const PlantDetailPage({
    super.key,
    required this.plant,
    required this.onEdit,
    required this.onWater,
  });

  final Plant plant;
  final VoidCallback onEdit;
  final VoidCallback onWater;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final due = plant.needsWatering;
    final daysUntilWatering = plant.nextWatering
        .difference(DateTime.now())
        .inDays;
    final wateringStatus = due
        ? 'Toca revisar el riego'
        : daysUntilWatering <= 0
        ? 'Revisar mañana'
        : 'Revisar en $daysUntilWatering '
              '${daysUntilWatering == 1 ? 'día' : 'días'}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ficha de planta'),
        actions: [
          IconButton(
            onPressed: onEdit,
            tooltip: 'Editar ficha',
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              width > 700 ? 34 : 18,
              12,
              width > 700 ? 34 : 18,
              32,
            ),
            children: [
              PlantArtwork(plant: plant, height: 230, radius: 24),
              const SizedBox(height: 22),
              Text(
                plant.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                plant.species,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: mutedInk),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: due
                      ? const Color(0xFFF5E2D9)
                      : const Color(0xFFE6EBDD),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.water_drop_outlined,
                      color: due ? terracotta : forest,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        wateringStatus,
                        style: TextStyle(
                          color: due ? terracotta : forest,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 460 ? 2 : 1;
                  final gap = 10.0;
                  final cardWidth =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _PlantFact(
                        width: cardWidth,
                        icon: Icons.place_outlined,
                        label: 'Ubicación',
                        value: plant.location,
                      ),
                      _PlantFact(
                        width: cardWidth,
                        icon: Icons.wb_sunny_outlined,
                        label: 'Luz',
                        value: plant.light,
                      ),
                      _PlantFact(
                        width: cardWidth,
                        icon: Icons.event_repeat_outlined,
                        label: 'Frecuencia de riego',
                        value:
                            'Cada ${plant.waterEveryDays} '
                            '${plant.waterEveryDays == 1 ? 'día' : 'días'}',
                      ),
                      _PlantFact(
                        width: cardWidth,
                        icon: Icons.calendar_today_outlined,
                        label: 'Último riego',
                        value: shortDate(plant.lastWateredAt),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Notas de cuidado',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  plant.notes.isEmpty
                      ? 'Todavía no hay notas para esta planta.'
                      : plant.notes,
                  style: const TextStyle(height: 1.45),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: onWater,
                    icon: const Icon(Icons.water_drop_outlined),
                    label: const Text('Registrar riego'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar ficha'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'La frecuencia es orientativa; revisa la tierra y las '
                'necesidades de tu planta.',
                style: TextStyle(color: mutedInk, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlantFact extends StatelessWidget {
  const _PlantFact({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: forest),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: mutedInk, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
