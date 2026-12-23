import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'controllers/workspace.dart';

import 'screens/chat.dart';
import 'screens/common.dart';
import 'screens/models.dart';
import 'screens/settings.dart';

class Localdesk extends ConsumerStatefulWidget {
  const Localdesk({super.key});
  @override
  ConsumerState<Localdesk> createState() => _LocaldeskState();
}

class _LocaldeskState extends ConsumerState<Localdesk> {
  bool _splashAnimationComplete = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(workspaceProvider).initialize());
  }

  void _onSplashAnimationComplete() {
    if (!mounted || _splashAnimationComplete) return;
    setState(() => _splashAnimationComplete = true);
  }

  ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xff6fd3ff),
          brightness: b,
        ).copyWith(
          primary: Color(dark ? 0xff6fd3ff : 0xff004d65),
          onPrimary: const Color(0xff001f2a),
          primaryContainer: const Color(0xff004d65),
          onPrimaryContainer: const Color(0xffbfe9ff),
          secondary: const Color(0xffff6fb5),
          onSecondary: const Color(0xff3d0023),
          secondaryContainer: const Color(0xff63003c),
          onSecondaryContainer: const Color(0xffffd8e6),
          surface: Color(dark ? 0xff12121c : 0xffffffff),
          onSurface: Color(dark ? 0xfff5f7ff : 0xff07070c),
          onSurfaceVariant: Color(dark ? 0xff9a9cb0 : 0xff555766),
          outline: const Color(0xff3e484e),
          outlineVariant: Color(dark ? 0xff283237 : 0xffd5d7e0),
          error: const Color(0xffff5449),
        );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: Color(dark ? 0xff07070c : 0xfff6f8fc),
      cardTheme: CardThemeData(
        color: Color(dark ? 0xff12121c : 0xffffffff),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final w = ref.watch(workspaceProvider);
    return MaterialApp(
      title: 'Offline LLM',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: ThemeMode.values.byName(w.settings['theme']),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
          textScaler: TextScaler.linear(
            MediaQuery.textScalerOf(c).scale(1) * (w.settings['scale'] ?? 1.0),
          ),
        ),
        child: child!,
      ),
      home: !w.ready || !_splashAnimationComplete
          ? _SplashScreen(
              error: w.initError,
              onRetry: w.initialize,
              onAnimationComplete: _onSplashAnimationComplete,
            )
          : w.settings['onboard'] == true
          ? const Home()
          : Onboarding(() => w.pref('onboard', true)),
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({
    required this.error,
    required this.onRetry,
    required this.onAnimationComplete,
  });

  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onAnimationComplete;

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with TickerProviderStateMixin {
  static const _cyan = Color(0xff6fd3ff);
  static const _pink = Color(0xffff6fb5);
  static const _surface = Color(0xff07070c);
  static const _surfaceHigh = Color(0xff191926);
  static const _onSurface = Color(0xfff5f7ff);
  static const _onSurfaceVariant = Color(0xff9a9cb0);

  late final AnimationController _introController;
  late final AnimationController _floatController;
  bool _reportedAnimationComplete = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addStatusListener(_onIntroStatus);
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _introController.forward();
  }

  void _onIntroStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _floatController.repeat(reverse: true);
    if (_reportedAnimationComplete) return;
    _reportedAnimationComplete = true;
    widget.onAnimationComplete();
  }

  @override
  void dispose() {
    _introController
      ..removeStatusListener(_onIntroStatus)
      ..dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 390,
                minHeight: constraints.maxHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 40,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(height: 16),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: Listenable.merge([
                            _introController,
                            _floatController,
                          ]),
                          builder: (context, _) => _buildLogoAnimation(),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Offline LLM',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: _onSurface,
                            fontSize: 28,
                            height: 34 / 28,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 220,
                          child: widget.error == null
                              ? _buildProgressBar()
                              : Column(
                                  children: [
                                    Text(
                                      widget.error!,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: const Color(0xffff5449),
                                          ),
                                    ),
                                    TextButton(
                                      onPressed: widget.onRetry,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                        ),
                        if (widget.error == null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Loading local engine…',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: _onSurfaceVariant,
                              fontSize: 11,
                              height: 14 / 11,
                              letterSpacing: 0.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Text.rich(
                          TextSpan(
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: _onSurfaceVariant,
                              fontSize: 12,
                              height: 16 / 12,
                              letterSpacing: 0.2,
                              fontWeight: FontWeight.w500,
                            ),
                            children: const [
                              TextSpan(text: 'Developed by '),
                              TextSpan(
                                text: 'Varad Gotkhindikar',
                                style: TextStyle(
                                  color: _onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoAnimation() {
    final progress = _introController.value;
    final floatOffset = -6 * _floatController.value;
    final reveal = progress < 0.55
        ? 0.45 + 0.55 * Curves.easeOutCubic.transform(progress / 0.55)
        : 1.0;
    final scale = _logoScale(progress);
    final rotation = _logoRotation(progress);
    final auraScale = progress < 0.55
        ? _lerp(0.75, 1.15, Curves.easeInOut.transform(progress / 0.55))
        : _lerp(
            1.15,
            1.0,
            Curves.easeInOut.transform((progress - 0.55) / 0.45),
          );
    final auraOpacity = progress < 0.55
        ? _lerp(0.25, 0.75, progress / 0.55)
        : _lerp(0.75, 0.5, (progress - 0.55) / 0.45);
    final shimmerOpacity = _shimmerOpacity(progress);
    final shimmerLeft = -144 * 1.4 + 144 * 3 * ((progress - 0.45) / 0.4);

    return SizedBox(
      width: 176,
      height: 176,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: Offset(0, floatOffset),
            child: Transform.scale(
              scale: auraScale,
              child: Container(
                width: 144,
                height: 144,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _cyan.withValues(alpha: auraOpacity * 0.38),
                      blurRadius: 42,
                      spreadRadius: 6,
                    ),
                    BoxShadow(
                      color: _pink.withValues(alpha: auraOpacity * 0.3),
                      blurRadius: 42,
                      spreadRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(0, floatOffset),
            child: ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: reveal,
                child: Transform.rotate(
                  angle: rotation,
                  child: Transform.scale(
                    scale: scale,
                    child: SizedBox(
                      width: 144,
                      height: 144,
                      child: ClipOval(
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            const Positioned.fill(child: _AppLogo(size: 144)),
                            if (shimmerOpacity > 0)
                              Positioned(
                                left: shimmerLeft,
                                top: -12,
                                bottom: -12,
                                child: Transform.rotate(
                                  angle: math.pi / 7,
                                  child: Container(
                                    width: 48,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          _onSurface.withValues(
                                            alpha: 0.35 * shimmerOpacity,
                                          ),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _SplashHexagonPainter(
                progress: _hexagonProgress(progress),
                opacity: _hexagonOpacity(progress),
                startColor: _cyan,
                endColor: _pink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    final progress = 0.08 + 0.92 * _introController.value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 6,
        color: _surfaceHigh,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [_cyan, _pink]),
            ),
          ),
        ),
      ),
    );
  }

  double _logoScale(double progress) {
    if (progress < 0.55) {
      return _lerp(0.86, 1.06, Curves.easeOutCubic.transform(progress / 0.55));
    }
    if (progress < 0.8) {
      return _lerp(
        1.06,
        0.99,
        Curves.easeInOut.transform((progress - 0.55) / 0.25),
      );
    }
    return _lerp(0.99, 1.0, Curves.easeInOut.transform((progress - 0.8) / 0.2));
  }

  double _logoRotation(double progress) {
    if (progress < 0.55) {
      return _lerp(-8, 2, Curves.easeOutCubic.transform(progress / 0.55)) *
          math.pi /
          180;
    }
    if (progress < 0.8) {
      return _lerp(
            2,
            -1,
            Curves.easeInOut.transform((progress - 0.55) / 0.25),
          ) *
          math.pi /
          180;
    }
    return _lerp(-1, 0, Curves.easeInOut.transform((progress - 0.8) / 0.2)) *
        math.pi /
        180;
  }

  double _hexagonProgress(double progress) =>
      progress < 0.65 ? Curves.easeOutCubic.transform(progress / 0.65) : 1.0;

  double _hexagonOpacity(double progress) {
    if (progress < 0.65) return _lerp(0.95, 1.0, progress / 0.65);
    if (progress < 0.85) return _lerp(1.0, 0.45, (progress - 0.65) / 0.2);
    return _lerp(0.45, 0.0, (progress - 0.85) / 0.15);
  }

  double _shimmerOpacity(double progress) {
    if (progress <= 0.45 || progress >= 0.85) return 0;
    if (progress < 0.6) return 0.55 * (progress - 0.45) / 0.15;
    return 0.55 * (1 - (progress - 0.6) / 0.25);
  }

  double _lerp(double start, double end, double t) => start + (end - start) * t;
}

class _SplashHexagonPainter extends CustomPainter {
  const _SplashHexagonPainter({
    required this.progress,
    required this.opacity,
    required this.startColor,
    required this.endColor,
  });

  final double progress;
  final double opacity;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.5, size.height * 16 / 176)
      ..lineTo(size.width * 150 / 176, size.height * 52 / 176)
      ..lineTo(size.width * 150 / 176, size.height * 124 / 176)
      ..lineTo(size.width * 0.5, size.height * 160 / 176)
      ..lineTo(size.width * 26 / 176, size.height * 124 / 176)
      ..lineTo(size.width * 26 / 176, size.height * 52 / 176)
      ..close();
    final metric = path.computeMetrics().first;
    final visiblePath = metric.extractPath(0, metric.length * progress);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = LinearGradient(
        colors: [
          startColor.withValues(alpha: opacity),
          endColor.withValues(alpha: opacity),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(visiblePath, paint);
  }

  @override
  bool shouldRepaint(_SplashHexagonPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      opacity != oldDelegate.opacity ||
      startColor != oldDelegate.startColor ||
      endColor != oldDelegate.endColor;
}

class _AppLogo extends StatelessWidget {
  const _AppLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Transform.scale(
      scale: 1.12,
      child: Image.asset(
        'assets/AI.jpeg',
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    ),
  );
}

class Onboarding extends StatelessWidget {
  const Onboarding(this.finish, {super.key});
  final VoidCallback finish;
  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(28),
            children: [
              Center(
                child: SizedBox.square(
                  dimension: 112,
                  child: const _AppLogo(size: 112),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Welcome to Offline LLM',
                style: Theme.of(c).textTheme.headlineMedium,
              ),
              const SizedBox(height: 20),
              const ListTile(
                leading: Icon(Icons.download_outlined),
                title: Text('Choose a model'),
                subtitle: Text(
                  'Start small. Explore shows the file size and suggested RAM before you download.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.offline_bolt_outlined),
                title: Text('Chat anywhere'),
                subtitle: Text(
                  'Load the model from Library. After download, it can answer in airplane mode.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Keep it on your device'),
                subtitle: Text(
                  'Your models and conversations use private internal storage. You can delete them at any time.',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: finish, child: const Text('Get started')),
            ],
          ),
        ),
      ),
    ),
  );
}

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  int tab = 0;
  static const names = ['Chat', 'Explore', 'Library', 'Settings'];
  static const icons = [
    Icons.chat_bubble_outline,
    Icons.explore_outlined,
    Icons.inventory_2_outlined,
    Icons.tune,
  ];
  void change(int i) {
    setState(() => tab = i);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final w = ref.read(workspaceProvider);
      final id = w.settings['default'];
      if (id != null && w.local.containsKey(id)) {
        attempt(context, () => w.switchTo(id));
      }
    });
  }

  @override
  Widget build(BuildContext c) {
    final w = ref.watch(workspaceProvider);
    return Scaffold(
      appBar: AppBar(
        title: tab == 0
            ? const Row(
                children: [
                  _AppLogo(size: 28),
                  SizedBox(width: 10),
                  Text('Offline LLM'),
                ],
              )
            : Text(names[tab]),
        actions: [
          if (tab == 0)
            IconButton(
              tooltip: 'New chat',
              onPressed: w.generating ? null : () => w.select(null),
              icon: const Icon(Icons.edit_square),
            ),
          if (tab == 1 || tab == 2)
            IconButton(
              tooltip: 'Download manager',
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => const Downloads()),
              ),
              icon: const Icon(Icons.downloading),
            ),
        ],
      ),
      drawer: tab == 0 ? const History() : null,
      body: SafeArea(
        child: Column(
          children: [
            if (w.error != null)
              ListTile(
                title: Text(w.error!),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => w.error = null),
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: IndexedStack(
                    index: tab,
                    children: [
                      Chat(change, key: ValueKey(w.selected)),
                      Models(openChat: () => change(0)),
                      Models(installed: true, openChat: () => change(0)),
                      const Settings(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: change,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (int i = 0; i < names.length; i++)
            NavigationDestination(icon: Icon(icons[i]), label: names[i]),
        ],
      ),
    );
  }
}
