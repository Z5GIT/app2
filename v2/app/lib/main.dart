import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'src/app_state.dart';
import 'src/ip_info.dart';
import 'src/models.dart';

part 'src/home_cards.dart';
part 'src/home_view.dart';
part 'src/screens.dart';
part 'src/screens_servers.dart';
part 'src/screens_settings.dart';
part 'src/ui_icons.dart';
part 'src/ui_widgets.dart';
part 'src/world_map.dart';

// ---------------------------------------------------------------- palette

const Color _bg = Color(0xFF05070C);
const Color _surface = Color(0xFF0D131D);
const Color _surface2 = Color(0xFF141B27);
const Color _surface3 = Color(0xFF1B2433);
const Color _line = Color(0xFF232C3C);
const Color _lineSoft = Color(0xFF1A222F);
const Color _text = Color(0xFFEDF2FA);
const Color _muted = Color(0xFF8B96A8);
const Color _dim = Color(0xFF5E6A7D);
const Color _blue = Color(0xFF4C8DFF);
const Color _cyan = Color(0xFF35D6F0);
const Color _green = Color(0xFF22D07A);
const Color _amber = Color(0xFFF7B23B);
const Color _red = Color(0xFFFF4D6D);
const Color _violet = Color(0xFF8B5CF6);

extension FadeColor on Color {
  /// `withOpacity` without the deprecation warning.
  Color fade(double alpha) => withValues(alpha: alpha.clamp(0.0, 1.0));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      <DeviceOrientation>[DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: _bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final state = await AppState.load();
  try {
    await WorldMapData.load();
  } catch (error) {
    state.logs.add('بارگذاری نقشه ناموفق بود: $error');
  }
  runApp(ZoomXApp(state: state));

  if (state.settings.autoConnect) {
    // The built-in subscription is fetched in the background, so auto-connect
    // waits until there is actually a server to connect to.
    unawaited(Future<void>.delayed(const Duration(seconds: 5), () {
      if (state.settings.autoConnect &&
          state.selectedNode != null &&
          !state.isConnected) {
        unawaited(state.connect());
      }
    }));
  }
}

class ZoomXApp extends StatelessWidget {
  const ZoomXApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    return MaterialApp(
      title: 'ZoomX',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: _bg,
        canvasColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _blue,
          secondary: _green,
          surface: _surface,
          error: _red,
          onSurface: _text,
        ),
        splashFactory: InkSparkle.splashFactory,
        textTheme: base.textTheme.apply(
            fontFamily: 'Vazirmatn', bodyColor: _text, displayColor: _text),
        sliderTheme: base.sliderTheme
            .copyWith(activeTrackColor: _blue, inactiveTrackColor: _line),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: _surface3,
          contentTextStyle: const TextStyle(
              fontFamily: 'Vazirmatn', color: _text, fontSize: 12.5),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface2,
          hintStyle: const TextStyle(color: _dim, fontSize: 12.5),
          labelStyle: const TextStyle(color: _muted, fontSize: 12.5),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _blue),
          ),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: ZoomXHomePage(state: state),
    );
  }
}

class ZoomXHomePage extends StatefulWidget {
  const ZoomXHomePage({super.key, required this.state});

  final AppState state;

  @override
  State<ZoomXHomePage> createState() => _ZoomXHomePageState();
}

class _ZoomXHomePageState extends State<ZoomXHomePage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _mapAnimation;
  late final AnimationController _breatheAnimation;
  late final AnimationController _spinAnimation;
  late final AnimationController _entranceAnimation;

  int _tab = 0;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mapAnimation =
        AnimationController(vsync: this, duration: const Duration(seconds: 14))
          ..repeat();
    _breatheAnimation = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat(reverse: true);
    _spinAnimation =
        AnimationController(vsync: this, duration: const Duration(seconds: 6))
          ..repeat();
    _entranceAnimation = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..forward();
    _state.addListener(_onStateChanged);
    _syncAnimations();
  }

  void _syncAnimations() {
    final enabled = _state.settings.animations;
    if (enabled) {
      if (!_mapAnimation.isAnimating) _mapAnimation.repeat();
      if (!_breatheAnimation.isAnimating)
        _breatheAnimation.repeat(reverse: true);
      if (!_spinAnimation.isAnimating) _spinAnimation.repeat();
      return;
    }
    if (_mapAnimation.isAnimating) _mapAnimation.stop();
    if (_breatheAnimation.isAnimating) _breatheAnimation.stop();
    if (_spinAnimation.isAnimating) _spinAnimation.stop();
    _mapAnimation.value = .25;
    _breatheAnimation.value = .4;
    _spinAnimation.value = 0;
  }

  void _onStateChanged() {
    _syncAnimations();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.removeListener(_onStateChanged);
    _mapAnimation.dispose();
    _breatheAnimation.dispose();
    _spinAnimation.dispose();
    _entranceAnimation.dispose();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 3),
      ));
  }

  Future<void> _toggle() async {
    final error = await _state.toggle();
    if (error != null) _toast(error);
    if (mounted) setState(() {});
  }

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncAnimations();
    }
  }

  @override
  Widget build(BuildContext context) {
    final views = <Widget>[
      _HomeView(
        key: const ValueKey<int>(0),
        state: _state,
        mapPhase: _mapAnimation,
        breathe: _breatheAnimation,
        spin: _spinAnimation,
        entrance: _entranceAnimation,
        onToggle: _toggle,
        onOpenServers: () => _goTo(1),
        onOpenSubscriptions: () => _goTo(2),
        onToast: _toast,
      ),
      _ServersView(key: const ValueKey<int>(1), state: _state, onToast: _toast),
      _SubscriptionsView(
          key: const ValueKey<int>(2), state: _state, onToast: _toast),
      _SettingsView(
          key: const ValueKey<int>(3), state: _state, onToast: _toast),
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
              child: _AuroraBackground(
                  animation: _mapAnimation,
                  enabled: _state.settings.animations)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _TopBar(
                  subtitle: _state.isConnected ? 'تونل فعال' : 'آماده به اتصال',
                  connected: _state.isConnected,
                  onSettings: () => _goTo(3),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 340),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final curved = CurvedAnimation(
                          parent: animation, curve: Curves.easeOutCubic);
                      return FadeTransition(
                        opacity: curved,
                        child: SlideTransition(
                          position: Tween<Offset>(
                                  begin: const Offset(0, .035),
                                  end: Offset.zero)
                              .animate(curved),
                          child: child,
                        ),
                      );
                    },
                    child: views[_tab],
                  ),
                ),
                _BottomNav(index: _tab, onChanged: _goTo),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar(
      {required this.subtitle,
      required this.connected,
      required this.onSettings});

  final String subtitle;
  final bool connected;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 14, 8),
      child: Row(
        children: [
          _LogoMark(active: connected),
          const SizedBox(width: 11),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ZoomX',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                    height: 1.05),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: connected ? _green : _dim,
                      shape: BoxShape.circle,
                      boxShadow: connected
                          ? <BoxShadow>[
                              BoxShadow(color: _green.fade(.7), blurRadius: 6)
                            ]
                          : null,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(subtitle,
                      style: const TextStyle(
                          color: _muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
          const Spacer(),
          _GlassIconButton(
              icon: AppIcons.settings, onTap: onSettings, tooltip: 'تنظیمات'),
        ],
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: active
              ? <Color>[_green.fade(.32), _surface2]
              : <Color>[_blue.fade(.30), _surface2],
        ),
        border: Border.all(color: (active ? _green : _blue).fade(.45)),
        boxShadow: <BoxShadow>[
          BoxShadow(
              color: (active ? _green : _blue).fade(.22),
              blurRadius: 18,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Center(
        child: AppIcon(active ? AppIcons.shieldCheck : AppIcons.shield,
            size: 22, color: active ? _green : _blue),
      ),
    );
  }
}

/// Soft moving light behind the whole app; static when animations are off.
class _AuroraBackground extends StatelessWidget {
  const _AuroraBackground({required this.animation, required this.enabled});

  final Animation<double> animation;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => CustomPaint(
        painter: _AuroraPainter(
            enabled && animation.isAnimating ? animation.value : .25),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _bg);

    final upper = Offset(size.width * (.24 + .08 * math.sin(t * math.pi * 2)),
        size.height * .16);
    final lower = Offset(size.width * (.80 + .06 * math.cos(t * math.pi * 2)),
        size.height * .58);

    canvas.drawCircle(
      upper,
      size.width * .72,
      Paint()
        ..shader =
            RadialGradient(colors: <Color>[_blue.fade(.13), _blue.fade(0)])
                .createShader(
          Rect.fromCircle(center: upper, radius: size.width * .72),
        ),
    );
    canvas.drawCircle(
      lower,
      size.width * .62,
      Paint()
        ..shader =
            RadialGradient(colors: <Color>[_violet.fade(.10), _violet.fade(0)])
                .createShader(
          Rect.fromCircle(center: lower, radius: size.width * .62),
        ),
    );
    final top = Offset(size.width * .9, size.height * .04);
    canvas.drawCircle(
      top,
      size.width * .45,
      Paint()
        ..shader =
            RadialGradient(colors: <Color>[_cyan.fade(.07), _cyan.fade(0)])
                .createShader(
          Rect.fromCircle(center: top, radius: size.width * .45),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.t != t;
}

// ------------------------------------------------------------------- home
