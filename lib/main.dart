import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sing_box/sing_box.dart';

const _background = Color(0xFF0A0B0E);
const _surface = Color(0xFF14161C);
const _card = Color(0xFF1C1F26);
const _border = Color(0xFF2A2E39);
const _blue = Color(0xFF3B82F6);
const _green = Color(0xFF22C55E);
const _muted = Color(0xFF9CA3AF);

const _storage = FlutterSecureStorage();
const _subscriptionId = 'gozarx-primary';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;

  try {
    await SingBox.instance.initialize(
      const SingBoxOptions(
        android: SingBoxAndroidOptions(
          notificationTitle: 'گذرایکس',
          stopActionTitle: 'قطع اتصال',
          showTrafficInNotification: true,
        ),
      ),
    );
    SingBox.instance.configOptions = const SingBoxConfigOptions(
      urlTestUrl: 'https://www.gstatic.com/generate_204',
      urlTestInterval: Duration(minutes: 3),
    );
  } catch (error) {
    startupError = error;
  }

  runApp(GozarXApp(startupError: startupError));
}

class GozarXApp extends StatelessWidget {
  const GozarXApp({super.key, this.startupError});

  final Object? startupError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'گذرایکس',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: const ColorScheme.dark(
          primary: _blue,
          secondary: _green,
          surface: _surface,
          error: Color(0xFFEF4444),
        ),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(startupError: startupError),
      ),
    );
  }
}

class _QuotaInfo {
  const _QuotaInfo({
    required this.isKnown,
    required this.isUnlimited,
    this.upload = 0,
    this.download = 0,
    this.total = 0,
    this.expire,
  });

  final bool isKnown;
  final bool isUnlimited;
  final int upload;
  final int download;
  final int total;
  final int? expire;

  int get used => upload + download;
  int get remaining => (total - used).clamp(0, total).toInt();

  factory _QuotaInfo.fromHeader(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const _QuotaInfo(isKnown: false, isUnlimited: false);
    }

    final values = <String, int>{};
    for (final item in raw.split(';')) {
      final pair = item.trim().split('=');
      if (pair.length != 2) continue;
      final parsed = int.tryParse(pair[1].trim());
      if (parsed != null) values[pair[0].trim().toLowerCase()] = parsed;
    }

    final total = values['total'];
    if (total == null) {
      return const _QuotaInfo(isKnown: false, isUnlimited: false);
    }
    if (total == 0) {
      return _QuotaInfo(
        isKnown: true,
        isUnlimited: true,
        upload: values['upload'] ?? 0,
        download: values['download'] ?? 0,
        expire: values['expire'],
      );
    }
    return _QuotaInfo(
      isKnown: true,
      isUnlimited: false,
      upload: values['upload'] ?? 0,
      download: values['download'] ?? 0,
      total: total,
      expire: values['expire'],
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.startupError});

  final Object? startupError;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _subscriptionController = TextEditingController();
  final _searchController = TextEditingController();
  final _httpClient = http.Client();

  StreamSubscription<SingBoxConnectionStatus>? _statusSubscription;
  StreamSubscription<dynamic>? _stateSubscription;
  StreamSubscription<dynamic>? _statsSubscription;
  StreamSubscription<dynamic>? _groupSubscription;
  StreamSubscription<dynamic>? _pingSubscription;

  List<SingBoxServerConfig> _servers = [];
  SingBoxConnectionStatus _status = SingBoxConnectionStatus.disconnected;
  _QuotaInfo _quota = const _QuotaInfo(isKnown: false, isUnlimited: false);
  String? _selectedServerId;
  String? _lastError;
  String _subscriptionHost = '';
  String _search = '';
  double _downloadSpeed = 0;
  double _uploadSpeed = 0;
  int _sessionDownload = 0;
  int _sessionUpload = 0;
  final Map<String, int?> _pings = {};
  bool _working = false;
  bool _testing = false;

  bool get _connected => _status == SingBoxConnectionStatus.connected;
  bool get _connecting =>
      _status == SingBoxConnectionStatus.connecting || _working;

  SingBoxServerConfig? get _selectedServer {
    for (final server in _servers) {
      if (server.id == _selectedServerId) return server;
    }
    return _servers.isEmpty ? null : _servers.first;
  }

  List<SingBoxServerConfig> get _visibleServers {
    if (_search.trim().isEmpty) return _servers;
    final query = _search.toLowerCase().trim();
    return _servers
        .where((server) => server.name.toLowerCase().contains(query))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _status = SingBox.instance.status;
    _listenToCore();
    _restoreLocalState();
  }

  void _listenToCore() {
    _statusSubscription = SingBox.instance.watchConnectionStatus().listen(
      (status) {
        if (!mounted) return;
        setState(() => _status = status);
      },
      onError: (Object error) => _showError(error),
    );

    _stateSubscription = SingBox.instance.watchConnectionState().listen(
      (state) {
        final dynamic dynamicState = state;
        final Object? error = dynamicState.error as Object?;
        if (error != null && mounted) {
          setState(() => _lastError = error.toString());
        }
      },
    );

    _statsSubscription = SingBox.instance.watchConnectionStats().listen(
      (stats) {
        if (!mounted) return;
        setState(() {
          _downloadSpeed = (stats.downloadSpeed as num).toDouble();
          _uploadSpeed = (stats.uploadSpeed as num).toDouble();
          _sessionDownload = (stats.downloadTotal as num).toInt();
          _sessionUpload = (stats.uploadTotal as num).toInt();
        });
      },
    );

    _groupSubscription = SingBox.instance.watchGroups().listen((groups) {
      if (!mounted) return;
      final next = <String, int?>{};
      for (final group in groups) {
        for (final item in group.items) {
          final delay = item.urlTestDelay;
          final value = delay == null ? null : (delay as num).toInt();
          for (final server in _servers) {
            if (server.name == item.tag) next[server.id] = value;
          }
        }
      }
      setState(() => _pings.addAll(next));
    });
  }

  Future<void> _restoreLocalState() async {
    try {
      final savedUrl = await _storage.read(key: 'subscription_url');
      final savedHost = await _storage.read(key: 'subscription_host');
      final savedTotal = int.tryParse(await _storage.read(key: 'quota_total') ?? '');
      final savedUpload = int.tryParse(await _storage.read(key: 'quota_upload') ?? '') ?? 0;
      final savedDownload = int.tryParse(await _storage.read(key: 'quota_download') ?? '') ?? 0;
      final savedExpire = int.tryParse(await _storage.read(key: 'quota_expire') ?? '');
      final savedUnlimited = (await _storage.read(key: 'quota_unlimited')) == '1';
      final savedKnown = (await _storage.read(key: 'quota_known')) == '1';

      final configs = await SingBox.instance.getServerConfigs();
      if (!mounted) return;
      setState(() {
        _subscriptionController.text = savedUrl ?? '';
        _subscriptionHost = savedHost ?? '';
        _servers = configs;
        if (configs.isNotEmpty) _selectedServerId = configs.first.id;
        _quota = _QuotaInfo(
          isKnown: savedKnown,
          isUnlimited: savedUnlimited,
          upload: savedUpload,
          download: savedDownload,
          total: savedTotal ?? 0,
          expire: savedExpire,
        );
      });
      if (configs.isNotEmpty) _startTcpPing();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _saveQuota(_QuotaInfo quota) async {
    await _storage.write(key: 'quota_known', value: quota.isKnown ? '1' : '0');
    await _storage.write(key: 'quota_unlimited', value: quota.isUnlimited ? '1' : '0');
    await _storage.write(key: 'quota_total', value: quota.total.toString());
    await _storage.write(key: 'quota_upload', value: quota.upload.toString());
    await _storage.write(key: 'quota_download', value: quota.download.toString());
    if (quota.expire != null) {
      await _storage.write(key: 'quota_expire', value: quota.expire.toString());
    } else {
      await _storage.delete(key: 'quota_expire');
    }
  }

  Future<void> _importSubscription() async {
    final rawUrl = _subscriptionController.text.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
      _showMessage('لینک اشتراک باید معتبر و با HTTPS شروع شود.');
      return;
    }

    setState(() {
      _working = true;
      _lastError = null;
    });

    try {
      final response = await _httpClient
          .get(uri, headers: const {'User-Agent': 'GozarX/1.0 Android'})
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('سرور اشتراک پاسخ ${response.statusCode} داد.');
      }
      if (response.request?.url.scheme != 'https') {
        throw const FormatException('آدرس اشتراک به اتصال HTTPS امن هدایت نشد.');
      }
      if (response.bodyBytes.isEmpty) {
        throw const FormatException('پاسخ اشتراک خالی است.');
      }
      if (response.bodyBytes.length > 5 * 1024 * 1024) {
        throw const FormatException('حجم پاسخ اشتراک بیش از ۵ مگابایت است.');
      }

      final imported = await SingBox.instance.importServerConfigs(
        response.body,
        subscriptionId: _subscriptionId,
      );
      if (imported.isEmpty) {
        throw const FormatException('هیچ کانفیگ پشتیبانی‌شده‌ای پیدا نشد.');
      }

      final quota = _QuotaInfo.fromHeader(
        response.headers['subscription-userinfo'],
      );
      await _storage.write(key: 'subscription_url', value: rawUrl);
      await _storage.write(key: 'subscription_host', value: uri.host);
      await _saveQuota(quota);

      final configs = await SingBox.instance.getServerConfigs();
      if (!mounted) return;
      setState(() {
        _servers = configs;
        _selectedServerId = imported.first.id;
        _subscriptionHost = uri.host;
        _quota = quota;
        _pings.clear();
      });
      if (mounted) Navigator.of(context).pop();
      _showMessage('${imported.length} سرور به گذرایکس اضافه شد.');
      _startTcpPing();
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _removeSubscription() async {
    if (_connected || _connecting) {
      try {
        await SingBox.instance.disconnect();
      } catch (_) {
        // Continue removing local profiles even if the tunnel already stopped.
      }
    }

    setState(() => _working = true);
    try {
      for (final server in _servers) {
        await SingBox.instance.removeServerConfig(server.id);
      }
      await _storage.delete(key: 'subscription_url');
      await _storage.delete(key: 'subscription_host');
      for (final key in [
        'quota_known',
        'quota_unlimited',
        'quota_total',
        'quota_upload',
        'quota_download',
        'quota_expire',
      ]) {
        await _storage.delete(key: key);
      }
      if (!mounted) return;
      setState(() {
        _servers = [];
        _selectedServerId = null;
        _subscriptionHost = '';
        _quota = const _QuotaInfo(isKnown: false, isUnlimited: false);
        _pings.clear();
        _subscriptionController.clear();
      });
      Navigator.of(context).pop();
      _showMessage('اشتراک حذف شد.');
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _startTcpPing() {
    _pingSubscription?.cancel();
    if (_servers.isEmpty) return;
    setState(() => _testing = true);
    _pingSubscription = SingBox.instance
        .pingServers(_servers, concurrency: 5)
        .listen(
      (result) {
        if (!mounted) return;
        final dynamic item = result;
        final String id = item.serverId as String;
        final bool ok = item.success as bool;
        final int? ping = ok ? (item.ping as num).toInt() : null;
        setState(() => _pings[id] = ping);
      },
      onError: (Object error) {
        if (mounted) setState(() => _lastError = error.toString());
      },
      onDone: () {
        if (mounted) setState(() => _testing = false);
      },
    );
  }

  Future<void> _testGoogleThroughProxy() async {
    if (!_connected) return;
    setState(() => _testing = true);
    try {
      await SingBox.instance.urlTest(SingBoxConfigBuilder.proxyTag);
      _showMessage('تست HTTP از مسیر پروکسی انجام شد.');
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _toggleVpn() async {
    if (_working) return;
    if (_connected || _status == SingBoxConnectionStatus.connecting) {
      setState(() => _working = true);
      try {
        await SingBox.instance.disconnect();
      } catch (error) {
        _showError(error);
      } finally {
        if (mounted) setState(() => _working = false);
      }
      return;
    }

    if (_servers.isEmpty) {
      _openAccountSheet();
      _showMessage('ابتدا لینک اشتراک خودت را وارد کن.');
      return;
    }

    setState(() {
      _working = true;
      _lastError = null;
      _status = SingBoxConnectionStatus.connecting;
    });

    try {
      if (Platform.isAndroid) {
        await SingBox.instance.requestNotificationPermission();
      }
      final selected = _selectedServer ?? _servers.first;
      await SingBox.instance.connectToServers(_servers);
      await SingBox.instance.selectOutbound(
        SingBoxConfigBuilder.proxyTag,
        selected.name,
      );
      await SingBox.instance.urlTest(SingBoxConfigBuilder.proxyTag);
      if (mounted) _showMessage('اتصال برقرار شد.');
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _selectServer(SingBoxServerConfig server) async {
    setState(() => _selectedServerId = server.id);
    Navigator.of(context).pop();

    if (_connected) {
      try {
        await SingBox.instance.selectOutbound(
          SingBoxConfigBuilder.proxyTag,
          server.name,
        );
        await SingBox.instance.urlTest(SingBoxConfigBuilder.proxyTag);
      } catch (error) {
        _showError(error);
      }
    }
  }

  void _openAccountSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (context, setSheetState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'حساب کاربری',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                _subscriptionHost.isEmpty
                    ? 'برای دریافت سرورها، لینک اشتراک خودت را وارد کن.'
                    : 'اشتراک فعلی: $_subscriptionHost',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _subscriptionController,
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: 'https://example.com/subscription',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                  filled: true,
                  fillColor: _background,
                  prefixIcon: const Icon(Icons.link_rounded, color: _muted),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _border),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _working
                    ? null
                    : () async {
                        final operation = _importSubscription();
                        setSheetState(() {});
                        await operation;
                        if (context.mounted) setSheetState(() {});
                      },
                icon: _working
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
                label: const Text('وارد کردن سابسکریپشن'),
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              if (_servers.isNotEmpty) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _working ? null : _removeSubscription,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('حذف اشتراک'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: _border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openServersSheet() {
    _searchController.clear();
    setState(() => _search = '');
    if (_servers.isEmpty) {
      _openAccountSheet();
      return;
    }
    if (!_connected) _startTcpPing();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SizedBox(
          height: MediaQuery.of(context).size.height * .78,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'سرورها',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: _testing
                          ? null
                          : (_connected ? _testGoogleThroughProxy : _startTcpPing),
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: _connected ? 'تست از مسیر Google' : 'تست TCP سرورها',
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() => _search = value);
                    setSheetState(() {});
                  },
                  decoration: InputDecoration(
                    hintText: 'جست‌وجوی سرور',
                    filled: true,
                    fillColor: _background,
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    Text(
                      _testing ? 'در حال آزمایش...' : 'تأخیر',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    const Spacer(),
                    Text(
                      _connected ? 'تست HTTP از مسیر پروکسی' : 'تست TCP سرور',
                      style: const TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: _visibleServers.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    color: _border,
                    indent: 60,
                  ),
                  itemBuilder: (context, index) {
                    final server = _visibleServers[index];
                    final selected = server.id == _selectedServerId;
                    final ping = _pings[server.id];
                    return ListTile(
                      onTap: () => _selectServer(server),
                      leading: CircleAvatar(
                        backgroundColor: _card,
                        child: Text(
                          _flagFor(server.name),
                          style: const TextStyle(fontSize: 19),
                        ),
                      ),
                      title: Text(
                        server.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        _protocolFor(server),
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ping == null ? '—' : '$ping ms',
                            style: TextStyle(
                              color: ping == null
                                  ? _muted
                                  : ping < 120
                                      ? _green
                                      : ping < 250
                                          ? Colors.orange
                                          : Colors.redAccent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (selected)
                            const Icon(Icons.check_circle, color: _blue),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تنظیمات', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: const Text('حساب کاربری و اشتراک'),
                onTap: () {
                  Navigator.of(context).pop();
                  _openAccountSheet();
                },
              ),
              const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('درباره گذرایکس'),
                subtitle: Text('نسخه ۱.۰.۰ · هسته sing-box'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    if (!mounted) return;
    setState(() => _lastError = message);
    _showMessage(message, isError: true);
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, textDirection: TextDirection.rtl),
          backgroundColor: isError ? const Color(0xFF7F1D1D) : _card,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    _subscriptionController.dispose();
    _searchController.dispose();
    _httpClient.close();
    _statusSubscription?.cancel();
    _stateSubscription?.cancel();
    _statsSubscription?.cancel();
    _groupSubscription?.cancel();
    _pingSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (_status) {
      SingBoxConnectionStatus.connected => 'متصل',
      SingBoxConnectionStatus.connecting => 'در حال اتصال...',
      SingBoxConnectionStatus.disconnecting => 'در حال قطع...',
      SingBoxConnectionStatus.disconnected => 'قطع',
    };
    final selected = _selectedServer;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: _DotBackground()),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Row(
                    children: [
                      _CircleButton(
                        icon: Icons.person_outline_rounded,
                        onTap: _openAccountSheet,
                      ),
                      const Spacer(),
                      const Text(
                        'گذرایکس',
                        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.double_arrow_rounded, color: _blue, size: 20),
                      const Spacer(),
                      _CircleButton(
                        icon: Icons.tune_rounded,
                        onTap: _openSettings,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            color: _connected ? _green : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          selected == null
                              ? 'برای شروع، اشتراک خودت را وارد کن'
                              : _connected
                                  ? 'از طریق ${selected.name}'
                                  : _servers.isEmpty
                                      ? 'بدون اشتراک سروری وجود ندارد'
                                      : 'سرور انتخاب‌شده: ${selected.name}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                        const SizedBox(height: 34),
                        _PowerButton(
                          connected: _connected,
                          busy: _connecting,
                          onTap: _toggleVpn,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _connected
                              ? 'دریافت ${_formatSpeed(_downloadSpeed)}  ·  ارسال ${_formatSpeed(_uploadSpeed)}'
                              : _lastError == null
                                  ? 'برای اتصال، دکمه را لمس کن'
                                  : 'خطا در اتصال؛ جزئیات را بررسی کن',
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
                _InfoPanel(
                  serverTitle: selected?.name ?? 'بدون سرور',
                  serverSubtitle: _servers.isEmpty
                      ? 'برای افزودن سرورها، حساب کاربری را باز کن'
                      : '${_servers.length} سرور · ${_subscriptionHost.isEmpty ? 'اشتراک محلی' : _subscriptionHost}',
                  onServerTap: _openServersSheet,
                  quotaTitle: _quotaTitle(),
                  quotaSubtitle: _quotaSubtitle(),
                  quotaProgress: _quotaProgress(),
                  sessionSubtitle:
                      'این نشست: دریافت ${_formatBytes(_sessionDownload)} · ارسال ${_formatBytes(_sessionUpload)}',
                ),
                const SizedBox(height: 12),
              ],
            ),
            if (widget.startupError != null)
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: _ErrorBanner(message: 'راه‌اندازی هسته ناموفق بود: ${widget.startupError}'),
              ),
          ],
        ),
      ),
    );
  }

  String _quotaTitle() {
    if (!_quota.isKnown) return 'اطلاعات حجم اعلام نشده';
    if (_quota.isUnlimited) return 'نامحدود';
    return '${_formatBytes(_quota.remaining)} باقی‌مانده';
  }

  String _quotaSubtitle() {
    if (!_quota.isKnown) return 'ارائه‌دهنده اطلاعات سهمیه را ارسال نکرده است';
    if (_quota.isUnlimited) {
      return 'حجم کل نامحدود اعلام شده · مصرف نشست فقط برای همین اجراست';
    }
    final expireText = _quota.expire == null
        ? ''
        : ' · انقضا ${_formatDate(_quota.expire!)}';
    return 'مصرف ${_formatBytes(_quota.used)} از ${_formatBytes(_quota.total)}$expireText';
  }

  double _quotaProgress() {
    if (!_quota.isKnown || _quota.isUnlimited || _quota.total <= 0) return 0;
    return (_quota.used / _quota.total).clamp(0, 1).toDouble();
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: _muted, size: 21),
        ),
      ),
    );
  }
}

class _PowerButton extends StatelessWidget {
  const _PowerButton({
    required this.connected,
    required this.busy,
    required this.onTap,
  });

  final bool connected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = connected ? _green : _blue;
    return Semantics(
      button: true,
      label: connected ? 'قطع اتصال' : 'اتصال',
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          width: 198,
          height: 98,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: connected ? const Color(0xFF10331F) : _surface,
            borderRadius: BorderRadius.circular(60),
            border: Border.all(color: connected ? _green : _border, width: 2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: connected ? .20 : .08),
                blurRadius: connected ? 34 : 18,
                spreadRadius: 2,
              ),
              const BoxShadow(
                color: Colors.black54,
                blurRadius: 14,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 330),
            curve: Curves.easeOutBack,
            alignment: connected ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: _blue,
                        ),
                      )
                    : Icon(
                        connected ? Icons.check_rounded : Icons.power_settings_new_rounded,
                        color: color,
                        size: connected ? 39 : 34,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.serverTitle,
    required this.serverSubtitle,
    required this.onServerTap,
    required this.quotaTitle,
    required this.quotaSubtitle,
    required this.quotaProgress,
    required this.sessionSubtitle,
  });

  final String serverTitle;
  final String serverSubtitle;
  final VoidCallback onServerTap;
  final String quotaTitle;
  final String quotaSubtitle;
  final double quotaProgress;
  final String sessionSubtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border.withValues(alpha: .7)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onServerTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: .16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.public_rounded, color: _blue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(serverTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(
                          serverSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded, color: _muted),
                ],
              ),
            ),
          ),
          const Divider(color: _border, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 13, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _blue.withValues(alpha: .12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.data_usage_rounded, color: _blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(quotaTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                        quotaSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                      if (quotaProgress > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: quotaProgress,
                            minHeight: 4,
                            backgroundColor: _border,
                            color: _blue,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                sessionSubtitle,
                style: const TextStyle(color: _muted, fontSize: 9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotBackground extends StatelessWidget {
  const _DotBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _DotPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF242A35).withValues(alpha: .55);
    const step = 13.0;
    final center = Offset(size.width / 2, size.height * .48);
    for (double x = 0; x < size.width; x += step) {
      for (double y = 70; y < size.height; y += step) {
        final distance = (Offset(x, y) - center).distance;
        final opacity = (1 - distance / (size.width * .65)).clamp(0, .65);
        paint.color = const Color(0xFF65748B).withValues(alpha: opacity * .20);
        canvas.drawCircle(Offset(x, y), .8, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF521B20),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: const TextStyle(fontSize: 11)),
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  double value = bytes.toDouble();
  var index = -1;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024;
    index++;
  }
  return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} ${units[index]}';
}

String _formatSpeed(double bytesPerSecond) => '${_formatBytes(bytesPerSecond.round())}/s';

String _formatDate(int timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
  return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
}

String _protocolFor(SingBoxServerConfig server) {
  try {
    final outbound = server.outbound;
    if (outbound is Map) {
      final dynamic rawType = (outbound as Map)['type'];
      final type = rawType?.toString().toUpperCase();
      if (type != null && type.isNotEmpty) return type;
    }
  } catch (_) {
    // Fall back to a generic label if this profile has no outbound map.
  }
  return 'سرور sing-box';
}

String _flagFor(String name) {
  final value = name.toLowerCase();
  if (value.contains('germany') || value.contains('de') || value.contains('آلمان')) return '🇩🇪';
  if (value.contains('netherlands') || value.contains('holland') || value.contains('nl') || value.contains('هلند')) return '🇳🇱';
  if (value.contains('united states') || value.contains('usa') || value.contains('us') || value.contains('آمریکا')) return '🇺🇸';
  if (value.contains('turkey') || value.contains('turkiye') || value.contains('tr') || value.contains('ترکیه')) return '🇹🇷';
  if (value.contains('france') || value.contains('fr') || value.contains('فرانسه')) return '🇫🇷';
  if (value.contains('uk') || value.contains('united kingdom') || value.contains('انگلیس')) return '🇬🇧';
  if (value.contains('finland') || value.contains('فنلاند')) return '🇫🇮';
  if (value.contains('sweden') || value.contains('سوئد')) return '🇸🇪';
  if (value.contains('canada') || value.contains('کانادا')) return '🇨🇦';
  if (value.contains('japan') || value.contains('ژاپن')) return '🇯🇵';
  if (value.contains('singapore') || value.contains('سنگاپور')) return '🇸🇬';
  return '🌐';
}
