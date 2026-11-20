import 'dart:async';

import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:google_fonts/google_fonts.dart';

void main() => runApp(const ExampleApp());

class const ExampleApp({super.key}) extends StatefulWidget {
  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  String _font = 'System';
  TextStyle _numberStyle = _large;
  bool _loading = false;
  String? _error;

  Future<void> _selectFont(String? family) async {
    if (family == null || family == _font) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final style = family == 'System' ? _large : GoogleFonts.getFont(family, textStyle: _large);
      await GoogleFonts.pendingFonts();
      if (!mounted) return;
      setState(() {
        _font = family;
        _numberStyle = style;
      });
    } on Exception {
      if (!mounted) return;
      setState(() => _error = 'Could not load $family. Check your internet connection and retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Numeric text',
      localizationsDelegates: const [material.DefaultMaterialLocalizations.delegate],
      home: _ShowcaseFont(
        style: _numberStyle,
        child: _Showcase(
          font: _font,
          loading: _loading,
          error: _error,
          onFontSelected: _selectFont,
        ),
      ),
    );
  }
}

class const _ShowcaseFont({required final TextStyle style, required super.child})
    extends InheritedWidget {
  static TextStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShowcaseFont>()!.style;

  @override
  bool updateShouldNotify(_ShowcaseFont oldWidget) => style != oldWidget.style;
}

class const _Showcase({
  required final String font,
  required final bool loading,
  required final String? error,
  required final ValueChanged<String?> onFontSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('Numeric text')),
      child: SafeArea(
        child: ListView(
          padding: const .all(16),
          children: [
            _FontSelector(font: font, loading: loading, error: error, onSelected: onFontSelected),
            const _Section(title: 'Counter', child: _Counter()),
            const _Section(title: 'Price', child: _Price()),
            const _Section(title: 'Stopwatch', child: _Stopwatch()),
            const _Section(title: 'Style', child: _Ticker()),
            const _Section(title: 'Size', child: _Basket()),
            const _Section(title: 'Knobs', child: _Knobs()),
          ],
        ),
      ),
    );
  }
}

class const _FontSelector({
  required final String font,
  required final bool loading,
  required final String? error,
  required final ValueChanged<String?> onSelected,
}) extends StatelessWidget {
  static final List<String> _families = ['System', ...GoogleFonts.asMap().keys.toList()..sort()];
  static final List<String> _searchNames = [for (final family in _families) family.toLowerCase()];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .only(bottom: 32),
      child: material.Theme(
        data: material.ThemeData(
          brightness: CupertinoTheme.brightnessOf(context),
        ),
        child: material.Material(
          color: CupertinoColors.transparent,
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 8,
            children: [
              material.Autocomplete<String>(
                key: ValueKey((font, loading)),
                initialValue: TextEditingValue(text: font),
                optionsMaxHeight: 320,
                optionsBuilder: (value) {
                  final query = value.text.trim().toLowerCase();
                  if (query.isEmpty) return _families;
                  return [
                    for (var i = 0; i < _families.length; i++)
                      if (_searchNames[i].contains(query)) _families[i],
                  ];
                },
                fieldViewBuilder: (context, controller, focus, submit) {
                  void open() {
                    controller.clear();
                    focus.requestFocus();
                  }

                  return material.TextField(
                    controller: controller,
                    focusNode: focus,
                    enabled: !loading,
                    onTap: () {
                      if (controller.text == font) controller.clear();
                    },
                    onSubmitted: (_) => submit(),
                    decoration: material.InputDecoration(
                      labelText: 'Font',
                      border: const material.OutlineInputBorder(),
                      suffixIcon: ListenableBuilder(
                        listenable: focus,
                        builder: (context, child) => CupertinoButton(
                          padding: .zero,
                          onPressed: loading ? null : (focus.hasFocus ? focus.unfocus : open),
                          child: Icon(
                            focus.hasFocus
                                ? CupertinoIcons.chevron_up
                                : CupertinoIcons.chevron_down,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                onSelected: (family) {
                  FocusScope.of(context).unfocus();
                  onSelected(family);
                },
              ),
              if (loading) const CupertinoActivityIndicator(),
              if (error != null)
                Text(error!, style: const TextStyle(color: CupertinoColors.systemRed)),
            ],
          ),
        ),
      ),
    );
  }
}

class const _Section({required final String title, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    return Padding(
      padding: const .only(bottom: 32),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(title.toUpperCase(), style: theme.textTheme.tabLabelTextStyle),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

const _large = TextStyle(fontSize: 64, fontWeight: .bold);

class const _Counter() extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  void _add(int amount) => setState(() => _count += amount);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CupertinoButton(onPressed: () => _add(-1), child: const Icon(CupertinoIcons.minus)),
        Expanded(
          child: Center(
            child: CupertinoNumericText.value(_count, style: _ShowcaseFont.of(context)),
          ),
        ),
        CupertinoButton(onPressed: () => _add(1), child: const Icon(CupertinoIcons.plus)),
      ],
    );
  }
}

class const _Price() extends StatefulWidget {
  @override
  State<_Price> createState() => _PriceState();
}

class _PriceState extends State<_Price> {
  static const List<num> _prices = [1.99, 12.99, 129, 9.5, 1299];
  int _index = 0;

  static String _format(num price) {
    final cents = (price * 100).round();
    final euros = (cents ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => '.',
    );
    return '€ $euros,${(cents % 100).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      onPressed: () => setState(() => _index = (_index + 1) % _prices.length),
      child: CupertinoNumericText.value(
        _prices[_index],
        format: _format,
        style: _ShowcaseFont.of(context).copyWith(fontSize: 44),
      ),
    );
  }
}

class const _Stopwatch() extends StatefulWidget {
  @override
  State<_Stopwatch> createState() => _StopwatchState();
}

class _StopwatchState extends State<_Stopwatch> {
  final _stopwatch = Stopwatch();
  Timer? _timer;

  void _toggle() {
    setState(() {
      if (_stopwatch.isRunning) {
        _stopwatch.stop();
        _timer?.cancel();
      } else {
        _stopwatch.start();
        _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => setState(() {}));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _stopwatch.elapsed;
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    final tenths = (elapsed.inMilliseconds % 1000) ~/ 100;
    return CupertinoButton(
      onPressed: _toggle,
      child: CupertinoNumericText(
        '$minutes:$seconds.$tenths',
        style: _ShowcaseFont.of(context).copyWith(fontFeatures: const [.tabularFigures()]),
      ),
    );
  }
}

class const _Ticker() extends StatefulWidget {
  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> {
  int _value = 4210;
  bool _rose = true;
  bool _blend = false;

  void _move(int amount) => setState(() {
    _value += amount;
    _rose = amount > 0;
  });

  @override
  Widget build(BuildContext context) {
    final style = _ShowcaseFont.of(context).copyWith(
      color: _rose ? CupertinoColors.systemGreen : CupertinoColors.systemRed,
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            CupertinoButton(onPressed: () => _move(-37), child: const Icon(CupertinoIcons.minus)),
            Expanded(
              child: Center(
                child: _blend
                    ? CupertinoNumericText.value(
                        _value,
                        style: style,
                        transition: const NumericTextTransition(animateStyle: true),
                      )
                    : AnimatedDefaultTextStyle(
                        style: DefaultTextStyle.of(context).style.merge(style),
                        duration: const Duration(milliseconds: 600),
                        child: CupertinoNumericText.value(_value),
                      ),
              ),
            ),
            CupertinoButton(onPressed: () => _move(37), child: const Icon(CupertinoIcons.plus)),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Blend style like iOS')),
            CupertinoSwitch(value: _blend, onChanged: (value) => setState(() => _blend = value)),
          ],
        ),
      ],
    );
  }
}

class const _Basket() extends StatefulWidget {
  @override
  State<_Basket> createState() => _BasketState();
}

class _BasketState extends State<_Basket> {
  int _count = 9;
  bool _ease = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          mainAxisAlignment: .center,
          spacing: 12,
          children: [
            const Icon(CupertinoIcons.bag, size: 40),
            CupertinoNumericText.value(
              _count,
              style: _ShowcaseFont.of(context),
              textAlign: .center,
              transition: NumericTextTransition(animateSize: _ease),
            ),
            const Text('items'),
          ],
        ),
        Row(
          mainAxisAlignment: .center,
          children: [
            CupertinoButton(
              onPressed: _count < 10 ? null : () => setState(() => _count ~/= 10),
              child: const Text('÷ 10'),
            ),
            CupertinoButton(
              onPressed: _count > 99999 ? null : () => setState(() => _count = _count * 10 + 9),
              child: const Text('× 10'),
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Ease the size')),
            CupertinoSwitch(value: _ease, onChanged: (value) => setState(() => _ease = value)),
          ],
        ),
      ],
    );
  }
}

class const _Knobs() extends StatefulWidget {
  @override
  State<_Knobs> createState() => _KnobsState();
}

class _KnobsState extends State<_Knobs> {
  var _transition = const NumericTextTransition();
  double _blur = NumericTextTransition.defaultRelativeBlur;
  int _value = 1234;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        CupertinoButton(
          onPressed: () => setState(() => _value = _value == 1234 ? 5678 : 1234),
          child: CupertinoNumericText.value(
            _value,
            style: _ShowcaseFont.of(context),
            transition: _transition,
          ),
        ),
        _Slider(
          label: 'Scale',
          value: _transition.scale,
          onChanged: (value) => setState(() => _transition = _transition.copyWith(scale: value)),
        ),
        _Slider(
          label: 'Blur',
          value: _blur,
          max: 0.5,
          onChanged: (value) => setState(() {
            _blur = value;
            _transition = _transition.copyWith(blur: .relative(value));
          }),
        ),
        _Slider(
          label: 'Offset',
          value: _transition.offset,
          max: 2,
          onChanged: (value) => setState(() => _transition = _transition.copyWith(offset: value)),
        ),
        _Slider(
          label: 'Delay',
          value: _transition.delay,
          max: 0.5,
          onChanged: (value) => setState(() => _transition = _transition.copyWith(delay: value)),
        ),
        Row(
          children: [
            const Expanded(child: Text('Reversed')),
            CupertinoSwitch(
              value: _transition.reversed,
              onChanged: (value) =>
                  setState(() => _transition = _transition.copyWith(reversed: value)),
            ),
          ],
        ),
        CupertinoButton(
          onPressed: () => setState(() {
            _transition = const NumericTextTransition();
            _blur = NumericTextTransition.defaultRelativeBlur;
          }),
          child: const Text('Reset to iOS'),
        ),
      ],
    );
  }
}

class const _Slider({
  required final String label,
  required final double value,
  required final ValueChanged<double> onChanged,
  final double max = 1,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label)),
        Expanded(
          child: CupertinoSlider(value: value, max: max, onChanged: onChanged),
        ),
        SizedBox(width: 48, child: Text(value.toStringAsFixed(2), textAlign: .end)),
      ],
    );
  }
}
