import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/app_state.dart';
import 'src/models.dart';

part 'src/ui_widgets.dart';

const _bg = Color(0xFF08090D);
const _surface = Color(0xFF14171E);
const _surface2 = Color(0xFF1B202A);
const _line = Color(0xFF292F3B);
const _muted = Color(0xFF9AA3B2);
const _blue = Color(0xFF4B8DFF);
const _green = Color(0xFF27C86B);
const _red = Color(0xFFEF4359);
const _purple = Color(0xFF7359F5);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(ZoomXApp(state: state));
  if (state.settings.autoConnect) {
    // The built-in subscription is fetched in the background, so auto-connect
    // waits until there is actually a server to connect to.
    unawaited(Future<void>.delayed(const Duration(seconds: 5), () {
      if (state.settings.autoConnect && state.selectedNode != null && !state.isConnected) {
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
    return MaterialApp(
      title: 'ZoomX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _blue,
          secondary: _green,
          surface: _surface,
          error: _red,
        ),
        useMaterial3: true,
        splashFactory: InkSparkle.splashFactory,
        fontFamily: 'Roboto',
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

class _ZoomXHomePageState extends State<ZoomXHomePage> with TickerProviderStateMixin {
  late final AnimationController _mapAnimation;
  late final AnimationController _powerAnimation;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _mapAnimation = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
    _powerAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
      lowerBound: .96,
      upperBound: 1.04,
    )..repeat(reverse: true);
    _state.addListener(_onStateChanged);
    _syncAnimations();
  }

  void _syncAnimations() {
    final enabled = _state.settings.animations;
    if (enabled) {
      if (!_mapAnimation.isAnimating) _mapAnimation.repeat();
      if (!_powerAnimation.isAnimating) _powerAnimation.repeat(reverse: true);
    } else {
      if (_mapAnimation.isAnimating) _mapAnimation.stop();
      if (_powerAnimation.isAnimating) _powerAnimation.stop();
      _mapAnimation.value = .35;
      _powerAnimation.value = 1;
    }
  }

  void _onStateChanged() {
    _syncAnimations();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    _mapAnimation.dispose();
    _powerAnimation.dispose();
    super.dispose();
  }

  Route<void> _softPageRoute(Widget page) => PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(.08, 0), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      );

  void _openPage(Widget page) {
    Navigator.of(context).push(_softPageRoute(page)).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openAccount() => _openPage(AccountScreen(state: _state));

  void _openSettings() => _openPage(SettingsScreen(state: _state));

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: _surface2,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ));
  }

  Future<void> _toggle() async {
    final error = await _state.toggle();
    if (error != null) _toast(error);
    if (mounted) setState(() {});
  }

  void _showServers() {
    if (_state.activeNodes.isEmpty) {
      _openAccount();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, sheetSetState) => _SheetShell(
          height: MediaQuery.of(context).size.height * .78,
          child: Column(
            children: [
              const _SheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('سرورها', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                    ),
                    _TinyAction(
                      icon: Icons.speed_rounded,
                      label: 'تست پینگ',
                      onTap: () async {
                        await _state.testAllLatency();
                        sheetSetState(() {});
                      },
                    ),
                    const SizedBox(width: 6),
                    _TinyAction(
                      icon: Icons.tune_rounded,
                      label: 'اشتراک‌ها',
                      onTap: () {
                        Navigator.pop(context);
                        _openAccount();
                      },
                    ),
                  ],
                ),
              ),
              if (_state.busy)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 22),
                  child: LinearProgressIndicator(minHeight: 2, color: _blue, backgroundColor: _line),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _AutoServerTile(
                  selected: _state.automatic,
                  bestNode: _state.automatic ? _state.selectedNode : _pickedBestNode(_state.activeNodes),
                  onTap: () {
                    _state.setAutomatic();
                    sheetSetState(() {});
                    Navigator.pop(context);
                    _toast('حالت خودکار روشن شد.');
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 9),
                child: Row(
                  children: [
                    const Text('سرورهای این اشتراک',
                        style: TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(_state.activeSubscription?.name ?? '', style: const TextStyle(color: _muted, fontSize: 11)),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  itemCount: _state.activeNodes.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: _line, indent: 68),
                  itemBuilder: (context, index) {
                    final node = _state.activeNodes[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      onTap: () async {
                        await _state.selectNode(node);
                        if (context.mounted) Navigator.pop(context);
                        _toast('سرور «${node.name}» انتخاب شد.');
                      },
                      leading: _FlagBubble(flag: node.flag),
                      title: Text(node.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      subtitle: Text('${node.country} · ${node.protocol}',
                          style: const TextStyle(color: _muted, fontSize: 11)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _PingBadge(ping: node.ping),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'جزئیات سرور',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              Navigator.pop(context);
                              _openNodeManager(node);
                            },
                            icon: const Icon(Icons.info_outline_rounded, size: 19, color: _muted),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                child: _SmallNote(
                  text: _state.engineSummary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openNodeManager(ProxyNode node) {
    final nameController = TextEditingController(text: node.name);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _SheetShell(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 22),
              Row(
                children: [
                  _FlagBubble(flag: node.flag, size: 48),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(node.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 3),
                        Text(
                          '${node.country} · ${node.protocol} · ${node.ping > 0 ? '${faNum(node.ping)} ms' : 'بدون پاسخ'}',
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  _PingBadge(ping: node.ping),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: _surface2, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('آدرس: ${node.endpoint}',
                        textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, color: _muted)),
                    const SizedBox(height: 6),
                    Text('شبکه: ${node.network} · امنیت: ${node.security}'
                        '${node.sni != null ? ' · SNI: ${node.sni}' : ''}',
                        textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, color: _muted)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'نام نمایشی کانفیگ',
                  prefixIcon: Icon(Icons.edit_rounded),
                ),
              ),
              const SizedBox(height: 14),
              _PrimaryButton(
                label: 'انتخاب این سرور',
                icon: Icons.check_circle_outline_rounded,
                onTap: () {
                  _state.selectNode(node);
                  Navigator.pop(context);
                  _toast('سرور «${node.name}» انتخاب شد.');
                },
              ),
              const SizedBox(height: 9),
              _SecondaryButton(
                label: 'ذخیرهٔ نام',
                icon: Icons.save_outlined,
                onTap: () {
                  _state.renameNode(node, nameController.text);
                  Navigator.pop(context);
                  _toast('نام کانفیگ به‌روزرسانی شد.');
                },
              ),
              const SizedBox(height: 9),
              _SecondaryButton(
                label: 'کپی لینک کانفیگ',
                icon: Icons.copy_rounded,
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: nodeToLink(node)));
                  if (context.mounted) Navigator.pop(context);
                  _toast('لینک کانفیگ کپی شد.');
                },
              ),
              const SizedBox(height: 9),
              _SecondaryButton(
                label: 'تست تأخیر',
                icon: Icons.network_ping_rounded,
                onTap: () async {
                  await _state.testLatency(node);
                  if (context.mounted) Navigator.pop(context);
                  _toast(node.ping > 0 ? 'تأخیر: ${faNum(node.ping)} میلی‌ثانیه' : 'سرور پاسخ نداد.');
                },
              ),
              const SizedBox(height: 9),
              _SecondaryButton(
                label: 'حذف کانفیگ',
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: () {
                  _state.deleteNode(node);
                  Navigator.pop(context);
                  _toast('کانفیگ حذف شد.');
                },
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(nameController.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _state.selectedNode;
    final connected = _state.isConnected;
    final statusColor = _state.status == VpnStatus.error
        ? _red
        : connected
            ? _green
            : Colors.white;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_bg, Color(0xFF0A0D14), _bg],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 12, 19, 4),
                  child: Row(
                    children: [
                      _RoundIconButton(icon: Icons.settings_rounded, onTap: _openSettings, tooltip: 'تنظیمات'),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('ZoomX',
                              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: .2)),
                          const SizedBox(width: 9),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset('assets/zoomx_mark.png', width: 35, height: 35, fit: BoxFit.cover),
                          ),
                        ],
                      ),
                      const Spacer(),
                      _RoundIconButton(icon: Icons.person_rounded, onTap: _openAccount, tooltip: 'اشتراک‌ها'),
                    ],
                  ),
                ),
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_state.settings.showMap)
                        Positioned(
                          top: 5,
                          left: 0,
                          right: 0,
                          height: 330,
                          child: AnimatedBuilder(
                            animation: _mapAnimation,
                            builder: (context, _) => CustomPaint(
                              painter: _WorldMapPainter(_mapAnimation.value),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 380),
                              transitionBuilder: (child, animation) => FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                    scale: Tween<double>(begin: .94, end: 1).animate(animation), child: child),
                              ),
                              child: Text(
                                _state.statusLabel,
                                key: ValueKey(_state.status),
                                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: statusColor),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              selected == null
                                  ? 'برای شروع یک اشتراک اضافه کن'
                                  : _state.automatic
                                      ? 'خودکار: ${selected.name}'
                                      : 'انتخاب دستی: ${selected.name}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _muted, fontSize: 12),
                            ),
                            const SizedBox(height: 32),
                            ScaleTransition(
                              scale: _powerAnimation,
                              child: _PowerPreviewButton(
                                active: connected,
                                onTap: _state.isBusy ? () {} : _toggle,
                              ),
                            ),
                            const SizedBox(height: 17),
                            if (connected)
                              _SmallNote(
                                text: '${formatBytes(_state.upBytes)} ارسال · '
                                    '${formatBytes(_state.downBytes)} دریافت · ${_state.activeCore}',
                              )
                            else
                              _SmallNote(
                                text: _state.status == VpnStatus.error && _state.statusMessage.isNotEmpty
                                    ? _state.statusMessage
                                    : _state.engineSummary,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _HomeInfoPanel(
                  subscription: _state.activeSubscription,
                  serverTitle: selected?.name ?? 'سرور انتخاب نشده',
                  serverSubtitle: _state.activeNodes.isEmpty
                      ? 'هیچ سروری بارگذاری نشده'
                      : '${faNum(_state.activeNodes.length)} سرور · ${_state.automatic ? 'انتخاب خودکار' : 'انتخاب دستی'}',
                  busy: _state.busy,
                  onServerTap: _showServers,
                  onAccountTap: _openAccount,
                  onRefresh: () async {
                    final sub = _state.activeSubscription;
                    if (sub == null) return;
                    final message = await _state.refreshSubscription(sub);
                    _toast(message);
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

ProxyNode? _pickedBestNode(List<ProxyNode> nodes) {
  final measured = nodes.where((node) => node.ping > 0).toList();
  if (measured.isEmpty) return nodes.isEmpty ? null : nodes.first;
  final sorted = <ProxyNode>[...measured]..sort((a, b) => a.ping.compareTo(b.ping));
  return sorted.first;
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final Set<String> _expanded = <String>{};

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
    for (final item in _state.subscriptions) {
      _expanded.add(item.id);
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      backgroundColor: _surface2,
      duration: const Duration(seconds: 3),
    ));
  }

  Future<void> _addContent() async {
    final controller = TextEditingController();
    final pasted = await Clipboard.getData('text/plain');
    if (pasted?.text != null && (pasted!.text!.startsWith('http') || pasted.text!.contains('://'))) {
      controller.text = pasted.text!;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'افزودن اشتراک یا کانفیگ',
        description: 'لینک اشتراک (http/https) یا خود لینک کانفیگ را بچسبان: '
            'vless، vmess، trojan، ss، hysteria2 یا tuic. متن base64 هم قبول است.',
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'لینک', hintText: 'https://…/sub'),
        ),
        primaryLabel: 'افزودن',
        onPrimary: () async {
          final value = controller.text.trim();
          if (value.isEmpty) return;
          Navigator.pop(dialogContext);
          final message = await _state.importContent(value);
          _notice(message);
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _renameSubscription(ProxySubscription subscription) async {
    final controller = TextEditingController(text: subscription.name);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'تغییر نام اشتراک',
        content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'نام جدید')),
        primaryLabel: 'ذخیره',
        onPrimary: () {
          _state.renameSubscription(subscription, controller.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _deleteSubscription(ProxySubscription subscription) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'حذف اشتراک؟',
        description: '«${subscription.name}» و ${faNum(subscription.nodes.length)} سرور آن از گوشی پاک می‌شوند.',
        primaryLabel: 'حذف',
        danger: true,
        onPrimary: () {
          _state.deleteSubscription(subscription);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  Future<void> _addNodeDialog(ProxySubscription subscription) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _DarkDialog(
        title: 'افزودن کانفیگ به این اشتراک',
        description: 'لینک کانفیگ یا متن base64 را بچسبان.',
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'لینک کانفیگ'),
        ),
        primaryLabel: 'افزودن',
        onPrimary: () async {
          final value = controller.text.trim();
          if (value.isEmpty) return;
          Navigator.pop(dialogContext);
          final parsed = await _state.importContentTo(subscription, value);
          _notice(parsed);
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _openNode(ProxyNode node) async {
    final controller = TextEditingController(text: node.name);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _SheetShell(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 18),
              Row(
                children: [
                  _FlagBubble(flag: node.flag, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(node.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        Text(
                          '${node.protocol} · ${node.ping > 0 ? '${faNum(node.ping)} ms' : 'بدون پاسخ'}',
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(controller: controller, decoration: const InputDecoration(labelText: 'نام کانفیگ')),
              const SizedBox(height: 12),
              _PrimaryButton(
                label: 'ذخیره تغییرات',
                icon: Icons.save_rounded,
                onTap: () {
                  _state.renameNode(node, controller.text);
                  Navigator.pop(sheetContext);
                },
              ),
              const SizedBox(height: 9),
              _SecondaryButton(
                label: 'حذف کانفیگ',
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: () {
                  _state.deleteNode(node);
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _state.settings;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _PageHeader(title: 'اشتراک‌ها', onBack: () => Navigator.pop(context)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _ProfileCard(
                    title: 'حساب محلی ZoomX',
                    subtitle: 'اشتراک‌ها روی همین گوشی می‌مانند و جایی فرستاده نمی‌شوند',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _SmallOutlineButton(
                          label: _state.busy ? 'در حال به‌روزرسانی…' : 'به‌روزرسانی همه',
                          icon: Icons.sync_rounded,
                          onTap: _state.busy
                              ? () {}
                              : () async {
                                  final message = await _state.refreshAll();
                                  _notice(message);
                                },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SmallOutlineButton(
                          label: _state.busy ? 'در حال تست…' : 'تست همهٔ پینگ‌ها',
                          icon: Icons.speed_rounded,
                          onTap: _state.busy ? () {} : () => _state.testAllLatency(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  const _SectionTitle('اشتراک‌ها و کانفیگ‌ها'),
                  const SizedBox(height: 10),
                  if (_state.subscriptions.isEmpty)
                    const _EmptyCard(
                      icon: Icons.layers_clear_rounded,
                      title: 'هنوز اشتراکی اضافه نشده',
                      subtitle: 'یک لینک اشتراک یا لینک کانفیگ اضافه کن تا سرورها اینجا نمایش داده شوند.',
                    ),
                  ..._state.subscriptions.map((subscription) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _SubscriptionCard(
                          subscription: subscription,
                          active: subscription.id == _state.activeSubscription?.id,
                          expanded: _expanded.contains(subscription.id),
                          onToggleExpanded: () => setState(() {
                            if (!_expanded.add(subscription.id)) _expanded.remove(subscription.id);
                          }),
                          onSelect: () {
                            _state.setActiveSubscription(subscription.id);
                            _notice('اشتراک «${subscription.name}» فعال شد.');
                          },
                          onRename: () => _renameSubscription(subscription),
                          onDelete: () => _deleteSubscription(subscription),
                          onAddNode: () => _addNodeDialog(subscription),
                          onNodeTap: _openNode,
                          onRefresh: () async {
                            final message = await _state.refreshSubscription(subscription);
                            _notice(message);
                          },
                        ),
                      )),
                  _PrimaryButton(
                    label: 'افزودن اشتراک یا کانفیگ',
                    icon: Icons.add_link_rounded,
                    onTap: _addContent,
                  ),
                  const SizedBox(height: 27),
                  const _SectionTitle('اتصال'),
                  const SizedBox(height: 10),
                  _SettingsCard(
                    children: [
                      _SettingValueRow(
                        icon: Icons.memory_rounded,
                        iconColor: _blue,
                        title: 'هستهٔ اتصال',
                        value: settings.core.label,
                        subtitle: _state.xrayAvailable
                            ? 'Xray برای VLESS/VMess/Trojan/SS و sing-box برای همهٔ پروتکل‌ها'
                            : 'Xray روی این معماری نصب نشده است',
                        onTap: () {
                          _state.settings.core =
                              settings.core == CoreKind.singBox ? CoreKind.xray : CoreKind.singBox;
                          _state.setSettings((_) {});
                          _notice('هستهٔ بعدی اتصال: ${_state.settings.core.label}');
                        },
                      ),
                      _SettingSwitchRow(
                        icon: Icons.home_rounded,
                        iconColor: _green,
                        title: 'سایت‌های ایرانی مستقیم',
                        subtitle: 'قانون geoip/geosite ایران در config هسته',
                        value: settings.directIran,
                        onChanged: (value) => _state.setSettings((draft) => draft.directIran = value),
                      ),
                      _SettingSwitchRow(
                        icon: Icons.shield_rounded,
                        iconColor: _red,
                        title: 'مسدود کردن تبلیغات',
                        subtitle: 'قانون reject برای دامنه‌های تبلیغاتی',
                        value: settings.adBlock,
                        onChanged: (value) => _state.setSettings((draft) => draft.adBlock = value),
                      ),
                      _SettingValueRow(
                        icon: Icons.alt_route_rounded,
                        iconColor: const Color(0xFF06B6D4),
                        title: 'تونل‌سازی جداگانه',
                        value: 'همهٔ برنامه‌ها',
                        subtitle: 'خودِ ZoomX از تونل خارج می‌شود تا حلقه ایجاد نشود',
                        onTap: () => _notice('در این نسخه همهٔ برنامه‌ها از تونل عبور می‌کنند.'),
                      ),
                      _SettingValueRow(
                        icon: Icons.dns_rounded,
                        iconColor: const Color(0xFF9199A8),
                        title: 'MTU تونل',
                        value: faNum(settings.mtu),
                        onTap: () {
                          _state.setSettings((draft) => draft.mtu = draft.mtu == 1500 ? 1400 : 1500);
                          _notice('MTU روی ${faNum(_state.settings.mtu)} تنظیم شد.');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const _SectionTitle('عمومی'),
                  const SizedBox(height: 10),
                  _SettingsCard(
                    children: [
                      _SettingSwitchRow(
                        icon: Icons.bolt_rounded,
                        iconColor: const Color(0xFFF5AD24),
                        title: 'اتصال خودکار در شروع',
                        subtitle: 'با باز شدن برنامه، آخرین سرور وصل می‌شود',
                        value: settings.autoConnect,
                        onChanged: (value) => _state.setSettings((draft) => draft.autoConnect = value),
                      ),
                      _SettingValueRow(
                        icon: Icons.article_rounded,
                        iconColor: _purple,
                        title: 'گزارش اتصال',
                        value: '${faNum(_state.logs.length)} خط',
                        onTap: () => showLogsSheet(context, _state),
                      ),
                      _SettingValueRow(
                        icon: Icons.info_rounded,
                        iconColor: const Color(0xFF8792A4),
                        title: 'دربارهٔ ZoomX',
                        value: 'نسخهٔ ۳.۱',
                        onTap: () => showAboutDialog(
                          context: context,
                          applicationName: 'ZoomX',
                          applicationVersion: '3.1.0 (build 4)',
                          children: <Widget>[
                            Text('هسته‌ها: ${_state.engineSummary}', style: const TextStyle(fontSize: 12)),
                            const SizedBox(height: 6),
                            Text('معماری دستگاه: ${_state.engineInfo['abi'] ?? 'نامشخص'}',
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _SmallNote(
                    text: 'اشتراک‌ها و تنظیمات روی خود گوشی ذخیره می‌شوند. اتصال از طریق VpnService اندروید '
                        'و هستهٔ همراه برنامه انجام می‌شود.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = _state.settings;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _PageHeader(title: 'تنظیمات', onBack: () => Navigator.pop(context)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _ProfileCard(title: 'ZoomX', subtitle: _state.engineSummary),
                  const SizedBox(height: 25),
                  const _SectionTitle('هسته و شبکه'),
                  const SizedBox(height: 10),
                  _SettingsCard(children: [
                    _SettingSwitchRow(
                      icon: Icons.home_rounded,
                      iconColor: _green,
                      title: 'سایت‌های ایرانی مستقیم',
                      value: settings.directIran,
                      onChanged: (value) => _state.setSettings((draft) => draft.directIran = value),
                    ),
                    _SettingSwitchRow(
                      icon: Icons.shield_rounded,
                      iconColor: _red,
                      title: 'مسدود کردن تبلیغات',
                      value: settings.adBlock,
                      onChanged: (value) => _state.setSettings((draft) => draft.adBlock = value),
                    ),
                    _SettingValueRow(
                      icon: Icons.memory_rounded,
                      iconColor: _blue,
                      title: 'هستهٔ اتصال',
                      value: settings.core.label,
                      onTap: () {
                        _state.settings.core = settings.core == CoreKind.singBox ? CoreKind.xray : CoreKind.singBox;
                        _state.setSettings((_) {});
                      },
                    ),
                    _SettingValueRow(
                      icon: Icons.dns_rounded,
                      iconColor: const Color(0xFF9199A8),
                      title: 'MTU',
                      value: faNum(settings.mtu),
                      onTap: () => _state.setSettings(
                          (draft) => draft.mtu = draft.mtu == 1500 ? 1400 : 1500),
                    ),
                    _SettingSwitchRow(
                      icon: Icons.bolt_rounded,
                      iconColor: const Color(0xFFF5AD24),
                      title: 'اتصال خودکار',
                      value: settings.autoConnect,
                      onChanged: (value) => _state.setSettings((draft) => draft.autoConnect = value),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  const _SectionTitle('نمایش'),
                  const SizedBox(height: 10),
                  _SettingsCard(children: [
                    _SettingSwitchRow(
                      icon: Icons.public_rounded,
                      iconColor: _green,
                      title: 'نمایش نقشهٔ جهان',
                      value: settings.showMap,
                      onChanged: (value) => _state.setSettings((draft) => draft.showMap = value),
                    ),
                    _SettingSwitchRow(
                      icon: Icons.animation_rounded,
                      iconColor: _blue,
                      title: 'انیمیشن‌ها',
                      value: settings.animations,
                      onChanged: (value) => _state.setSettings((draft) => draft.animations = value),
                    ),
                    const _StaticSettingRow(
                      icon: Icons.language_rounded,
                      iconColor: Color(0xFF06B6D4),
                      title: 'زبان برنامه',
                      value: 'فارسی',
                    ),
                  ]),
                  const SizedBox(height: 20),
                  const _SectionTitle('عیب‌یابی'),
                  const SizedBox(height: 10),
                  _SettingsCard(children: [
                    _SettingValueRow(
                      icon: Icons.article_rounded,
                      iconColor: _purple,
                      title: 'گزارش زندهٔ اتصال',
                      value: '${faNum(_state.logs.length)} خط',
                      onTap: () => showLogsSheet(context, _state),
                    ),
                    _SettingValueRow(
                      icon: Icons.speed_rounded,
                      iconColor: const Color(0xFFF5AD24),
                      title: 'تست تأخیر همهٔ سرورها',
                      onTap: () => _state.testAllLatency(),
                    ),
                    _SettingValueRow(
                      icon: Icons.info_rounded,
                      iconColor: const Color(0xFF8792A4),
                      title: 'نسخه',
                      value: '3.1.0 (build 4)',
                      onTap: () {},
                    ),
                  ]),
                  const SizedBox(height: 18),
                  const _SmallNote(
                    text: 'هسته‌ها به‌صورت باینری در APK هستند و بدون تنظیم اضافه اجرا می‌شوند.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showLogsSheet(BuildContext context, AppState state) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AnimatedBuilder(
      animation: state,
      builder: (context, _) => _SheetShell(
        height: MediaQuery.of(context).size.height * .8,
        child: Column(
          children: [
            const _SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('گزارش اتصال', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  ),
                  _TinyAction(
                    icon: Icons.copy_rounded,
                    label: 'کپی',
                    onTap: () => Clipboard.setData(ClipboardData(text: state.logs.join('\n'))),
                  ),
                  const SizedBox(width: 6),
                  _TinyAction(
                    icon: Icons.delete_sweep_rounded,
                    label: 'پاک‌سازی',
                    onTap: state.clearLogs,
                  ),
                ],
              ),
            ),
            Expanded(
              child: state.logs.isEmpty
                  ? const Center(
                      child: Text('هنوز چیزی ثبت نشده است.', style: TextStyle(color: _muted, fontSize: 12)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                      itemCount: state.logs.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          state.logs[index],
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 10.5, color: _muted, fontFamily: 'monospace'),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
