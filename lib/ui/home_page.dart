import 'package:fisher_core/fisher_core.dart';
import 'package:flutter/material.dart';

import '../services/log_service.dart';
import 'membership_chart.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _log = ['Журнал. Z-распределение Фишера'];
  List<FuzzyNumber> _generated = [];
  double _chartScale = 1;
  int _page = 0;
  bool _saving = false;

  void _record(String message) {
    _log.add('[${DateTime.now().toIso8601String()}] $message');
  }

  void _setNumbers(List<FuzzyNumber> values) {
    setState(() => _generated = values);
    _record('Сгенерирован набор из ${values.length} величин\n'
        '${values.map(_describe).join('\n')}');
  }

  void _addNumber(FuzzyNumber value) {
    final label = (_generated.length + 1).toString();
    final added = FuzzyNumber(
      label: label,
      points: value.points,
      k1: value.k1,
      k2: value.k2,
    );
    setState(() => _generated = [..._generated, added]);
    _record('В набор добавлена величина ${_describe(added)}');
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text('Величина $label добавлена в набор.')),
      );
  }

  Future<void> _configureCharts() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final settings = await showDialog<double>(
      context: context,
      builder: (context) => _ChartSettingsDialog(initial: _chartScale),
    );
    if (mounted && settings != null) {
      setState(() => _chartScale = settings);
    }
  }

  void _recordClusters(FuzzyClusterResult result) {
    final groups = result.members;
    _record('Кластеризация k-means по интервалам среза. '
        'α₁ = ${result.alpha}. Групп: ${groups.length}\n'
        '${List.generate(groups.length, (i) {
      final labels = groups[i].map((index) => _generated[index].label);
      return 'Кластер ${i + 1}: ${labels.join(', ')}';
    }).join('\n')}');
  }

  Future<void> _saveLog() async {
    setState(() => _saving = true);
    try {
      final path = await LogService.saveLog(List.of(_log));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Журнал сохранён: $path')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить журнал: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Нечёткие величины'),
          actions: [
            IconButton(
              tooltip: 'Настройки графиков',
              onPressed: _configureCharts,
              icon: const Icon(Icons.tune),
            ),
            IconButton(
              tooltip: 'Сохранить журнал',
              onPressed: _saving ? null : _saveLog,
              icon: const Icon(Icons.save_alt),
            ),
          ],
          bottom: TabBar(
            onTap: (index) {
              FocusManager.instance.primaryFocus?.unfocus();
              ScaffoldMessenger.of(context).clearSnackBars();
              setState(() => _page = index);
            },
            tabs: const [
              Tab(text: 'Величины и операции'),
              Tab(text: 'Набор и кластеры'),
            ],
          ),
        ),
        body: IndexedStack(
          index: _page,
          children: [
            _OperationsSection(
              chartScale: _chartScale,
              onAdded: _addNumber,
              onLog: _record,
            ),
            _DatasetPage(
              numbers: _generated,
              onGenerated: _setNumbers,
              onClustered: _recordClusters,
              chartScale: _chartScale,
            ),
          ],
        ),
      ),
    );
  }
}

String _describe(FuzzyNumber value) {
  return '${value.label}: k₁=${value.k1}, k₂=${value.k2}';
}

class _OperandEditor extends StatefulWidget {
  const _OperandEditor({
    required this.initial,
    required this.value,
    required this.chartScale,
    required this.onChanged,
    required this.onAdded,
  });

  final FuzzyNumber initial;
  final FuzzyNumber? value;
  final double chartScale;
  final ValueChanged<FuzzyNumber?> onChanged;
  final VoidCallback? onAdded;

  @override
  State<_OperandEditor> createState() => _OperandEditorState();
}

class _OperandEditorState extends State<_OperandEditor> {
  late final _k1 = TextEditingController(text: widget.initial.k1.toString());
  late final _k2 = TextEditingController(text: widget.initial.k2.toString());
  String? _error;

  @override
  void dispose() {
    _k1.dispose();
    _k2.dispose();
    super.dispose();
  }

  void _readValue(String _) {
    FuzzyNumber? value;
    String? error;
    try {
      value = FuzzyNumber.fromDistribution(
        label: widget.initial.label,
        k1: _readInt(_k1, 'k₁'),
        k2: _readInt(_k2, 'k₂'),
      );
    } catch (exception) {
      error = _message(exception);
    }
    setState(() => _error = error);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.initial.label;
    final value = widget.value;
    return _Section(
      title: 'Величина $label',
      children: [
        _Panel(
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Input(
                    label: 'k₁ ($label)',
                    controller: _k1,
                    width: 95,
                    onChanged: _readValue),
                _Input(
                    label: 'k₂ ($label)',
                    controller: _k2,
                    width: 95,
                    onChanged: _readValue),
                OutlinedButton(
                  onPressed: widget.onAdded,
                  child: Text('Добавить $label в набор'),
                ),
              ],
            ),
            if (_error != null) _ErrorText(_error!),
            if (value != null)
              MembershipChart(number: value, scale: widget.chartScale),
          ],
        ),
      ],
    );
  }
}

class _OperationsSection extends StatefulWidget {
  const _OperationsSection({
    required this.chartScale,
    required this.onAdded,
    required this.onLog,
  });

  final double chartScale;
  final ValueChanged<FuzzyNumber> onAdded;
  final ValueChanged<String> onLog;

  @override
  State<_OperationsSection> createState() => _OperationsSectionState();
}

class _OperationsSectionState extends State<_OperationsSection> {
  static final _initialA =
      FuzzyNumber.fromDistribution(label: 'A', k1: 6, k2: 10);
  static final _initialB =
      FuzzyNumber.fromDistribution(label: 'B', k1: 8, k2: 10);

  FuzzyNumber? _a = _initialA;
  FuzzyNumber? _b = _initialB;
  FuzzyOperation _operation = FuzzyOperation.add;
  FuzzyNumber? _result;
  bool _showFullResult = false;
  String? _comparison;
  String? _error;

  void _clearResult() {
    _result = null;
    _showFullResult = false;
    _comparison = null;
    _error = null;
  }

  void _add(FuzzyNumber? value) {
    if (value == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onAdded(value);
  }

  void _calculate() {
    final a = _a;
    final b = _b;
    if (a == null || b == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _clearResult();
      try {
        final result = FuzzyOperations.combine(a, b, _operation);
        _result = result;
        final samples =
            result.points.map((point) => '${point.x}\t${point.membership}');
        widget.onLog(
          'Операция ${result.label}\n${_describe(a)}\n${_describe(b)}\n'
          'Центроид результата: ${result.centroid}\nx\tμ(x)\n${samples.join('\n')}',
        );
      } catch (error) {
        _error = _message(error);
      }
    });
  }

  void _compare() {
    final a = _a;
    final b = _b;
    if (a == null || b == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final order = FuzzyOperations.compareByCentroid(a, b);
    final sign = switch (order) { < 0 => '<', > 0 => '>', _ => '=' };
    final comparison = '${a.label} $sign ${b.label} по центроиду. '
        '${a.label}: ${a.centroid.toStringAsPrecision(6)}, '
        '${b.label}: ${b.centroid.toStringAsPrecision(6)}';
    setState(() {
      _clearResult();
      _comparison = comparison;
    });
    widget.onLog('Сравнение. $comparison\n${_describe(a)}\n${_describe(b)}');
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final b = _b;
    final result = _result;
    final resultRange = result?.alphaCutBounds(0.02);
    return _Workspace(
      key: const PageStorageKey('values'),
      first: _OperandEditor(
        initial: _initialA,
        value: a,
        chartScale: widget.chartScale,
        onAdded: a == null ? null : () => _add(_a),
        onChanged: (value) => setState(() {
          _a = value;
          _clearResult();
        }),
      ),
      second: _OperandEditor(
        initial: _initialB,
        value: b,
        chartScale: widget.chartScale,
        onAdded: b == null ? null : () => _add(_b),
        onChanged: (value) => setState(() {
          _b = value;
          _clearResult();
        }),
      ),
      footer: _Section(
        title: 'Операции над величинами',
        children: [
          _Panel(
            children: [
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Арифметическая операция',
                  border: OutlineInputBorder(),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<FuzzyOperation>(
                    value: _operation,
                    isExpanded: true,
                    isDense: true,
                    items: const [
                      DropdownMenuItem(
                          value: FuzzyOperation.add,
                          child: Text('Сложение (+)')),
                      DropdownMenuItem(
                          value: FuzzyOperation.subtract,
                          child: Text('Вычитание (−)')),
                      DropdownMenuItem(
                          value: FuzzyOperation.multiply,
                          child: Text('Умножение (×)')),
                      DropdownMenuItem(
                          value: FuzzyOperation.divide,
                          child: Text('Деление (÷)')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _operation = value;
                        _clearResult();
                      });
                    },
                  ),
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: a == null || b == null ? null : _calculate,
                    child: const Text('Вычислить'),
                  ),
                  OutlinedButton(
                    onPressed: a == null || b == null ? null : _compare,
                    child: const Text('Сравнить'),
                  ),
                ],
              ),
              if (_error != null) _ErrorText(_error!),
              if (_comparison != null) Text(_comparison!),
            ],
          ),
          if (result != null)
            _Panel(
              children: [
                Text('Результат: ${result.label}'),
                MembershipChart(
                  number: result,
                  scale: widget.chartScale,
                  xRange: _showFullResult ? null : resultRange,
                ),
                if (resultRange != null &&
                    (resultRange.start > result.minX ||
                        resultRange.end < result.maxX))
                  TextButton(
                    onPressed: () =>
                        setState(() => _showFullResult = !_showFullResult),
                    child: Text(_showFullResult
                        ? 'Увеличить область μ(x) ≥ 0,02'
                        : 'Показать весь диапазон x'),
                  ),
                Text('Центроид: ${result.centroid.toStringAsPrecision(6)}'),
              ],
            ),
        ],
      ),
    );
  }
}

class _ChartSettingsDialog extends StatefulWidget {
  const _ChartSettingsDialog({required this.initial});

  final double initial;

  @override
  State<_ChartSettingsDialog> createState() => _ChartSettingsDialogState();
}

class _ChartSettingsDialogState extends State<_ChartSettingsDialog> {
  late double _scale = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Настройки графиков'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Высота графиков · ${(_scale * 100).round()}%'),
          Slider(
            value: _scale,
            min: 0.75,
            max: 2,
            divisions: 5,
            label: '${(_scale * 100).round()}%',
            onChanged: (value) => setState(() => _scale = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_scale),
          child: const Text('Применить'),
        ),
      ],
    );
  }
}

class _DatasetPage extends StatefulWidget {
  const _DatasetPage({
    required this.numbers,
    required this.onGenerated,
    required this.onClustered,
    required this.chartScale,
  });

  final List<FuzzyNumber> numbers;
  final ValueChanged<List<FuzzyNumber>> onGenerated;
  final ValueChanged<FuzzyClusterResult> onClustered;
  final double chartScale;

  @override
  State<_DatasetPage> createState() => _DatasetPageState();
}

class _DatasetPageState extends State<_DatasetPage> {
  final _alpha1 = TextEditingController(text: '0,5');
  FuzzyClusterResult? _clusters;

  @override
  void dispose() {
    _alpha1.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _DatasetPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.numbers != widget.numbers) _clusters = null;
  }

  @override
  Widget build(BuildContext context) {
    return _Workspace(
      key: const PageStorageKey('dataset'),
      first: _GeneratorSection(onGenerated: widget.onGenerated),
      second: _ClusteringSection(
        numbers: widget.numbers,
        alpha: _alpha1,
        onChanged: (result) {
          setState(() => _clusters = result);
          if (result != null) widget.onClustered(result);
        },
      ),
      footer: widget.numbers.isEmpty
          ? null
          : _DatasetChart(
              numbers: widget.numbers,
              clusters: _clusters,
              alpha1: _readAlpha(_alpha1),
              chartScale: widget.chartScale,
            ),
    );
  }
}

class _GeneratorSection extends StatefulWidget {
  const _GeneratorSection({required this.onGenerated});

  final ValueChanged<List<FuzzyNumber>> onGenerated;

  @override
  State<_GeneratorSection> createState() => _GeneratorSectionState();
}

class _GeneratorSectionState extends State<_GeneratorSection> {
  final _count = TextEditingController(text: '150');
  final _k1 = TextEditingController(text: '6');
  final _maxK1 = TextEditingController(text: '12');
  final _k2 = TextEditingController(text: '10');
  final _maxK2 = TextEditingController(text: '16');
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    _k1.dispose();
    _maxK1.dispose();
    _k2.dispose();
    _maxK2.dispose();
    super.dispose();
  }

  void _generate() {
    try {
      final values = FuzzyGenerator.generate(
        count: _readInt(_count, 'Количество'),
        k1: _readInt(_k1, 'k₁ от'),
        maxK1: _readInt(_maxK1, 'k₁ до'),
        k2: _readInt(_k2, 'k₂ от'),
        maxK2: _readInt(_maxK2, 'k₂ до'),
      );
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onGenerated(values);
      setState(() => _error = null);
    } catch (error) {
      setState(() => _error = _message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Набор величин',
      children: [
        _Panel(
          children: [
            _Input(
              label: 'Количество (100–300)',
              controller: _count,
              width: 185,
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Input(label: 'k₁ от', controller: _k1, width: 100),
                _Input(label: 'k₁ до', controller: _maxK1, width: 100),
              ],
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Input(label: 'k₂ от', controller: _k2, width: 100),
                _Input(label: 'k₂ до', controller: _maxK2, width: 100),
              ],
            ),
            FilledButton(
                onPressed: _generate, child: const Text('Сгенерировать набор')),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
      ],
    );
  }
}

enum _DatasetView { original, firstCut, secondFilter }

typedef _CutMetrics = ({
  double left,
  double right,
  double width,
  double midpoint,
  double product,
});

class _DatasetChart extends StatefulWidget {
  const _DatasetChart({
    required this.numbers,
    required this.clusters,
    required this.alpha1,
    required this.chartScale,
  });

  final List<FuzzyNumber> numbers;
  final FuzzyClusterResult? clusters;
  final double? alpha1;
  final double chartScale;

  @override
  State<_DatasetChart> createState() => _DatasetChartState();
}

class _DatasetChartState extends State<_DatasetChart> {
  final _alpha2 = TextEditingController(text: '0,75');
  _DatasetView _view = _DatasetView.original;
  int _shownCluster = -1;

  @override
  void didUpdateWidget(covariant _DatasetChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clusters != widget.clusters) _shownCluster = -1;
  }

  @override
  void dispose() {
    _alpha2.dispose();
    super.dispose();
  }

  Map<FuzzyNumber, _CutMetrics> _measureCuts(double alpha) {
    final metrics = <FuzzyNumber, _CutMetrics>{};
    for (final number in widget.numbers) {
      final bounds = number.alphaCutBounds(alpha);
      if (bounds == null) continue;
      final left = bounds.start;
      final right = bounds.end;
      final width = right - left;
      final midpoint = (left + right) / 2;
      metrics[number] = (
        left: left,
        right: right,
        width: width,
        midpoint: midpoint,
        product: width * midpoint,
      );
    }
    return metrics;
  }

  List<DataCell> _metricCells(_CutMetrics? metrics, double? ratio) {
    return [
      for (final value in [
        metrics?.left,
        metrics?.right,
        metrics?.width,
        metrics?.midpoint,
        metrics?.product,
        ratio,
      ])
        DataCell(Text(value?.toStringAsPrecision(6) ?? '—')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final numbers = widget.numbers;
    final groups = widget.clusters?.members;
    final selecting = _view != _DatasetView.original;
    final alpha1 = widget.alpha1;
    final alpha2 = _readAlpha(_alpha2);
    final metrics = selecting && alpha1 != null ? _measureCuts(alpha1) : null;
    final pMax = metrics?.values.fold<double>(
            0, (max, cut) => cut.product > max ? cut.product : max) ??
        0;
    final ratios = <FuzzyNumber, double>{
      if (metrics != null)
        for (final entry in metrics.entries)
          entry.key: pMax == 0 ? 0.0 : entry.value.product / pMax,
    };
    final passed = metrics != null && alpha2 != null
        ? {
            for (final entry in ratios.entries)
              if (entry.value > alpha2) entry.key
          }
        : null;
    final cutoff = selecting ? alpha1 : null;
    final curves = groups == null
        ? [for (final number in numbers) MembershipCurve(number)]
        : [
            for (var i = 0; i < groups.length; i++)
              if (_shownCluster == -1 || _shownCluster == i)
                for (final index in groups[i])
                  MembershipCurve(numbers[index], color: _clusterColor(i)),
          ];
    final visibleCurves = _view == _DatasetView.secondFilter && passed != null
        ? curves.where((curve) => passed.contains(curve.number)).toList()
        : curves;

    return _Section(
      title: 'График функций принадлежности',
      children: [
        _Panel(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (view, label) in const [
                  (_DatasetView.original, 'Исходные кривые'),
                  (_DatasetView.firstCut, 'Этап 1 (α₁)'),
                  (_DatasetView.secondFilter, 'Этап 2 (α₂)'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _view == view,
                    onSelected: (_) => setState(() => _view = view),
                  ),
              ],
            ),
            if (selecting)
              _Input(
                key: const PageStorageKey('dataset-alpha-2'),
                label: 'Порог α₂',
                controller: _alpha2,
                width: 110,
                decimal: true,
                onChanged: (_) => setState(() {}),
              ),
            if (selecting && alpha2 == null)
              const _ErrorText('Введите α₂ от 0 до 1.'),
            if (groups != null) ...[
              Text('Кластеров: ${groups.length}'),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Кривые на графике',
                  border: OutlineInputBorder(),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _shownCluster,
                    isExpanded: true,
                    isDense: true,
                    items: [
                      const DropdownMenuItem(
                          value: -1, child: Text('Все кластеры')),
                      for (var i = 0; i < groups.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Row(
                            children: [
                              Icon(Icons.circle,
                                  size: 10, color: _clusterColor(i)),
                              const SizedBox(width: 8),
                              Text('Кластер ${i + 1}'),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _shownCluster = value);
                    },
                  ),
                ),
              ),
            ],
            if (cutoff != null) Text('Срез · μ(x) ≥ $cutoff'),
            if (passed != null)
              Text('pmax = ${pMax.toStringAsPrecision(6)} · '
                  'p/pmax > $alpha2 · прошло ${passed.length} из ${numbers.length}'),
            if (selecting && cutoff == null)
              const Text('Исходные кривые до ввода уровня среза'),
            if (visibleCurves.isEmpty)
              const Text('Нет кривых, прошедших отбор, для текущего показа.'),
            MembershipChart.clustered(
              key: const ValueKey('dataset-membership-chart'),
              scale: widget.chartScale,
              curves: visibleCurves,
              minimumMembership: cutoff,
            ),
            if (groups != null)
              ExpansionTile(
                key: const PageStorageKey('cluster-members'),
                title: const Text('Состав кластеров'),
                tilePadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < groups.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text('Кластер ${i + 1} (${groups[i].length}): '
                          '${groups[i].map((index) => numbers[index].label).join(', ')}'),
                    ),
                ],
              ),
          ],
        ),
        _Panel(
          children: [
            ExpansionTile(
              key: const PageStorageKey<String>('number-set-expanded'),
              title: Text('Величин в наборе: ${numbers.length}'),
              tilePadding: EdgeInsets.zero,
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  key: const PageStorageKey<String>('number-table-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 20,
                    columns: [
                      ...const [
                        DataColumn(label: Text('Величина')),
                        DataColumn(label: Text('k₁'), numeric: true),
                        DataColumn(label: Text('k₂'), numeric: true),
                        DataColumn(label: Text('Центроид'), numeric: true),
                      ],
                      if (metrics != null) ...const [
                        DataColumn(label: Text('A'), numeric: true),
                        DataColumn(label: Text('B'), numeric: true),
                        DataColumn(label: Text('l'), numeric: true),
                        DataColumn(label: Text('m'), numeric: true),
                        DataColumn(label: Text('p'), numeric: true),
                        DataColumn(label: Text('p/pmax'), numeric: true),
                      ],
                      if (passed != null)
                        const DataColumn(label: Text('Прошла отбор')),
                    ],
                    rows: [
                      for (final number in numbers)
                        DataRow(cells: [
                          DataCell(Text(number.label)),
                          DataCell(Text('${number.k1}')),
                          DataCell(Text('${number.k2}')),
                          DataCell(
                              Text(number.centroid.toStringAsPrecision(6))),
                          if (metrics != null)
                            ..._metricCells(metrics[number], ratios[number]),
                          if (passed != null)
                            DataCell(
                                Text(passed.contains(number) ? 'Да' : 'Нет')),
                        ]),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ClusteringSection extends StatefulWidget {
  const _ClusteringSection({
    required this.numbers,
    required this.alpha,
    required this.onChanged,
  });

  final List<FuzzyNumber> numbers;
  final TextEditingController alpha;
  final ValueChanged<FuzzyClusterResult?> onChanged;

  @override
  State<_ClusteringSection> createState() => _ClusteringSectionState();
}

class _ClusteringSectionState extends State<_ClusteringSection> {
  final _count = TextEditingController(text: '3');
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ClusteringSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.numbers != widget.numbers) {
      _error = null;
    }
  }

  void _cluster() {
    final alpha = _readAlpha(widget.alpha);
    if (alpha == null) return;
    try {
      final result = FuzzyClusterer.cluster(
        widget.numbers,
        alpha: alpha,
        clusterCount: _readInt(_count, 'Количество кластеров'),
      );
      setState(() => _error = null);
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onChanged(result);
    } catch (error) {
      setState(() => _error = _message(error));
      widget.onChanged(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alpha = _readAlpha(widget.alpha);
    return _Section(
      title: 'Кластерный анализ',
      children: [
        _Panel(
          children: [
            const Text('Евклидово расстояние между границами интервалов среза'),
            _Input(
              key: const PageStorageKey('dataset-alpha-1'),
              label: 'Уровень α₁',
              controller: widget.alpha,
              width: 110,
              decimal: true,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
                widget.onChanged(null);
              },
            ),
            if (alpha == null) const _ErrorText('Введите α₁ от 0 до 1.'),
            _Input(
              label: 'Количество кластеров',
              controller: _count,
              width: 200,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
                widget.onChanged(null);
              },
            ),
            FilledButton(
              onPressed:
                  widget.numbers.isEmpty || alpha == null ? null : _cluster,
              child: const Text('Выполнить кластеризацию'),
            ),
            if (widget.numbers.isEmpty)
              const Text('Сгенерируйте набор или добавьте величины A и B.'),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
      ],
    );
  }
}

Color _clusterColor(int index) {
  return HSVColor.fromAHSV(0.85, (222 + index * 137.508) % 360, 0.78, 0.72)
      .toColor();
}

int _readInt(TextEditingController controller, String label) {
  final value = int.tryParse(controller.text.trim());
  if (value == null) {
    throw FormatException('Введите целое число в поле «$label».');
  }
  return value;
}

double? _readAlpha(TextEditingController controller) {
  final value = double.tryParse(controller.text.trim().replaceAll(',', '.'));
  return value != null && value >= 0 && value <= 1 ? value : null;
}

String _message(Object error) {
  return switch (error) {
    FormatException(:final message) => message,
    ArgumentError(:final message) => message.toString(),
    StateError(:final message) => message,
    _ => error.toString(),
  };
}

class _Workspace extends StatelessWidget {
  const _Workspace({
    super.key,
    required this.first,
    required this.second,
    this.footer,
  });

  final Widget first;
  final Widget second;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const padding = 16.0;
            const gap = 16.0;
            final available = constraints.maxWidth - padding * 2;
            final width = available >= 760 ? (available - gap) / 2 : available;
            return SingleChildScrollView(
              key: PageStorageKey(key),
              primary: false,
              padding: const EdgeInsets.all(padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(width: width, child: first),
                      SizedBox(width: width, child: second),
                    ],
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: gap),
                    footer!,
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ...children,
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    super.key,
    required this.label,
    required this.controller,
    this.width = 140,
    this.decimal = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final double width;
  final bool decimal;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(message,
        style: TextStyle(color: Theme.of(context).colorScheme.error));
  }
}
