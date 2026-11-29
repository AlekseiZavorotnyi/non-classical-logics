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
  final _manual = [
    FuzzyNumber.fromDistribution(label: 'A', k1: 6, k2: 10),
    FuzzyNumber.fromDistribution(label: 'B', k1: 6, k2: 10, scale: 1.5),
  ];
  final _log = ['Журнал. Вариант 11 — Z-распределение Фишера'];
  List<FuzzyNumber> _generated = [];
  int _nextManualId = 1;
  int _page = 0;
  bool _saving = false;

  void _record(String message) {
    _log.add('[${DateTime.now().toIso8601String()}] $message');
  }

  void _assign(int index, FuzzyNumber value) {
    setState(() => _manual[index] = value);
    _record('Присвоена величина ${_describe(value)}');
  }

  void _setNumbers(List<FuzzyNumber> values) {
    setState(() => _generated = values);
    _record('Сгенерирован набор из ${values.length} величин\n'
        '${values.map(_describe).join('\n')}');
  }

  void _addNumber(FuzzyNumber value) {
    final label = 'M${_nextManualId.toString().padLeft(3, '0')}';
    final added = FuzzyNumber(
      label: label,
      points: value.points,
      k1: value.k1,
      k2: value.k2,
      scale: value.scale,
    );
    setState(() {
      _nextManualId++;
      _generated = [..._generated, added];
    });
    _record('В набор добавлена величина ${_describe(added)}');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Величина $label добавлена в набор.')),
    );
  }

  void _recordClusters(FuzzyClusterResult result) {
    final groups = result.members;
    final criterion = _criterionLabel(result.criterion);
    _record(
        'Кластеризация k-means. Критерий: $criterion. Групп: ${groups.length}\n'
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
          title: const Text('Нечёткие величины · вариант 11'),
          actions: [
            IconButton(
              tooltip: 'Сохранить журнал',
              onPressed: _saving ? null : _saveLog,
              icon: const Icon(Icons.save_alt),
            ),
          ],
          bottom: TabBar(
            onTap: (index) {
              FocusManager.instance.primaryFocus?.unfocus();
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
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
            _Workspace(
              key: const PageStorageKey('values'),
              first: _DistributionSection(
                numbers: _manual,
                onAssigned: _assign,
                onAdded: _generated.isEmpty ? null : _addNumber,
              ),
              second: _OperationsSection(
                numbers: [..._manual, ..._generated],
                onLog: _record,
              ),
            ),
            _Workspace(
              key: const PageStorageKey('dataset'),
              first: _GeneratorSection(
                  numbers: _generated, onGenerated: _setNumbers),
              second: _ClusteringSection(
                  numbers: _generated, onClustered: _recordClusters),
            ),
          ],
        ),
      ),
    );
  }
}

String _describe(FuzzyNumber value) {
  return '${value.label}: k₁=${value.k1}, k₂=${value.k2}, масштаб=${value.scale}';
}

class _DistributionSection extends StatefulWidget {
  const _DistributionSection({
    required this.numbers,
    required this.onAssigned,
    required this.onAdded,
  });

  final List<FuzzyNumber> numbers;
  final void Function(int, FuzzyNumber) onAssigned;
  final ValueChanged<FuzzyNumber>? onAdded;

  @override
  State<_DistributionSection> createState() => _DistributionSectionState();
}

class _DistributionSectionState extends State<_DistributionSection> {
  final _k1 = TextEditingController();
  final _k2 = TextEditingController();
  final _scale = TextEditingController();
  int _selected = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadParameters();
  }

  @override
  void dispose() {
    _k1.dispose();
    _k2.dispose();
    _scale.dispose();
    super.dispose();
  }

  void _loadParameters() {
    final number = widget.numbers[_selected];
    _k1.text = number.k1.toString();
    _k2.text = number.k2.toString();
    _scale.text = number.scale.toString();
  }

  FuzzyNumber _readValue() {
    final scale = double.tryParse(_scale.text.trim().replaceAll(',', '.'));
    if (scale == null) {
      throw const FormatException('Введите числовой масштаб.');
    }
    return FuzzyNumber.fromDistribution(
      label: widget.numbers[_selected].label,
      k1: _readInt(_k1, 'k₁'),
      k2: _readInt(_k2, 'k₂'),
      scale: scale,
    );
  }

  void _submit(ValueChanged<FuzzyNumber> action) {
    try {
      action(_readValue());
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _error = null);
    } catch (error) {
      setState(() => _error = _message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.numbers[_selected];
    return _Section(
      title: 'Z-распределение Фишера',
      children: [
        _Panel(
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Величина A')),
                ButtonSegment(value: 1, label: Text('Величина B')),
              ],
              selected: {_selected},
              onSelectionChanged: (values) {
                setState(() {
                  _selected = values.single;
                  _error = null;
                });
                _loadParameters();
              },
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Input(label: 'k₁', controller: _k1, width: 105),
                _Input(label: 'k₂', controller: _k2, width: 105),
                _Input(label: 'Масштаб', controller: _scale, decimal: true),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () =>
                      _submit((value) => widget.onAssigned(_selected, value)),
                  child: const Text('Присвоить величину'),
                ),
                OutlinedButton(
                  onPressed: widget.onAdded == null
                      ? null
                      : () => _submit(widget.onAdded!),
                  child: const Text('Добавить в набор'),
                ),
              ],
            ),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
        _Panel(
          children: [
            Text('Функция принадлежности ${value.label}'),
            Text(_describe(value)),
            MembershipChart(points: value.points),
            Text('Центроид: ${value.centroid.toStringAsPrecision(6)}'),
          ],
        ),
      ],
    );
  }
}

class _OperationsSection extends StatefulWidget {
  const _OperationsSection({required this.numbers, required this.onLog});

  final List<FuzzyNumber> numbers;
  final ValueChanged<String> onLog;

  @override
  State<_OperationsSection> createState() => _OperationsSectionState();
}

class _OperationsSectionState extends State<_OperationsSection> {
  int _first = 0;
  int _second = 1;
  FuzzyOperation _operation = FuzzyOperation.add;
  FuzzyNumber? _result;
  String? _comparison;
  String? _error;

  @override
  void didUpdateWidget(covariant _OperationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFirst = oldWidget.numbers[_first];
    final oldSecond = oldWidget.numbers[_second];
    if (_first >= widget.numbers.length) _first = 0;
    if (_second >= widget.numbers.length) _second = 1;
    if (oldFirst != widget.numbers[_first] ||
        oldSecond != widget.numbers[_second]) {
      _clearResult();
    }
  }

  void _clearResult() {
    _result = null;
    _comparison = null;
    _error = null;
  }

  void _calculate() {
    final a = widget.numbers[_first];
    final b = widget.numbers[_second];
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
    final a = widget.numbers[_first];
    final b = widget.numbers[_second];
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

  Widget _operand(String label, int selected, ValueChanged<int> onChanged) {
    return InputDecorator(
      decoration:
          InputDecoration(labelText: label, border: const OutlineInputBorder()),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: selected,
          isExpanded: true,
          isDense: true,
          items: [
            for (var i = 0; i < widget.numbers.length; i++)
              DropdownMenuItem(
                value: i,
                child: Text(_describe(widget.numbers[i]),
                    overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              onChanged(value);
              _clearResult();
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return _Section(
      title: 'Операции над величинами',
      children: [
        _Panel(
          children: [
            _operand('Первая величина', _first, (value) => _first = value),
            _operand('Вторая величина', _second, (value) => _second = value),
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
                        value: FuzzyOperation.add, child: Text('Сложение (+)')),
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
                    onPressed: _calculate, child: const Text('Вычислить')),
                OutlinedButton(
                    onPressed: _compare, child: const Text('Сравнить')),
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
              MembershipChart(points: result.points),
              Text('Центроид: ${result.centroid.toStringAsPrecision(6)}'),
            ],
          ),
      ],
    );
  }
}

class _GeneratorSection extends StatefulWidget {
  const _GeneratorSection({required this.numbers, required this.onGenerated});

  final List<FuzzyNumber> numbers;
  final ValueChanged<List<FuzzyNumber>> onGenerated;

  @override
  State<_GeneratorSection> createState() => _GeneratorSectionState();
}

class _GeneratorSectionState extends State<_GeneratorSection> {
  final _count = TextEditingController(text: '150');
  final _k1 = TextEditingController(text: '6');
  final _k2 = TextEditingController(text: '10');
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    _k1.dispose();
    _k2.dispose();
    super.dispose();
  }

  void _generate() {
    try {
      final values = FuzzyGenerator.generate(
        count: _readInt(_count, 'Количество'),
        k1: _readInt(_k1, 'k₁'),
        k2: _readInt(_k2, 'k₂'),
      );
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
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Input(
                    label: 'Количество (100–300)',
                    controller: _count,
                    width: 185),
                _Input(label: 'k₁', controller: _k1, width: 105),
                _Input(label: 'k₂', controller: _k2, width: 105),
              ],
            ),
            FilledButton(
                onPressed: _generate, child: const Text('Сгенерировать набор')),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
        if (widget.numbers.isNotEmpty)
          _Panel(children: [_NumberSet(numbers: widget.numbers)]),
      ],
    );
  }
}

class _NumberSet extends StatefulWidget {
  const _NumberSet({required this.numbers});

  final List<FuzzyNumber> numbers;

  @override
  State<_NumberSet> createState() => _NumberSetState();
}

class _NumberSetState extends State<_NumberSet> {
  final _alpha = TextEditingController(text: '0,5');
  final _percent = TextEditingController(text: '50');
  ({double alpha, double percent})? _filter;
  String? _error;

  @override
  void dispose() {
    _alpha.dispose();
    _percent.dispose();
    super.dispose();
  }

  void _applyFilter() {
    final alpha = double.tryParse(_alpha.text.trim().replaceAll(',', '.'));
    final percent = double.tryParse(_percent.text.trim().replaceAll(',', '.'));
    if (alpha == null || !alpha.isFinite || alpha <= 0 || alpha > 1) {
      setState(() => _error = 'Укажите уровень 0 < α ≤ 1.');
      return;
    }
    if (percent == null || !percent.isFinite || percent < 0 || percent > 100) {
      setState(() => _error = 'Укажите процент от 0 до 100.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _filter = (alpha: alpha, percent: percent);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final numbers = widget.numbers;
    final filter = _filter;
    final widths = filter == null
        ? null
        : numbers.map((number) => number.alphaCutWidth(filter.alpha)).toList();
    final maxWidth =
        widths?.fold(0.0, (max, width) => width > max ? width : max) ?? 0.0;
    final threshold = maxWidth * ((filter?.percent ?? 0) / 100);
    final visible = [
      for (var i = 0; i < numbers.length; i++)
        if (widths == null || widths[i] > threshold) i,
    ];

    return ExpansionTile(
      key: const PageStorageKey<String>('number-set-expanded'),
      title: Text('Величин в наборе: ${numbers.length}'),
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Фильтр по ширине α-среза',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Input(
                key: const PageStorageKey<String>('number-set-alpha'),
                label: 'Уровень α',
                controller: _alpha,
                width: 110,
                decimal: true),
            _Input(
                key: const PageStorageKey<String>('number-set-percent'),
                label: '% от максимума',
                controller: _percent,
                width: 145,
                decimal: true),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
                onPressed: _applyFilter, child: const Text('Применить фильтр')),
            if (filter != null)
              TextButton(
                onPressed: () => setState(() {
                  _filter = null;
                  _error = null;
                }),
                child: const Text('Сбросить фильтр'),
              ),
          ],
        ),
        if (_error != null) _ErrorText(_error!),
        if (filter != null) ...[
          const SizedBox(height: 8),
          Text('Найдено: ${visible.length} из ${numbers.length}'),
          Text(
              'α = ${filter.alpha} · максимум: ${maxWidth.toStringAsPrecision(6)}'
              ' · порог (${filter.percent}%): ${threshold.toStringAsPrecision(6)}'),
        ],
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Нет величин с шириной α-среза выше порога.'),
          )
        else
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
                  DataColumn(label: Text('Масштаб'), numeric: true),
                  DataColumn(label: Text('Центроид'), numeric: true),
                ],
                if (widths != null)
                  const DataColumn(
                      label: Text('Ширина α-среза'), numeric: true),
              ],
              rows: [
                for (final i in visible)
                  DataRow(cells: [
                    DataCell(Text(numbers[i].label)),
                    DataCell(Text('${numbers[i].k1}')),
                    DataCell(Text('${numbers[i].k2}')),
                    DataCell(Text(numbers[i].scale!.toStringAsPrecision(6))),
                    DataCell(Text(numbers[i].centroid.toStringAsPrecision(6))),
                    if (widths != null)
                      DataCell(Text(widths[i].toStringAsPrecision(6))),
                  ]),
              ],
            ),
          ),
      ],
    );
  }
}

String _criterionLabel(FuzzyClusterCriterion criterion) {
  return switch (criterion) {
    FuzzyClusterCriterion.profile => 'По профилю принадлежности',
    FuzzyClusterCriterion.centroid => 'По центроиду',
  };
}

class _ClusteringSection extends StatefulWidget {
  const _ClusteringSection({required this.numbers, required this.onClustered});

  final List<FuzzyNumber> numbers;
  final ValueChanged<FuzzyClusterResult> onClustered;

  @override
  State<_ClusteringSection> createState() => _ClusteringSectionState();
}

class _ClusteringSectionState extends State<_ClusteringSection> {
  final _count = TextEditingController(text: '3');
  FuzzyClusterCriterion _criterion = FuzzyClusterCriterion.profile;
  FuzzyClusterResult? _result;
  int _shownCluster = -1;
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
      _result = null;
      _error = null;
    }
  }

  void _cluster() {
    try {
      final result = FuzzyClusterer.cluster(
        widget.numbers,
        criterion: _criterion,
        clusterCount: _readInt(_count, 'Количество кластеров'),
      );
      setState(() {
        _result = result;
        _shownCluster = -1;
        _error = null;
      });
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onClustered(result);
    } catch (error) {
      setState(() {
        _result = null;
        _error = _message(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final groups = result?.members;
    return _Section(
      title: 'Кластерный анализ',
      children: [
        _Panel(
          children: [
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Критерий',
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<FuzzyClusterCriterion>(
                  value: _criterion,
                  isExpanded: true,
                  isDense: true,
                  items: [
                    for (final criterion in FuzzyClusterCriterion.values)
                      DropdownMenuItem(
                        value: criterion,
                        child: Text(_criterionLabel(criterion)),
                      ),
                  ],
                  onChanged: (criterion) {
                    if (criterion == null || criterion == _criterion) return;
                    setState(() {
                      _criterion = criterion;
                      _result = null;
                      _error = null;
                    });
                  },
                ),
              ),
            ),
            _Input(
              label: 'Количество кластеров',
              controller: _count,
              width: 200,
              onChanged: (_) {
                if (_result == null && _error == null) return;
                setState(() {
                  _result = null;
                  _error = null;
                });
              },
            ),
            FilledButton(
              onPressed: widget.numbers.isEmpty ? null : _cluster,
              child: const Text('Выполнить кластеризацию'),
            ),
            if (widget.numbers.isEmpty)
              const Text('Сначала сгенерируйте набор величин.'),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
        if (groups != null)
          _Panel(
            children: [
              Text('Кластеров: ${groups.length}'),
              Text('График функций принадлежности',
                  style: Theme.of(context).textTheme.titleSmall),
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
              MembershipChart.clustered(
                key: const ValueKey('cluster-membership-chart'),
                curves: [
                  for (var i = 0; i < groups.length; i++)
                    if (_shownCluster == -1 || _shownCluster == i)
                      for (final index in groups[i])
                        MembershipCurve(widget.numbers[index].points,
                            color: _clusterColor(i)),
                ],
              ),
              Text(result!.criterion == FuzzyClusterCriterion.profile
                  ? 'На диаграмме профили показаны по их центроидам.'
                  : 'Каждая точка соответствует одной величине.'),
              _ClusterChart(
                centroids:
                    widget.numbers.map((value) => value.centroid).toList(),
                groups: groups,
              ),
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
                          '${groups[i].map((index) => widget.numbers[index].label).join(', ')}'),
                    ),
                ],
              ),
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

class _ClusterChart extends StatelessWidget {
  const _ClusterChart({required this.centroids, required this.groups});

  final List<double> centroids;
  final List<List<int>> groups;

  @override
  Widget build(BuildContext context) {
    final sorted = [...centroids]..sort();
    final minimum = sorted.first;
    final maximum = sorted.last;
    final extent = maximum - minimum;
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelSmall;
    return Semantics(
      key: const ValueKey('cluster-chart'),
      container: true,
      excludeSemantics: true,
      image: true,
      label: 'Диаграмма кластеров по центроидам',
      child: Column(
        children: [
          for (var i = 0; i < groups.length; i++)
            Row(
              children: [
                SizedBox(width: 28, child: Text('${i + 1}', style: labelStyle)),
                Expanded(
                  child: SizedBox(
                    height: 28,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Center(
                          child: Divider(
                            height: 1,
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        for (var j = 0; j < groups[i].length; j++)
                          Align(
                            alignment: Alignment(
                              extent == 0
                                  ? 0.0
                                  : 2.0 *
                                          ((centroids[groups[i][j]] - minimum) /
                                              extent) -
                                      1.0,
                              ((j % 5) - 2) * 0.24,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _clusterColor(i),
                              ),
                              child: const SizedBox.square(dimension: 6),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(left: 28, top: 4),
            child: extent == 0
                ? Text(minimum.toStringAsPrecision(4), style: labelStyle)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(minimum.toStringAsPrecision(4), style: labelStyle),
                      Text(maximum.toStringAsPrecision(4), style: labelStyle),
                    ],
                  ),
          ),
          Text('Центроид', style: labelStyle),
        ],
      ),
    );
  }
}

int _readInt(TextEditingController controller, String label) {
  final value = int.tryParse(controller.text.trim());
  if (value == null) {
    throw FormatException('Введите целое число в поле «$label».');
  }
  return value;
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
  const _Workspace({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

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
            return ListView(
              key: PageStorageKey(key),
              primary: false,
              padding: const EdgeInsets.all(padding),
              children: [
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    SizedBox(width: width, child: first),
                    SizedBox(width: width, child: second),
                  ],
                ),
              ],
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
