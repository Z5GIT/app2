import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config_builder.dart';
import 'ip_info.dart';
import 'link_parser.dart';
import 'models.dart';
import 'vpn_channel.dart';

enum VpnStatus { disconnected, connecting, connected, disconnecting, error }

/// Single source of truth for the app: persisted subscriptions, the active
/// node, live tunnel state, traffic counters, the public IP on both sides of
/// the tunnel and core logs.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  static const String _storageKey = 'zoomx.v4.state';
  static const int _maxLogLines = 400;

  /// Subscription the app ships with. It behaves like any other subscription:
  /// users can refresh or delete it, and it is only seeded once per install.
  static const String officialSubscriptionUrl =
      'https://raw.githubusercontent.com/Z5GIT/amir/main/fast/sub/normal';
  static const String officialSubscriptionName = 'سرورهای ZoomX';
  static const String _officialSeededKey = 'zoomx.official.seeded';

  final SharedPreferences _prefs;
  final List<ProxySubscription> subscriptions = <ProxySubscription>[];
  final List<String> logs = <String>[];

  AppSettings settings = AppSettings();
  String? activeSubscriptionId;
  String? selectedNodeId;
  bool automatic = true;

  VpnStatus status = VpnStatus.disconnected;
  String statusMessage = '';
  int upBytes = 0;
  int downBytes = 0;
  DateTime? connectedAt;
  String activeCore = 'sing-box';
  Map<String, dynamic> engineInfo = <String, dynamic>{};
  bool busy = false;

  /// Public IP of the phone before the tunnel (or while it is down).
  IpInfo? directIp;

  /// Public IP as reported from inside the tunnel.
  IpInfo? tunnelIp;

  bool ipBusy = false;
  DateTime? ipCheckedAt;

  /// Node that is actually powering the running tunnel.
  String? connectedNodeId;

  /// Countdown of the automatic server sweep, in seconds.
  int probeCountdown = AppSettings.probeInterval.inSeconds;
  DateTime? lastProbeAt;
  int lastProbeCount = 0;
  int autoSwitches = 0;
  int? bestPing;

  StreamSubscription<VpnEvent>? _eventSub;
  Timer? _ticker;
  bool _probing = false;
  bool _connecting = false;
  DateTime? _lastSwitchAt;
  DateTime? _probePausedUntil;
  DateTime? _tunnelIpAt;
  final Map<String, DateTime> _failedNodes = <String, DateTime>{};
  int _tunnelIpTicks = 0;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final state = AppState._(prefs);
    state._restore();
    state._listen();
    state._seedOfficialSubscription();
    state.engineInfo =
        await VpnChannel.engineInfo().catchError((_) => <String, dynamic>{});
    unawaited(state.refreshDirectIp());
    return state;
  }

  // ---------------------------------------------------------------- getters

  ProxySubscription? get activeSubscription {
    for (final item in subscriptions) {
      if (item.id == activeSubscriptionId) return item;
    }
    return subscriptions.isEmpty ? null : subscriptions.first;
  }

  List<ProxyNode> get activeNodes =>
      activeSubscription?.nodes ?? const <ProxyNode>[];

  List<ProxyNode> get allNodes =>
      subscriptions.expand((item) => item.nodes).toList();

  ProxyNode? get selectedNode {
    final nodes = activeNodes;
    if (nodes.isEmpty) return null;
    if (automatic) {
      final measured = nodes.where((node) => node.ping > 0).toList();
      final pool = measured.isEmpty ? nodes : measured;
      final sorted = <ProxyNode>[...pool]
        ..sort((a, b) => a.ping.compareTo(b.ping));
      return sorted.first;
    }
    for (final node in nodes) {
      if (node.id == selectedNodeId) return node;
    }
    return nodes.first;
  }

  ProxyNode? get connectedNode {
    final id = connectedNodeId;
    if (id == null) return null;
    for (final node in allNodes) {
      if (node.id == id) return node;
    }
    return null;
  }

  bool get isBusy =>
      status == VpnStatus.connecting || status == VpnStatus.disconnecting;

  bool get hasNodes => allNodes.isNotEmpty;

  bool get isConnected => status == VpnStatus.connected;

  /// Automatic mode sweeps the servers every 10 seconds and keeps the tunnel
  /// on the fastest one.
  bool get autoProbeEnabled =>
      automatic && settings.autoSwitch && activeNodes.length > 1;

  int get probeSeconds => AppSettings.probeInterval.inSeconds;

  IpInfo? get originIp => directIp;

  IpInfo? get exitIp => isConnected ? tunnelIp : null;

  /// The IP the user is currently presenting to the internet.
  IpInfo? get currentIp => isConnected ? (tunnelIp ?? directIp) : directIp;

  bool get ipChanged =>
      isConnected &&
      tunnelIp != null &&
      directIp != null &&
      tunnelIp!.ip != directIp!.ip;

  String get statusLabel {
    switch (status) {
      case VpnStatus.connected:
        return 'متصل';
      case VpnStatus.connecting:
        return 'در حال اتصال…';
      case VpnStatus.disconnecting:
        return 'در حال قطع…';
      case VpnStatus.error:
        return 'خطا';
      case VpnStatus.disconnected:
        return 'آماده';
    }
  }

  String get statusHint {
    switch (status) {
      case VpnStatus.connected:
        final node = connectedNode ?? selectedNode;
        return node == null ? 'تونل برقرار است' : 'از مسیر ${node.name}';
      case VpnStatus.connecting:
        return statusMessage.isEmpty
            ? 'در حال آماده‌سازی هسته…'
            : statusMessage;
      case VpnStatus.disconnecting:
        return 'در حال بستن تونل…';
      case VpnStatus.error:
        return statusMessage.isEmpty ? 'اتصال ناموفق بود' : statusMessage;
      case VpnStatus.disconnected:
        return automatic ? 'حالت خودکار: سریع‌ترین سرور' : 'انتخاب دستی سرور';
    }
  }

  Duration get sessionDuration {
    final start = connectedAt;
    if (start == null) return Duration.zero;
    return DateTime.now().difference(start);
  }

  /// Which engine [resolveCore] picks right now.
  CoreKind get resolvedCore {
    final node = selectedNode;
    if (node == null) return CoreKind.singBox;
    return resolveCore(node, settings, xrayAvailable: xrayAvailable);
  }

  // -------------------------------------------------------------- lifecycle

  void _restore() {
    final raw =
        _prefs.getString(_storageKey) ?? _prefs.getString('zoomx.v3.state');
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        settings = AppSettings.fromJson(
            Map<String, dynamic>.from(data['settings'] as Map? ?? const {}));
        activeSubscriptionId = data['activeSubscriptionId'] as String?;
        selectedNodeId = data['selectedNodeId'] as String?;
        automatic = data['automatic'] != false;
        directIp = IpInfo.fromJson(
          data['directIp'] == null
              ? null
              : Map<String, dynamic>.from(data['directIp'] as Map),
        );
        for (final item
            in (data['subscriptions'] as List<dynamic>? ?? const <dynamic>[])) {
          subscriptions.add(ProxySubscription.fromJson(
              Map<String, dynamic>.from(item as Map)));
        }
      } catch (error) {
        logs.add('بازیابی تنظیمات ناموفق بود: $error');
      }
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _seedOfficialSubscription() {
    if (_prefs.getBool(_officialSeededKey) == true) return;
    _prefs.setBool(_officialSeededKey, true);
    if (subscriptions.any((item) => item.url == officialSubscriptionUrl))
      return;
    final entry = ProxySubscription(
      id: 'sub-official',
      name: officialSubscriptionName,
      kind: 'اشتراک پیش‌فرض',
      nodes: <ProxyNode>[],
      url: officialSubscriptionUrl,
    );
    subscriptions.insert(0, entry);
    activeSubscriptionId ??= entry.id;
    unawaited(_loadOfficial(entry));
    unawaited(_persist());
  }

  Future<void> _loadOfficial(ProxySubscription entry) async {
    final message =
        await _importSubscriptionUrl(officialSubscriptionUrl, entry.name);
    if (!message.contains('بارگذاری')) _pushLog(message);
    notifyListeners();
  }

  Future<void> _persist() async {
    await _prefs.setString(
      _storageKey,
      jsonEncode(<String, dynamic>{
        'settings': settings.toJson(),
        'activeSubscriptionId': activeSubscriptionId,
        'selectedNodeId': selectedNodeId,
        'automatic': automatic,
        'directIp': directIp?.toJson(),
        'subscriptions': subscriptions.map((item) => item.toJson()).toList(),
      }),
    );
  }

  void _listen() {
    _eventSub = VpnChannel.events.listen((event) {
      switch (event.type) {
        case 'state':
          switch (event.state) {
            case 'connected':
              status = VpnStatus.connected;
              connectedAt = DateTime.now();
              connectedNodeId = selectedNodeId ?? connectedNodeId;
              _tunnelIpTicks = 0;
              _failedNodes.clear();
              unawaited(_refreshTunnelIpSoon());
              break;
            case 'connecting':
              status = VpnStatus.connecting;
              break;
            case 'stopped':
              status = VpnStatus.disconnected;
              connectedAt = null;
              connectedNodeId = null;
              tunnelIp = null;
              upBytes = 0;
              downBytes = 0;
              unawaited(refreshDirectIp());
              break;
            case 'error':
              status = VpnStatus.error;
              connectedAt = null;
              connectedNodeId = null;
              tunnelIp = null;
              _probePausedUntil =
                  DateTime.now().add(const Duration(seconds: 30));
              unawaited(refreshDirectIp());
              break;
          }
          statusMessage = event.message;
          if (statusMessage.isNotEmpty) _pushLog(statusMessage);
          notifyListeners();
        case 'log':
          _pushLog(event.line);
          notifyListeners();
        case 'stats':
          upBytes = event.up;
          downBytes = event.down;
          notifyListeners();
      }
    });
  }

  void _onTick() {
    var changed = false;

    if (isConnected) {
      changed = true;
      _tunnelIpTicks++;
      // Re-check the tunneled IP regularly: a server can change its exit node
      // and the map has to follow it.
      if (_tunnelIpTicks % 15 == 0 && !ipBusy)
        unawaited(refreshTunnelIp(silent: true));
    }

    if (autoProbeEnabled) {
      changed = true;
      probeCountdown--;
      if (probeCountdown <= 0) {
        probeCountdown = probeSeconds;
        unawaited(_autoProbe());
      }
    } else if (probeCountdown != probeSeconds) {
      probeCountdown = probeSeconds;
      changed = true;
    }

    if (changed) notifyListeners();
  }

  void _pushLog(String line) {
    final clean = line.trim();
    if (clean.isEmpty) return;
    final stamp = DateTime.now();
    final prefix =
        '${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}:${stamp.second.toString().padLeft(2, '0')}';
    logs.add('$prefix  $clean');
    if (logs.length > _maxLogLines)
      logs.removeRange(0, logs.length - _maxLogLines);
  }

  void clearLogs() {
    logs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------- edit model

  Future<void> setSettings(void Function(AppSettings draft) update) async {
    update(settings);
    probeCountdown = probeSeconds;
    await _persist();
    notifyListeners();
  }

  Future<void> setActiveSubscription(String? id) async {
    activeSubscriptionId = id;
    automatic = true;
    selectedNodeId = activeNodes.isEmpty ? null : activeNodes.first.id;
    probeCountdown = probeSeconds;
    await _persist();
    notifyListeners();
  }

  Future<void> selectNode(ProxyNode? node) async {
    if (node == null) {
      automatic = true;
    } else {
      automatic = false;
      selectedNodeId = node.id;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> setAutomatic() async {
    automatic = true;
    probeCountdown = probeSeconds;
    await _persist();
    notifyListeners();
  }

  Future<void> renameNode(ProxyNode node, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    node.name = trimmed;
    await _persist();
    notifyListeners();
  }

  Future<void> deleteNode(ProxyNode node) async {
    for (final item in subscriptions) {
      item.nodes.removeWhere((candidate) => candidate.id == node.id);
    }
    if (selectedNodeId == node.id) selectedNodeId = null;
    await _persist();
    notifyListeners();
  }

  Future<void> renameSubscription(ProxySubscription item, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    item.name = trimmed;
    await _persist();
    notifyListeners();
  }

  Future<void> deleteSubscription(ProxySubscription item) async {
    if (isConnected) await disconnect();
    subscriptions.removeWhere((candidate) => candidate.id == item.id);
    if (activeSubscriptionId == item.id) {
      activeSubscriptionId =
          subscriptions.isEmpty ? null : subscriptions.first.id;
    }
    await _persist();
    notifyListeners();
  }

  // -------------------------------------------------------------- importing

  /// Accepts a subscription URL, a single share link, or a base64 blob.
  Future<String> importContent(String input, {String? name}) async {
    final text = input.trim();
    if (text.isEmpty) return 'ورودی خالی است.';

    if (text.startsWith('http://') || text.startsWith('https://')) {
      return _importSubscriptionUrl(text, name);
    }

    final parsed = LinkParser.parseSubscription(text);
    if (parsed.nodes.isEmpty) {
      return 'هیچ کانفیگ معتبری در این متن پیدا نشد.';
    }

    final target = activeSubscription;
    if (target != null && target.url == null) {
      _mergeNodes(target, parsed.nodes);
      await _persist();
      notifyListeners();
      return '${faNum(parsed.nodes.length)} کانفیگ به «${target.name}» اضافه شد.';
    }

    final created = ProxySubscription(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      name: name ?? 'کانفیگ دستی',
      kind: 'کانفیگ تکی',
      nodes: parsed.nodes,
    );
    subscriptions.add(created);
    activeSubscriptionId ??= created.id;
    await _persist();
    notifyListeners();
    return '${faNum(parsed.nodes.length)} کانفیگ به‌عنوان «${created.name}» ذخیره شد.';
  }

  /// Adds one or more share links directly into an existing subscription.
  Future<String> importContentTo(ProxySubscription target, String input) async {
    final parsed = LinkParser.parseSubscription(input.trim());
    if (parsed.nodes.isEmpty) return 'هیچ کانفیگ معتبری پیدا نشد.';
    _mergeNodes(target, parsed.nodes);
    await _persist();
    notifyListeners();
    return '${faNum(parsed.nodes.length)} کانفیگ به «${target.name}» اضافه شد.';
  }

  Future<String> _importSubscriptionUrl(String url, String? name) async {
    try {
      final response = await http.get(Uri.parse(url), headers: <String, String>{
        'User-Agent': 'ZoomX/3.2 (Flutter)'
      }).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        return 'دانلود اشتراک ناموفق بود (HTTP ${faNum(response.statusCode)}).';
      }
      final parsed = LinkParser.parseSubscription(
        utf8.decode(response.bodyBytes, allowMalformed: true),
        headers: response.headers,
      );
      if (parsed.nodes.isEmpty) {
        return 'این لینک هیچ کانفیگ شناخته‌شده‌ای برنگرداند.';
      }
      final info = _parseUserInfo(parsed.quotaRaw);
      final existing = subscriptions.where((item) => item.url == url).toList();
      late ProxySubscription target;
      if (existing.isNotEmpty) {
        target = existing.first;
        target.nodes
          ..clear()
          ..addAll(parsed.nodes);
      } else {
        target = ProxySubscription(
          id: 'sub-${DateTime.now().millisecondsSinceEpoch}',
          name: name ?? _guessName(url),
          kind: 'لینک اشتراک',
          nodes: parsed.nodes,
          url: url,
        );
        subscriptions.add(target);
      }
      target
        ..quotaRaw = parsed.quotaRaw
        ..downloadBytes = info['download'] ?? target.downloadBytes
        ..uploadBytes = info['upload'] ?? target.uploadBytes
        ..totalBytes = info['total'] ?? target.totalBytes
        ..expireAt = info['expire'] != null
            ? DateTime.fromMillisecondsSinceEpoch((info['expire']! * 1000))
            : target.expireAt;
      activeSubscriptionId ??= target.id;
      if (selectedNodeId == null && target.nodes.isNotEmpty)
        selectedNodeId = target.nodes.first.id;
      await _persist();
      notifyListeners();
      return '${faNum(parsed.nodes.length)} کانفیگ از «${target.name}» بارگذاری شد.';
    } catch (error) {
      return 'اتصال به لینک اشتراک ناموفق بود: $error';
    }
  }

  Map<String, int> _parseUserInfo(String? header) {
    if (header == null) return <String, int>{};
    final result = <String, int>{};
    for (final part in header.split(';')) {
      final index = part.indexOf('=');
      if (index < 0) continue;
      final key = part.substring(0, index).trim().toLowerCase();
      final value = int.tryParse(part.substring(index + 1).trim());
      if (value != null) result[key] = value;
    }
    return result;
  }

  String _guessName(String url) {
    try {
      final host = Uri.parse(url).host;
      return host.isEmpty ? 'اشتراک جدید' : host;
    } catch (_) {
      return 'اشتراک جدید';
    }
  }

  void _mergeNodes(ProxySubscription target, List<ProxyNode> incoming) {
    final ids = target.nodes.map((node) => node.id).toSet();
    for (final node in incoming) {
      if (ids.add(node.id)) target.nodes.add(node);
    }
    selectedNodeId ??= target.nodes.isEmpty ? null : target.nodes.first.id;
  }

  Future<String> refreshSubscription(ProxySubscription item) async {
    final url = item.url;
    if (url == null) return 'این اشتراک لینک آنلاین ندارد.';
    busy = true;
    notifyListeners();
    final result = await _importSubscriptionUrl(url, item.name);
    busy = false;
    notifyListeners();
    return result;
  }

  Future<String> refreshAll() async {
    final remote = subscriptions.where((item) => item.url != null).toList();
    if (remote.isEmpty) return 'اشتراک آنلاینی برای به‌روزرسانی وجود ندارد.';
    busy = true;
    notifyListeners();
    var total = 0;
    for (final item in remote) {
      final result = await _importSubscriptionUrl(item.url!, item.name);
      if (!result.contains('ناموفق')) total += item.nodes.length;
    }
    busy = false;
    notifyListeners();
    await testAllLatency();
    return 'به‌روزرسانی انجام شد (${faNum(total)} کانفیگ).';
  }

  // ---------------------------------------------------------------- latency

  Future<int> measurePing(ProxyNode node,
      {Duration timeout = const Duration(seconds: 5)}) async {
    final watch = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(node.host, node.port, timeout: timeout);
      final elapsed = watch.elapsedMilliseconds;
      node.ping = elapsed <= 0 ? 1 : elapsed;
      return node.ping;
    } catch (_) {
      node.ping = -1;
      return -1;
    } finally {
      socket?.destroy();
    }
  }

  Future<void> testLatency(ProxyNode node) async {
    await measurePing(node);
    notifyListeners();
  }

  Future<void> testAllLatency() async {
    final nodes = allNodes;
    if (nodes.isEmpty) return;
    busy = true;
    notifyListeners();
    await Future.wait(nodes.map((node) => measurePing(node)));
    busy = false;
    lastProbeAt = DateTime.now();
    lastProbeCount = nodes.length;
    _updateBest();
    probeCountdown = probeSeconds;
    await _persist();
    notifyListeners();
  }

  void _updateBest() {
    ProxyNode? best;
    for (final node in activeNodes) {
      if (node.ping <= 0) continue;
      if (best == null || node.ping < best.ping) best = node;
    }
    bestPing = best?.ping;
  }

  // ------------------------------------------------------- automatic sweep

  /// Tests every server of the active subscription and, when the tunnel is up,
  /// moves it to the fastest one.
  Future<void> _autoProbe() async {
    if (_probing || _connecting || busy || !autoProbeEnabled) return;
    final paused = _probePausedUntil;
    if (paused != null && DateTime.now().isBefore(paused)) return;

    final nodes = activeNodes.where((node) => node.host.isNotEmpty).toList();
    if (nodes.isEmpty) return;

    _probing = true;
    final pool = nodes.length > 30 ? nodes.take(30).toList() : nodes;
    try {
      await Future.wait(pool.map((node) =>
          measurePing(node, timeout: const Duration(milliseconds: 2500))));
    } finally {
      _probing = false;
    }

    lastProbeAt = DateTime.now();
    lastProbeCount = pool.length;
    _updateBest();

    final now = DateTime.now();
    _failedNodes.removeWhere(
        (_, at) => now.difference(at) > const Duration(seconds: 90));

    final best = _fastest(pool);
    if (best != null && automatic && selectedNodeId != best.id) {
      // In automatic mode the selection follows the measurements.
      selectedNodeId = best.id;
    }
    await _persist();
    notifyListeners();

    if (!isConnected || best == null) return;
    if (!_shouldSwitchTo(best)) return;
    await _switchTo(best);
  }

  ProxyNode? _fastest(List<ProxyNode> pool) {
    ProxyNode? best;
    for (final node in pool) {
      if (node.ping <= 0) continue;
      if (_failedNodes.containsKey(node.id)) continue;
      if (best == null || node.ping < best.ping) best = node;
    }
    return best;
  }

  bool _shouldSwitchTo(ProxyNode best) {
    final current = connectedNode ?? _nodeById(connectedNodeId) ?? selectedNode;
    if (current == null) return true;
    if (best.id == current.id) return false;
    if (best.ping <= 0) return false;
    if (current.ping > 0 && best.ping + 40 > current.ping) return false;
    final last = _lastSwitchAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 20))
      return false;
    return true;
  }

  ProxyNode? _nodeById(String? id) {
    if (id == null) return null;
    for (final node in allNodes) {
      if (node.id == id) return node;
    }
    return null;
  }

  Future<void> _switchTo(ProxyNode node) async {
    _lastSwitchAt = DateTime.now();
    autoSwitches++;
    final previous = connectedNodeId;
    selectedNodeId = node.id;
    _pushLog(
        'حالت خودکار: «${node.name}» با ${faNum(node.ping)} میلی‌ثانیه سریع‌ترین بود؛ تغییر مسیر…');
    notifyListeners();
    await connect(silent: true);
    if (status == VpnStatus.error) {
      _failedNodes[node.id] = DateTime.now();
      final fallback = _nodeById(previous);
      if (fallback != null) {
        _pushLog('تغییر خودکار ناموفق بود؛ بازگشت به «${fallback.name}».');
        selectedNodeId = fallback.id;
        await connect(silent: true);
      }
    }
  }

  // ---------------------------------------------------------------- ip info

  Future<void> refreshDirectIp({bool silent = false}) async {
    final previous = directIp;
    if (!silent) {
      ipBusy = true;
      notifyListeners();
    }
    final info = await IpLookup.direct();
    ipBusy = false;
    if (info != null) {
      directIp = info;
      ipCheckedAt = DateTime.now();
      if (previous == null || previous.ip != info.ip) {
        _pushLog('IP فعلی: ${info.ip} · ${info.place}');
      }
      await _persist();
    }
    notifyListeners();
  }

  Future<void> _refreshTunnelIpSoon() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!isConnected) return;
    await refreshTunnelIp();
  }

  Future<void> refreshTunnelIp({bool silent = false}) async {
    if (!isConnected) return;
    final stamp = DateTime.now();
    if (silent &&
        _tunnelIpAt != null &&
        stamp.difference(_tunnelIpAt!) < const Duration(seconds: 10)) {
      return;
    }
    if (!silent) {
      ipBusy = true;
      notifyListeners();
    }
    final info = await IpLookup.throughTunnel();
    ipBusy = false;
    _tunnelIpAt = DateTime.now();
    if (info != null) {
      final changed = tunnelIp?.ip != info.ip;
      tunnelIp = info;
      ipCheckedAt = DateTime.now();
      if (changed) {
        _pushLog('IP تونل: ${info.ip} · ${info.place}');
      }
    }
    notifyListeners();
  }

  Future<void> refreshIps() async {
    ipBusy = true;
    notifyListeners();
    final direct = await IpLookup.direct();
    if (direct != null) directIp = direct;
    if (isConnected) {
      final tunneled = await IpLookup.throughTunnel();
      if (tunneled != null) tunnelIp = tunneled;
    }
    ipBusy = false;
    ipCheckedAt = DateTime.now();
    await _persist();
    notifyListeners();
  }

  // -------------------------------------------------------------- connection

  Future<String?> toggle() async {
    if (isConnected || isBusy) {
      await disconnect();
      return null;
    }
    return connect();
  }

  Future<String?> connect({bool silent = false}) async {
    if (_connecting) return null;
    final node = selectedNode;
    if (node == null) return 'هیچ سروری انتخاب نشده است.';
    if (node.host.isEmpty) return 'آدرس سرور نامعتبر است.';

    _connecting = true;
    final core = resolveCore(node, settings, xrayAvailable: xrayAvailable);
    try {
      final ruleSetDir =
          core == CoreKind.singBox ? await VpnChannel.ruleSetDirectory() : null;
      final config =
          buildConfigFor(node, core, settings, ruleSetDir: ruleSetDir);
      activeCore = core.label;
      status = VpnStatus.connecting;
      statusMessage = 'اتصال به ${node.name} با ${core.label}…';
      selectedNodeId = node.id;
      connectedNodeId = node.id;
      notifyListeners();

      final result = await VpnChannel.start(
          configJson: config, core: core.name, mtu: settings.mtu);
      final state = '${result['status'] ?? ''}';
      if (state == 'permission') {
        statusMessage = 'اجازهٔ ساخت VPN لازم است؛ در پنجرهٔ سیستم تأیید کنید.';
        status = VpnStatus.connecting;
        notifyListeners();
        return null;
      }
      if (state == 'error') {
        final message = '${result['message'] ?? 'راه‌اندازی هسته ناموفق بود.'}';
        status = VpnStatus.error;
        statusMessage = message;
        connectedNodeId = null;
        notifyListeners();
        return message;
      }
      if (!silent) _pushLog('اتصال با ${core.label} آغاز شد.');
      return null;
    } catch (error) {
      status = VpnStatus.error;
      statusMessage = 'خطا در اجرای هستهٔ محلی: $error';
      connectedNodeId = null;
      notifyListeners();
      return statusMessage;
    } finally {
      _connecting = false;
    }
  }

  Future<void> disconnect() async {
    status = VpnStatus.disconnecting;
    notifyListeners();
    try {
      await VpnChannel.stop();
    } catch (_) {
      // The service may already be gone.
    }
    status = VpnStatus.disconnected;
    connectedAt = null;
    connectedNodeId = null;
    tunnelIp = null;
    upBytes = 0;
    downBytes = 0;
    notifyListeners();
    unawaited(refreshDirectIp(silent: true));
  }

  /// Engine versions reported by the packaged native binaries.
  String get engineSummary {
    final singBox = '${engineInfo['singBoxVersion'] ?? ''}'.trim();
    final xray = '${engineInfo['xrayVersion'] ?? ''}'.trim();
    final parts = <String>[
      if (singBox.isNotEmpty) 'sing-box $singBox',
      if (xray.isNotEmpty) 'Xray $xray',
    ];
    return parts.isEmpty ? 'هستهٔ محلی آماده' : parts.join(' · ');
  }

  bool get xrayAvailable => engineInfo['xray'] == true;
}
