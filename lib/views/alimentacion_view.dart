import 'package:flutter/material.dart';

import '../format.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// 09 · Mi alimentación
/// Todos los roles consultan las recomendaciones, los alimentos y el historial
/// de lo que se ha comido; solo el administrador puede modificarlos.
class AlimentacionScreen extends StatefulWidget {
  const AlimentacionScreen({super.key});

  @override
  State<AlimentacionScreen> createState() => _AlimentacionScreenState();
}

enum _Vista {
  // Nombres cortos para que quepan completos aunque la letra sea grande.
  recomendaciones('Consejos'),
  alimentos('Alimentos'),
  historial('Lo que comí');

  const _Vista(this.label);
  final String label;
}

class _AlimentacionScreenState extends State<AlimentacionScreen> {
  _Vista _vista = _Vista.recomendaciones;
  final _search = TextEditingController();
  String? _cat; // categoría elegida (null = todas)

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _removeFood(AppState s, FoodItem f) async {
    if (await _confirm('¿Quitar ${f.nombre}?',
        'Se quitará de la lista de alimentos.', 'Quitar')) {
      s.removeFood(f);
    }
  }

  Future<void> _removeRecommendation(
      AppState s, FoodRecommendation r) async {
    if (!await _confirm('¿Quitar la recomendación de ${r.categoria}?',
        'Solo se puede quitar si ya no tiene alimentos asociados.', 'Quitar')) {
      return;
    }
    if (!s.removeRecommendation(r) && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('No se puede quitar: tiene alimentos asociados')));
    }
  }

  Future<void> _logFood() async {
    final state = AppScope.of(context);
    final result = await showDialog<({String nombre, FoodMeal meal})>(
      context: context,
      builder: (_) => _LogFoodDialog(suggestions: state.foods),
    );
    if (result != null) state.addFoodLog(result.nombre, result.meal);
  }

  Future<void> _addFood() async {
    final state = AppScope.of(context);
    if (state.recommendations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Primero agrega una recomendación')));
      return;
    }
    final result = await showDialog<
        ({
          String nombre,
          FoodRecommendation recomendacion,
          String categoria,
          String descripcion
        })>(
      context: context,
      builder: (_) => _AddFoodDialog(recommendations: state.recommendations),
    );
    if (result != null) {
      state.addFood(result.nombre,
          recomendacion: result.recomendacion,
          categoria: result.categoria,
          descripcion: result.descripcion);
    }
  }

  Future<void> _addRecommendation() async {
    final state = AppScope.of(context);
    final result = await showDialog<
        ({String categoria, String descripcion, bool restringida})>(
      context: context,
      builder: (_) => const _AddRecommendationDialog(),
    );
    if (result != null) {
      state.addRecommendation(
          categoria: result.categoria,
          descripcion: result.descripcion,
          restringida: result.restringida);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canEdit = s.can(Permission.editarAlimentacion);

    // Filtros por nombre y por categoría.
    final q = _search.text.trim().toLowerCase();
    final recs = s.recommendations
        .where((r) => _cat == null || r.categoria == _cat)
        .toList();
    final filtrados = s.foods
        .where((f) =>
            (q.isEmpty || f.nombre.toLowerCase().contains(q)) &&
            (_cat == null || f.categoria == _cat))
        .toList();
    final restringidos = filtrados.where((f) => f.restringido).toList();
    final recomendados = filtrados.where((f) => !f.restringido).toList();

    return AppScaffold(
      title: s.user!.role.isCliente ? 'Mi alimentación' : 'Alimentación',
      showNav: true,
      tab: NavTab.alimentacion,
      // El catálogo solo lo modifica el administrador; lo que se comió lo
      // registran el cliente y el administrador.
      bottomAction: switch (_vista) {
        _Vista.recomendaciones when canEdit => PrimaryButton(
            label: 'Agregar recomendación',
            icon: Icons.add,
            onPressed: _addRecommendation,
          ),
        _Vista.alimentos when canEdit => PrimaryButton(
            label: 'Agregar alimento',
            icon: Icons.add,
            onPressed: _addFood,
          ),
        _Vista.historial when s.can(Permission.registrarAlimentos) =>
          PrimaryButton(
            label: s.user!.role.isCliente
                ? 'Registrar lo que comí'
                : 'Registrar lo que comió',
            icon: Icons.add,
            onPressed: _logFood,
          ),
        _ => null,
      },
      child: Column(
        children: [
          Row(
            children: [
              for (final v in _Vista.values) ...[
                if (v != _Vista.values.first) const SizedBox(width: 8),
                Expanded(
                  child: _TabButton(
                    label: v.label,
                    selected: v == _vista,
                    onTap: () => setState(() => _vista = v),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (_vista == _Vista.historial)
            _FoodHistory(logs: s.foodLogs)
          else ...[
            if (_vista == _Vista.alimentos) ...[
              IconTextField(
                controller: _search,
                icon: Icons.search,
                hint: 'Buscar alimento',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
            ],
            // Categorías en una sola fila que se desliza hacia los lados,
            // para que no ocupen media pantalla con letra grande.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChipTile(
                    label: 'Todas',
                    selected: _cat == null,
                    onTap: () => setState(() => _cat = null),
                  ),
                  for (final c in foodCategories) ...[
                    const SizedBox(width: 8),
                    ChoiceChipTile(
                      label: c,
                      selected: _cat == c,
                      onTap: () => setState(() => _cat = c),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_vista == _Vista.recomendaciones) ...[
              for (final r in recs) ...[
                _RecommendationCard(
                  rec: r,
                  foods: s.foodsOf(r),
                  onRemove: canEdit ? () => _removeRecommendation(s, r) : null,
                ),
                const SizedBox(height: 12),
              ],
              if (recs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No hay recomendaciones en esta categoría.',
                      style: TextStyle(color: AppColors.muted)),
                ),
            ] else ...[
              _FoodSection(
                title: 'Alimentos restringidos',
                icon: Icons.cancel,
                color: AppColors.danger,
                bg: AppColors.dangerSoft,
                items: restringidos,
                onRemove: canEdit ? (f) => _removeFood(s, f) : null,
              ),
              const SizedBox(height: 18),
              _FoodSection(
                title: 'Platillos recomendados',
                icon: Icons.check_circle,
                color: AppColors.forest,
                bg: AppColors.sageSoft,
                items: recomendados,
                onRemove: canEdit ? (f) => _removeFood(s, f) : null,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Tarjeta de una recomendación: categoría, descripción, si es restringida
/// y los alimentos que le pertenecen (la relación).
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard(
      {required this.rec, required this.foods, required this.onRemove});
  final FoodRecommendation rec;
  final List<FoodItem> foods;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = rec.restringida ? AppColors.danger : AppColors.forest;
    return SoftCard(
      borderColor: AppColors.sageLine,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(rec.restringida ? Icons.cancel : Icons.check_circle,
              color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rec.categoria,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                Text(rec.restringida ? 'Restringida' : 'Recomendada',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color)),
                const SizedBox(height: 4),
                Text(rec.descripcion, style: const TextStyle(fontSize: 14)),
                if (foods.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Alimentos: ${foods.map((f) => f.nombre).join(', ')}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Quitar recomendación de ${rec.categoria}',
              icon: const Icon(Icons.delete_outline, color: AppColors.muted),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 2 : 1,
            ),
          ),
          // Se ajusta al ancho: la palabra nunca se parte a la mitad.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.forest : AppColors.ink)),
          ),
        ),
      ),
    );
  }
}

/// Historial de alimentos, agrupado por día (lo más reciente primero).
class _FoodHistory extends StatelessWidget {
  const _FoodHistory({required this.logs});
  final List<FoodLog> logs;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('Todavía no hay alimentos registrados.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted)),
        ),
      );
    }
    final children = <Widget>[];
    DateTime? lastDay;
    for (final l in logs) {
      if (lastDay == null || !isSameDay(lastDay, l.at)) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text('${relativeDay(l.at)} · ${shortDate(l.at)}',
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted)),
        ));
        lastDay = l.at;
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: AppColors.sageSoft, shape: BoxShape.circle),
                child: Icon(l.meal.icon, size: 20, color: AppColors.forest),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.nombre,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                        '${l.meal.label} · '
                        '${fmtTime(TimeOfDay.fromDateTime(l.at))}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                    if (l.restringido)
                      const Text('Alimento restringido: coméntalo con tu médico',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.danger)),
                  ],
                ),
              ),
              if (l.restringido)
                const Icon(Icons.warning_amber_rounded,
                    color: AppColors.danger),
            ],
          ),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

/// Diálogo para registrar lo que se comió: elegir la comida y tocar un
/// alimento sugerido (o escribir otro).
class _LogFoodDialog extends StatefulWidget {
  const _LogFoodDialog({required this.suggestions});
  final List<FoodItem> suggestions;

  @override
  State<_LogFoodDialog> createState() => _LogFoodDialogState();
}

class _LogFoodDialogState extends State<_LogFoodDialog> {
  final _name = TextEditingController();
  FoodMeal _meal = FoodMeal.desayuno;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Qué comió?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in FoodMeal.values)
                  ChoiceChipTile(
                    label: m.label,
                    selected: m == _meal,
                    onTap: () => setState(() => _meal = m),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            IconTextField(
              controller: _name,
              icon: Icons.restaurant,
              hint: 'Escribe aquí',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            const Text('O toca uno de la lista:',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 8),
            // Cada alimento a lo ancho: el nombre se lee completo.
            for (final f in widget.suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SoftCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  color: _name.text == f.nombre
                      ? AppColors.sageSoft
                      : Colors.white,
                  borderColor: _name.text == f.nombre
                      ? AppColors.forest
                      : AppColors.sageLine,
                  onTap: () => setState(() {
                    _name.text = f.nombre;
                    _error = null;
                  }),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(f.nombre,
                            style: const TextStyle(fontSize: 15)),
                      ),
                      if (_name.text == f.nombre)
                        const Icon(Icons.check_circle,
                            color: AppColors.forest),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_name.text.trim().isEmpty) {
              setState(() => _error = 'Escribe o elige un alimento');
              return;
            }
            Navigator.pop(context, (nombre: _name.text, meal: _meal));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _FoodSection extends StatelessWidget {
  const _FoodSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.bg,
    required this.items,
    required this.onRemove,
  });
  final String title;
  final IconData icon;
  final Color color;
  final Color bg;
  final List<FoodItem> items;
  final void Function(FoodItem)? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.sageLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: bg,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sin elementos.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.sageLine),
            Padding(
              padding: EdgeInsets.fromLTRB(16, onRemove == null ? 14 : 4, 8,
                  onRemove == null ? 14 : 4),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].nombre,
                            style: const TextStyle(fontSize: 15)),
                        Text(
                            items[i].descripcion.isEmpty
                                ? items[i].categoria
                                : '${items[i].categoria} · ${items[i].descripcion}',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                        Text('Recomendación: ${items[i].recomendacion.descripcion}',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: 'Quitar ${items[i].nombre}',
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.muted),
                      onPressed: () => onRemove!(items[i]),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddFoodDialog extends StatefulWidget {
  const _AddFoodDialog({required this.recommendations});
  final List<FoodRecommendation> recommendations;

  @override
  State<_AddFoodDialog> createState() => _AddFoodDialogState();
}

class _AddFoodDialogState extends State<_AddFoodDialog> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  late FoodRecommendation _rec = widget.recommendations.first;
  late String _categoria = _rec.categoria;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar alimento'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTextField(
              controller: _name,
              icon: Icons.restaurant,
              hint: 'Ej. Ensalada de nopales',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            IconTextField(
              controller: _desc,
              icon: Icons.notes,
              hint: 'Descripción (opcional)',
            ),
            const SizedBox(height: 14),
            const Text('Categoría',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in foodCategories)
                  ChoiceChipTile(
                    label: c,
                    selected: c == _categoria,
                    onTap: () => setState(() => _categoria = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('¿A qué recomendación pertenece?',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            for (final r in widget.recommendations)
              ListTile(
                contentPadding: EdgeInsets.zero,
                selected: identical(r, _rec),
                selectedColor: AppColors.forest,
                leading: Icon(r.restringida ? Icons.cancel : Icons.check_circle,
                    color: r.restringida ? AppColors.danger : AppColors.forest),
                title: Text('${r.categoria} · '
                    '${r.restringida ? 'Restringida' : 'Recomendada'}'),
                subtitle: Text(r.descripcion),
                trailing: identical(r, _rec)
                    ? const Icon(Icons.check, color: AppColors.forest)
                    : null,
                onTap: () => setState(() {
                  _rec = r;
                  _categoria = r.categoria;
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_name.text.trim().isEmpty) {
              setState(() => _error = 'Escribe el nombre');
              return;
            }
            Navigator.pop(context, (
              nombre: _name.text,
              recomendacion: _rec,
              categoria: _categoria,
              descripcion: _desc.text,
            ));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _AddRecommendationDialog extends StatefulWidget {
  const _AddRecommendationDialog();

  @override
  State<_AddRecommendationDialog> createState() =>
      _AddRecommendationDialogState();
}

class _AddRecommendationDialogState extends State<_AddRecommendationDialog> {
  final _desc = TextEditingController();
  String _categoria = foodCategories.first;
  bool _restringida = false;
  String? _error;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar recomendación'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Categoría',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in foodCategories)
                  ChoiceChipTile(
                    label: c,
                    selected: c == _categoria,
                    onTap: () => setState(() => _categoria = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            IconTextField(
              controller: _desc,
              icon: Icons.notes,
              hint: 'Ej. Evita el exceso de azúcar',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChipTile(
                  label: 'Recomendada',
                  selected: !_restringida,
                  onTap: () => setState(() => _restringida = false),
                ),
                ChoiceChipTile(
                  label: 'Restringida',
                  selected: _restringida,
                  onTap: () => setState(() => _restringida = true),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_desc.text.trim().isEmpty) {
              setState(() => _error = 'Escribe la descripción');
              return;
            }
            Navigator.pop(context, (
              categoria: _categoria,
              descripcion: _desc.text,
              restringida: _restringida,
            ));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
