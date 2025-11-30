// lib/main.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import 'splash_screen.dart';

void main() {
  runApp(const BMICalculatorApp());
}

/* ------------------------------------------------
   APP ROOT (manages theme persistence)
-------------------------------------------------- */
class BMICalculatorApp extends StatefulWidget {
  const BMICalculatorApp({super.key});

  @override
  State<BMICalculatorApp> createState() => _BMICalculatorAppState();
}

class _BMICalculatorAppState extends State<BMICalculatorApp> {
  ThemeMode _mode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString("theme_mode") ?? "light";
    if (!mounted) return;
    setState(() => _mode = saved == "dark" ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> _setTheme(ThemeMode m) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("theme_mode", m == ThemeMode.dark ? "dark" : "light");
    if (!mounted) return;
    setState(() => _mode = m);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "BMI Explorer",
      debugShowCheckedModeBanner: false,
      themeMode: _mode,
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF6F4FA),
      ),
      darkTheme: ThemeData(
        primarySwatch: Colors.indigo,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: SplashScreen(
        nextPage: RootPage(
          themeMode: _mode,
          onThemeChanged: _setTheme,
        ),
        duration: const Duration(milliseconds: 1500),
        logoAsset: 'assets/logo.png',
      ),
    );
  }
}

/* ------------------------------------------------
   DATA MODEL: BMI Entry
-------------------------------------------------- */
class BMIEntry {
  final double bmi;
  final double weight; // kg
  final double height; // meters
  final String category;
  final DateTime date;

  BMIEntry({
    required this.bmi,
    required this.weight,
    required this.height,
    required this.category,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        "bmi": bmi,
        "weight": weight,
        "height": height,
        "category": category,
        "date": date.toIso8601String(),
      };

  factory BMIEntry.fromJson(Map<String, dynamic> j) => BMIEntry(
        bmi: (j["bmi"] as num).toDouble(),
        weight: (j["weight"] as num).toDouble(),
        height: (j["height"] as num).toDouble(),
        category: j["category"] as String,
        date: DateTime.parse(j["date"] as String),
      );
}

/* ------------------------------------------------
   ROOT PAGE (Bottom Navigation + PageView)
-------------------------------------------------- */
class RootPage extends StatefulWidget {
  final ThemeMode themeMode;
  final void Function(ThemeMode) onThemeChanged;

  const RootPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  final PageController controller = PageController();
  int currentIndex = 0;

  BMIEntry? lastEntry;
  List<BMIEntry> history = [];
  bool useMetric = true;

  @override
  void initState() {
    super.initState();
    loadState();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> loadState() async {
    final prefs = await SharedPreferences.getInstance();

    // load history
    final hist = prefs.getString("bmi_history");
    if (hist != null && hist.isNotEmpty) {
      try {
        final list = (jsonDecode(hist) as List)
            .map((e) => BMIEntry.fromJson(e as Map<String, dynamic>))
            .toList()
            .reversed
            .toList();
        history = list;
        if (history.isNotEmpty) lastEntry = history.first;
      } catch (_) {}
    }

    // load units
    final unit = prefs.getString("use_metric");
    if (unit != null) useMetric = (unit == 'true');

    if (!mounted) return;
    setState(() {});
  }

  Future<void> saveEntry(BMIEntry entry) async {
    final prefs = await SharedPreferences.getInstance();

    final list = <Map<String, dynamic>>[];
    final old = prefs.getString("bmi_history");

    if (old != null && old.isNotEmpty) {
      try {
        final arr = jsonDecode(old) as List;
        list.addAll(arr.cast<Map<String, dynamic>>());
      } catch (_) {}
    }

    list.add(entry.toJson());
    await prefs.setString("bmi_history", jsonEncode(list));

    if (!mounted) return;
    setState(() {
      lastEntry = entry;
      history.insert(0, entry);
    });
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove("bmi_history");
    if (!mounted) return;
    setState(() => history.clear());
  }

  void onCalculate(BMIEntry entry) {
    saveEntry(entry);
    if (!mounted) return;
    controller.animateToPage(
      1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  void toggleTheme() {
    final newMode =
        widget.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    widget.onThemeChanged(newMode);
  }

  Future<void> saveUnit(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("use_metric", v ? "true" : "false");
    if (!mounted) return;
    setState(() => useMetric = v);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      InputPage(
        onCalculate: onCalculate,
        lastEntry: lastEntry,
        useMetric: useMetric,
        onUnitChanged: saveUnit,
      ),
      ResultPage(getLatest: () => lastEntry),
      HistoryPage(
        history: history,
        onTapEntry: (e) {
          if (!mounted) return;
          setState(() => lastEntry = e);
          controller.animateToPage(1,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut);
        },
        onClear: clearHistory,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text("BMI Explorer"),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(widget.themeMode == ThemeMode.dark
                ? Icons.wb_sunny_outlined
                : Icons.nights_stay_outlined),
            onPressed: toggleTheme,
          )
        ],
      ),
      body: PageView(
        controller: controller,
        onPageChanged: (i) {
          if (!mounted) return;
          setState(() => currentIndex = i);
        },
        children: pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (i) {
          if (!mounted) return;
          controller.animateToPage(i,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut);
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Input"),
          BottomNavigationBarItem(
              icon: Icon(Icons.bubble_chart), label: "Result"),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: "History"),
        ],
      ),
    );
  }
}

/* ------------------------------------------------
   INPUT PAGE (sliders + live preview)
-------------------------------------------------- */
class InputPage extends StatefulWidget {
  final void Function(BMIEntry) onCalculate;
  final BMIEntry? lastEntry;
  final bool useMetric;
  final void Function(bool) onUnitChanged;

  const InputPage({
    super.key,
    required this.onCalculate,
    required this.lastEntry,
    required this.useMetric,
    required this.onUnitChanged,
  });

  @override
  State<InputPage> createState() => _InputPageState();
}

class _InputPageState extends State<InputPage>
    with SingleTickerProviderStateMixin {
  late double weightKg;
  late double heightCm;

  bool useMetricLocal = true;

  final TextEditingController weightCtrl = TextEditingController();
  final TextEditingController heightCtrl = TextEditingController();

  late AnimationController pulse;

  @override
  void initState() {
    super.initState();

    useMetricLocal = widget.useMetric;

    if (widget.lastEntry != null) {
      weightKg = widget.lastEntry!.weight;
      heightCm = widget.lastEntry!.height * 100;
    } else {
      weightKg = 70;
      heightCm = 170;
    }

    syncText();

    pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant InputPage old) {
    super.didUpdateWidget(old);
    if (old.useMetric != widget.useMetric) {
      useMetricLocal = widget.useMetric;
      syncText();
    }
  }

  @override
  void dispose() {
    // dispose all controllers and animation controllers
    try {
      pulse.dispose();
    } catch (_) {}
    try {
      weightCtrl.dispose();
    } catch (_) {}
    try {
      heightCtrl.dispose();
    } catch (_) {}
    super.dispose();
  }

  double kg(double w, bool isMetric) => isMetric ? w : w * 0.45359237;
  double meters(double h, bool isMetric) => isMetric ? h / 100 : h * 0.0254;

  void syncText() {
    weightCtrl.text = useMetricLocal
        ? weightKg.toStringAsFixed(0)
        : (weightKg / 0.45359237).toStringAsFixed(0);

    heightCtrl.text = useMetricLocal
        ? heightCm.toStringAsFixed(0)
        : (heightCm / 2.54).toStringAsFixed(0);
  }

  Color colorFor(double bmi) {
    if (bmi < 18.5) return Colors.blueAccent;
    if (bmi < 25) return Colors.green;
    if (bmi < 30) return Colors.orange;
    return Colors.redAccent;
  }

  String catFor(double bmi) {
    if (bmi < 18.5) return "Underweight";
    if (bmi < 25) return "Normal";
    if (bmi < 30) return "Overweight";
    return "Obese";
  }

  void calculate() {
    final w = double.tryParse(weightCtrl.text);
    final h = double.tryParse(heightCtrl.text);

    if (w == null || h == null || w <= 0 || h <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Invalid input")));
      return;
    }

    final wKg = kg(w, useMetricLocal);
    final hM = meters(h, useMetricLocal);
    final bmi = wKg / (hM * hM);

    widget.onCalculate(
      BMIEntry(
        bmi: double.parse(bmi.toStringAsFixed(1)),
        weight: double.parse(wKg.toStringAsFixed(1)),
        height: double.parse(hM.toStringAsFixed(2)),
        category: catFor(bmi),
        date: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveW = double.tryParse(weightCtrl.text) ?? weightKg;
    final liveH = double.tryParse(heightCtrl.text) ?? heightCm;
    final liveBMI =
        kg(liveW, useMetricLocal) / (meters(liveH, useMetricLocal) * meters(liveH, useMetricLocal));
    final color = colorFor(liveBMI);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Live preview
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _AnimatedBmiCircle(bmi: liveBMI),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("BMI: ${liveBMI.toStringAsFixed(1)}",
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(catFor(liveBMI),
                            style: TextStyle(fontSize: 14, color: color)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text("Metric"),
                              selected: useMetricLocal,
                              onSelected: (v) {
                                if (!v) return;
                                setState(() => useMetricLocal = true);
                                widget.onUnitChanged(true);
                                syncText();
                              },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text("Imperial"),
                              selected: !useMetricLocal,
                              onSelected: (v) {
                                if (!v) return;
                                setState(() => useMetricLocal = false);
                                widget.onUnitChanged(false);
                                syncText();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: AnimatedIcon(
                      icon: AnimatedIcons.play_pause,
                      progress: pulse,
                    ),
                    onPressed: () {},
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Weight slider
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text("Weight (${useMetricLocal ? 'kg' : 'lbs'})",
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Slider(
                      value: useMetricLocal
                          ? (double.tryParse(weightCtrl.text) ?? weightKg)
                          : (double.tryParse(weightCtrl.text) ??
                              weightKg / 0.45359237),
                      min: useMetricLocal ? 30 : 66,
                      max: useMetricLocal ? 180 : 400,
                      onChanged: (v) {
                        weightCtrl.text = v.toStringAsFixed(0);
                        if (!mounted) return;
                        setState(() {});
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 90,
                        child: TextField(
                          controller: weightCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (_) {
                            if (!mounted) return;
                            setState(() {});
                          },
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Height slider
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text("Height (${useMetricLocal ? 'cm' : 'in'})",
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Slider(
                      value: useMetricLocal
                          ? (double.tryParse(heightCtrl.text) ?? heightCm)
                          : (double.tryParse(heightCtrl.text) ??
                              heightCm / 2.54),
                      min: useMetricLocal ? 100 : 40,
                      max: useMetricLocal ? 230 : 90,
                      onChanged: (v) {
                        heightCtrl.text = v.toStringAsFixed(0);
                        if (!mounted) return;
                        setState(() {});
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 90,
                        child: TextField(
                          controller: heightCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (_) {
                            if (!mounted) return;
                            setState(() {});
                          },
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.calculate),
              label: const Text("Calculate BMI"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: calculate,
            ),
          ],
        ),
      ),
    );
  }
}

/* ------------------------------------------------
   ANIMATED BMI CIRCLE (Live preview)
-------------------------------------------------- */
class _AnimatedBmiCircle extends StatelessWidget {
  final double bmi;
  const _AnimatedBmiCircle({required this.bmi});

  @override
  Widget build(BuildContext context) {
    final color = bmi < 18.5
        ? Colors.blueAccent
        : bmi < 25
            ? Colors.green
            : bmi < 30
                ? Colors.orange
                : Colors.redAccent;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: bmi.clamp(10.0, 40.0)),
      duration: const Duration(milliseconds: 700),
      builder: (context, val, child) {
        final size = (70 + (val - 15).clamp(0, 20)).clamp(50, 120).toDouble();
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [color.withOpacity(0.9), color.withOpacity(0.6)],
            ),
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 6))
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            val.toStringAsFixed(1),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }
}

/* ------------------------------------------------
   RESULT PAGE (animated ring)
-------------------------------------------------- */
class ResultPage extends StatefulWidget {
  final BMIEntry? Function() getLatest;
  const ResultPage({super.key, required this.getLatest});

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage>
    with SingleTickerProviderStateMixin {
  late AnimationController ctrl;
  double target = 0.0;

  @override
  void initState() {
    super.initState();
    ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    // compute initial fraction if a BMI exists
    WidgetsBinding.instance.addPostFrameCallback((_) => updateFraction());
  }

  @override
  void didUpdateWidget(covariant ResultPage old) {
    super.didUpdateWidget(old);
    updateFraction();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    updateFraction();
  }

  void updateFraction() {
    final e = widget.getLatest();
    double newTarget = 0.0;
    if (e != null) {
      final clamped = e.bmi.clamp(10.0, 40.0);
      newTarget = (clamped - 10.0) / 30.0;
    }
    target = newTarget;
    try {
      ctrl.reset();
      ctrl.forward();
    } catch (_) {}
  }

  Color ringColor(double bmi) {
    if (bmi < 18.5) return Colors.blueAccent;
    if (bmi < 25) return Colors.green;
    if (bmi < 30) return Colors.orange;
    return Colors.redAccent;
  }

  String cat(double bmi) {
    if (bmi < 18.5) return "Underweight";
    if (bmi < 25) return "Normal";
    if (bmi < 30) return "Overweight";
    return "Obese";
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.getLatest();
    if (entry == null) {
      return const Center(
        child: Text("Calculate a BMI first."),
      );
    }

    final col = ringColor(entry.bmi);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const SizedBox(height: 20),
            // Animated ring
            SizedBox(
              width: 180,
              height: 180,
              child: AnimatedBuilder(
                animation: ctrl,
                builder: (_, __) {
                  final animatedValue = (ctrl.value * target).clamp(0.0, 1.0);
                  return CustomPaint(
                    painter: RingPainter(animatedValue, col),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(entry.bmi.toStringAsFixed(1),
                              style: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.bold,
                                  color: col)),
                          Text(cat(entry.bmi),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // Info card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Details",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[700])),
                      const SizedBox(height: 6),
                      Text("Weight: ${entry.weight.toStringAsFixed(1)} kg"),
                      Text(
                          "Height: ${(entry.height * 100).toStringAsFixed(1)} cm"),
                      Text("Date: ${DateFormat.yMMMd().add_jm().format(entry
                          .date)}"),
                    ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    try {
      ctrl.dispose();
    } catch (_) {}
    super.dispose();
  }
}

class RingPainter extends CustomPainter {
  final double fraction; // 0..1
  final Color color;

  RingPainter(this.fraction, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 20.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - stroke;

    // Background ring
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.grey.withOpacity(0.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bg);

    // Foreground ring
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color
      ..strokeCap = StrokeCap.round;

    final sweep = 2 * 3.14159 * (fraction.clamp(0.0, 1.0));
    canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -3.14159 / 2,
        sweep,
        false,
        fg);
  }

  @override
  bool shouldRepaint(covariant RingPainter old) =>
      old.fraction != fraction || old.color != color;
}

/* ------------------------------------------------
   HISTORY PAGE
-------------------------------------------------- */
class HistoryPage extends StatelessWidget {
  final List<BMIEntry> history;
  final void Function(BMIEntry) onTapEntry;
  final Future<void> Function() onClear;

  const HistoryPage({
    super.key,
    required this.history,
    required this.onTapEntry,
    required this.onClear,
  });

  Color color(String cat) {
    switch (cat) {
      case "Underweight":
        return Colors.blueAccent;
      case "Normal":
        return Colors.green;
      case "Overweight":
        return Colors.orange;
      default:
        return Colors.redAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("History",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_forever),
                  label: const Text("Clear All"),
                )
              ],
            ),
          ),
          Expanded(
            child: history.isEmpty
                ? const Center(child: Text("No history yet"))
                : ListView.builder(
                    itemCount: history.length,
                    itemBuilder: (_, i) {
                      final e = history[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color(e.category),
                          child: Text(e.bmi.toStringAsFixed(1),
                              style: const TextStyle(color: Colors.white)),
                        ),
                        title: Text("${e.bmi} — ${e.category}"),
                        subtitle:
                            Text(DateFormat.yMMMd().add_jm().format(e.date)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => onTapEntry(e),
                      );
                    },
                  ),
          )
        ],
      ),
    );
  }
}
