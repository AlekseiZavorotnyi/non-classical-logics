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
  FuzzyClusterResult? _clusters;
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
    setState(() {
      _generated = values;
      _clusters = null;
    });
    _record('Сгенерирован набор из ${values.length} величин\n'
        '${values.map(_describe).join('\n')}');
  }

  void _setClusters(FuzzyClusterResult result) {
    setState(() => _clusters = result);
    final groups = result.members;
    _record('Кластеризация k-means. Групп: ${groups.length}\n'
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Нечёткие величины · вариант 11'),
        actions: [
          IconButton(
            tooltip: 'Сохранить журнал',
            onPressed: _saving ? null : _saveLog,
            icon: const Icon(Icons.save_alt),
          ),
        ],
      ),
      body: IndexedStack(
        index: _page,
        children: [
          DistributionPage(numbers: _manual, onAssigned: _assign),
          OperationsPage(numbers: [..._manual, ..._generated], onLog: _record),
          GeneratorPage(numbers: _generated, onGenerated: _setNumbers),
          ClusteringPage(
            numbers: _generated,
            result: _clusters,
            onClustered: _setClusters,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _page,
        onDestinationSelected: (index) => setState(() => _page = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.show_chart), label: 'Величины'),
          NavigationDestination(
              icon: Icon(Icons.calculate_outlined), label: 'Операции'),
          NavigationDestination(
              icon: Icon(Icons.auto_awesome), label: 'Генерация'),
          NavigationDestination(
              icon: Icon(Icons.hub_outlined), label: 'Кластеры'),
        ],
      ),
    );
  }
}

String _describe(FuzzyNumber value) {
  return '${value.label}: k₁=${value.k1}, k₂=${value.k2}, масштаб=${value.scale}';
}

class DistributionPage extends StatefulWidget {
  const DistributionPage({
    super.key,
    required this.numbers,
    required this.onAssigned,
  });

  final List<FuzzyNumber> numbers;
  final void Function(int, FuzzyNumber) onAssigned;

  @override
  State<DistributionPage> createState() => _DistributionPageState();
}

class _DistributionPageState extends State<DistributionPage> {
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

  void _assign() {
    try {
      final scale = double.tryParse(_scale.text.trim().replaceAll(',', '.'));
      if (scale == null) {
        throw const FormatException('Введите числовой масштаб.');
      }
      final value = FuzzyNumber.fromDistribution(
        label: widget.numbers[_selected].label,
        k1: _readInt(_k1, 'k₁'),
        k2: _readInt(_k2, 'k₂'),
        scale: scale,
      );
      widget.onAssigned(_selected, value);
      setState(() => _error = null);
    } catch (error) {
      setState(() => _error = _message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.numbers[_selected];
    return _PageFrame(
      children: [
        Text('Z-распределение Фишера',
            style: Theme.of(context).textTheme.headlineSmall),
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
            FilledButton(
                onPressed: _assign, child: const Text('Присвоить величину')),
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

class OperationsPage extends StatefulWidget {
  const OperationsPage({super.key, required this.numbers, required this.onLog});

  final List<FuzzyNumber> numbers;
  final ValueChanged<String> onLog;

  @override
  State<OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<OperationsPage> {
  int _first = 0;
  int _second = 1;
  FuzzyOperation _operation = FuzzyOperation.add;
  FuzzyNumber? _result;
  String? _comparison;
  String? _error;

  @override
  void didUpdateWidget(covariant OperationsPage oldWidget) {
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
    return _PageFrame(
      children: [
        Text('Операции над величинами',
            style: Theme.of(context).textTheme.headlineSmall),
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

class GeneratorPage extends StatefulWidget {
  const GeneratorPage(
      {super.key, required this.numbers, required this.onGenerated});

  final List<FuzzyNumber> numbers;
  final ValueChanged<List<FuzzyNumber>> onGenerated;

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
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
    return _PageFrame(
      children: [
        Text('Генерация набора',
            style: Theme.of(context).textTheme.headlineSmall),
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
          _Panel(
            children: [
              Text('Создано величин: ${widget.numbers.length}'),
              Text(
                  'k₁ = ${widget.numbers.first.k1}, k₂ = ${widget.numbers.first.k2}'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Величина')),
                    DataColumn(label: Text('Масштаб'), numeric: true),
                    DataColumn(label: Text('Центроид'), numeric: true),
                  ],
                  rows: [
                    for (final value in widget.numbers)
                      DataRow(
                        cells: [
                          DataCell(Text(value.label)),
                          DataCell(Text(value.scale!.toStringAsPrecision(6))),
                          DataCell(Text(value.centroid.toStringAsPrecision(6))),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class ClusteringPage extends StatefulWidget {
  const ClusteringPage({
    super.key,
    required this.numbers,
    required this.result,
    required this.onClustered,
  });

  final List<FuzzyNumber> numbers;
  final FuzzyClusterResult? result;
  final ValueChanged<FuzzyClusterResult> onClustered;

  @override
  State<ClusteringPage> createState() => _ClusteringPageState();
}

class _ClusteringPageState extends State<ClusteringPage> {
  final _count = TextEditingController(text: '3');
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ClusteringPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.numbers != widget.numbers) _error = null;
  }

  void _cluster() {
    try {
      final result = FuzzyClusterer.cluster(
        widget.numbers,
        clusterCount: _readInt(_count, 'Количество кластеров'),
      );
      widget.onClustered(result);
      setState(() => _error = null);
    } catch (error) {
      setState(() => _error = _message(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.result?.members ?? [];
    return _PageFrame(
      children: [
        Text('Кластерный анализ',
            style: Theme.of(context).textTheme.headlineSmall),
        _Panel(
          children: [
            const Text(
                'Метод k-means, евклидово расстояние по стандартизированным признакам.'),
            Text('Величин в наборе: ${widget.numbers.length}'),
            _Input(
                label: 'Количество кластеров', controller: _count, width: 200),
            FilledButton(
              onPressed: widget.numbers.isEmpty ? null : _cluster,
              child: const Text('Выполнить кластеризацию'),
            ),
            if (widget.numbers.isEmpty)
              const Text('Сначала сгенерируйте набор величин.'),
            if (_error != null) _ErrorText(_error!),
          ],
        ),
        if (groups.isNotEmpty) Text('Кластеров: ${groups.length}'),
        for (var i = 0; i < groups.length; i++)
          _Panel(
            children: [
              Text('Кластер ${i + 1}: ${groups[i].length} величин'),
              Text(groups[i]
                  .map((index) => widget.numbers[index].label)
                  .join(', ')),
            ],
          ),
      ],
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

class _PageFrame extends StatelessWidget {
  const _PageFrame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          itemCount: children.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (_, index) => children[index],
        ),
      ),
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
    required this.label,
    required this.controller,
    this.width = 140,
    this.decimal = false,
  });

  final String label;
  final TextEditingController controller;
  final double width;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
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
