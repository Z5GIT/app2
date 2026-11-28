import 'dart:convert';

/// Which proxy engine (bundled native binary) should run the tunnel.
///
/// [auto] inspects the selected config and the enabled features and picks the
/// engine that can actually run it; see [resolveCore].
enum CoreKind {
  auto('خودکار'),
  singBox('sing-box'),
  xray('Xray');

  const CoreKind(this.label);

  final String label;

  static CoreKind fromName(String? name) => CoreKind.values.firstWhere(
        (kind) => kind.name == name,
        orElse: () => CoreKind.auto,
      );
}

const _protocolLabels = <String, String>{
  'vless': 'VLESS',
  'vmess': 'VMess',
  'trojan': 'Trojan',
  'shadowsocks': 'Shadowsocks',
  'hysteria2': 'Hysteria2',
  'tuic': 'TUIC',
};

/// Protocol families that the bundled Xray-core build can execute.
const _xrayProtocols = <String>{'vless', 'vmess', 'trojan', 'shadowsocks'};

const _codeFlags = <String, String>{
  'ir': '🇮🇷',
  'de': '🇩🇪',
  'nl': '🇳🇱',
  'us': '🇺🇸',
  'uk': '🇬🇧',
  'gb': '🇬🇧',
  'fr': '🇫🇷',
  'tr': '🇹🇷',
  'fi': '🇫🇮',
  'se': '🇸🇪',
  'no': '🇳🇴',
  'dk': '🇩🇰',
  'pl': '🇵🇱',
  'ru': '🇷🇺',
  'at': '🇦🇹',
  'ch': '🇨🇭',
  'it': '🇮🇹',
  'es': '🇪🇸',
  'pt': '🇵🇹',
  'ro': '🇷🇴',
  'cz': '🇨🇿',
  'hu': '🇭🇺',
  'ae': '🇦🇪',
  'qa': '🇶🇦',
  'sa': '🇸🇦',
  'in': '🇮🇳',
  'sg': '🇸🇬',
  'jp': '🇯🇵',
  'kr': '🇰🇷',
  'hk': '🇭🇰',
  'tw': '🇹🇼',
  'cn': '🇨🇳',
  'ca': '🇨🇦',
  'br': '🇧🇷',
  'au': '🇦🇺',
  'za': '🇿🇦',
  'az': '🇦🇿',
  'am': '🇦🇲',
  'ge': '🇬🇪',
  'kz': '🇰🇿',
  'iq': '🇮🇶',
  'om': '🇴🇲',
  'kw': '🇰🇼',
  'bh': '🇧🇭',
  'jo': '🇯🇴',
  'lb': '🇱🇧',
  'cy': '🇨🇾',
  'gr': '🇬🇷',
  'bg': '🇧🇬',
  'rs': '🇷🇸',
  'hr': '🇭🇷',
  'si': '🇸🇮',
  'sk': '🇸🇰',
  'lt': '🇱🇹',
  'lv': '🇱🇻',
  'ee': '🇪🇪',
  'ua': '🇺🇦',
  'by': '🇧🇾',
  'md': '🇲🇩',
  'mx': '🇲🇽',
  'ar': '🇦🇷',
  'cl': '🇨🇱',
  'id': '🇮🇩',
  'my': '🇲🇾',
  'th': '🇹🇭',
  'vn': '🇻🇳',
  'ph': '🇵🇭',
  'pk': '🇵🇰',
  'af': '🇦🇫',
  'eg': '🇪🇬',
  'ma': '🇲🇦',
  'tn': '🇹🇳',
  'dz': '🇩🇿',
  'ng': '🇳🇬',
  'ke': '🇰🇪',
  'il': '🇮🇱',
  'is': '🇮🇸',
  'ie': '🇮🇪',
  'be': '🇧🇪',
  'lu': '🇱🇺',
  'mt': '🇲🇹',
  'al': '🇦🇱',
  'mk': '🇲🇰',
  'ba': '🇧🇦',
  'me': '🇲🇪',
  'kg': '🇰🇬',
  'uz': '🇺🇿',
  'tm': '🇹🇲',
  'tj': '🇹🇯',
  'mn': '🇲🇳',
  'np': '🇳🇵',
  'bd': '🇧🇩',
  'lk': '🇱🇰',
  'mm': '🇲🇲',
  'kh': '🇰🇭',
  'la': '🇱🇦',
  'pe': '🇵🇪',
  'co': '🇨🇴',
  've': '🇻🇪',
  'ec': '🇪🇨',
  'uy': '🇺🇾',
  'py': '🇵🇾',
  'bo': '🇧🇴',
  'cr': '🇨🇷',
  'pa': '🇵🇦',
  'gt': '🇬🇹',
  'do': '🇩🇴',
  'cu': '🇨🇺',
  'pr': '🇵🇷',
  'nz': '🇳🇿',
  'sm': '🇸🇲',
  'mc': '🇲🇨',
  'ad': '🇦🇩',
  'li': '🇱🇮',
  'va': '🇻🇦',
};

const _countryNames = <String, String>{
  'ir': 'ایران',
  'de': 'آلمان',
  'nl': 'هلند',
  'us': 'آمریکا',
  'uk': 'انگلستان',
  'gb': 'انگلستان',
  'fr': 'فرانسه',
  'tr': 'ترکیه',
  'fi': 'فنلاند',
  'se': 'سوئد',
  'no': 'نروژ',
  'dk': 'دانمارک',
  'pl': 'لهستان',
  'ru': 'روسیه',
  'at': 'اتریش',
  'ch': 'سوئیس',
  'it': 'ایتالیا',
  'es': 'اسپانیا',
  'pt': 'پرتغال',
  'ro': 'رومانی',
  'cz': 'چک',
  'hu': 'مجارستان',
  'ae': 'امارات',
  'qa': 'قطر',
  'sa': 'عربستان',
  'in': 'هند',
  'sg': 'سنگاپور',
  'jp': 'ژاپن',
  'kr': 'کره جنوبی',
  'hk': 'هنگ‌کنگ',
  'tw': 'تایوان',
  'cn': 'چین',
  'ca': 'کانادا',
  'br': 'برزیل',
  'au': 'استرالیا',
  'za': 'آفریقای جنوبی',
  'az': 'آذربایجان',
  'am': 'ارمنستان',
  'ge': 'گرجستان',
  'kz': 'قزاقستان',
  'iq': 'عراق',
  'om': 'عمان',
  'kw': 'کویت',
  'bh': 'بحرین',
  'jo': 'اردن',
  'lb': 'لبنان',
  'cy': 'قبرس',
  'gr': 'یونان',
  'bg': 'بلغارستان',
  'rs': 'صربستان',
  'hr': 'کرواسی',
  'si': 'اسلوونی',
  'sk': 'اسلواکی',
  'lt': 'لیتوانی',
  'lv': 'لتونی',
  'ee': 'استونی',
  'ua': 'اوکراین',
  'by': 'بلاروس',
  'md': 'مولداوی',
  'mx': 'مکزیک',
  'ar': 'آرژانتین',
  'cl': 'شیلی',
  'id': 'اندونزی',
  'my': 'مالزی',
  'th': 'تایلند',
  'vn': 'ویتنام',
  'ph': 'فیلیپین',
  'pk': 'پاکستان',
  'af': 'افغانستان',
  'eg': 'مصر',
  'ma': 'مراکش',
  'tn': 'تونس',
  'dz': 'الجزایر',
  'ng': 'نیجریه',
  'ke': 'کنیا',
  'il': 'اسرائیل',
  'is': 'ایسلند',
  'ie': 'ایرلند',
  'be': 'بلژیک',
  'lu': 'لوکزامبورگ',
  'mt': 'مالت',
  'al': 'آلبانی',
  'mk': 'مقدونیه',
  'ba': 'بوسنی',
  'me': 'مونته‌نگرو',
  'kg': 'قرقیزستان',
  'uz': 'ازبکستان',
  'tm': 'ترکمنستان',
  'tj': 'تاجیکستان',
  'mn': 'مغولستان',
  'np': 'نپال',
  'bd': 'بنگلادش',
  'lk': 'سریلانکا',
  'mm': 'میانمار',
  'kh': 'کامبوج',
  'la': 'لائوس',
  'pe': 'پرو',
  'co': 'کلمبیا',
  've': 'ونزوئلا',
  'ec': 'اکوادور',
  'uy': 'اروگوئه',
  'py': 'پاراگوئه',
  'bo': 'بولیوی',
  'cr': 'کاستاریکا',
  'pa': 'پاناما',
  'gt': 'گواتمالا',
  'do': 'دومینیکن',
  'cu': 'کوبا',
  'pr': 'پورتوریکو',
  'nz': 'نیوزیلند',
  'sm': 'سان‌مارینو',
  'mc': 'موناکو',
  'ad': 'آندورا',
  'li': 'لیختن‌اشتاین',
};

const _nameHints = <String, String>{
  'germany': 'de',
  'netherlands': 'nl',
  'holland': 'nl',
  'america': 'us',
  'united states': 'us',
  'france': 'fr',
  'turkey': 'tr',
  'finland': 'fi',
  'sweden': 'se',
  'poland': 'pl',
  'russia': 'ru',
  'austria': 'at',
  'switzerland': 'ch',
  'italy': 'it',
  'spain': 'es',
  'romania': 'ro',
  'emirates': 'ae',
  'dubai': 'ae',
  'singapore': 'sg',
  'japan': 'jp',
  'korea': 'kr',
  'hongkong': 'hk',
  'canada': 'ca',
  'brazil': 'br',
  'australia': 'au',
  'india': 'in',
  'qatar': 'qa',
  'armenia': 'am',
  'georgia': 'ge',
  'iran': 'ir',
};

String _twoLetterCode(String text) {
  final lower = text.toLowerCase();
  final emoji =
      RegExp(r'[\u{1F1E6}-\u{1F1FF}]{2}', unicode: true).firstMatch(text);
  if (emoji != null) {
    final runes = emoji.group(0)!.runes.toList();
    final first = String.fromCharCode(runes[0] - 0x1F1E6 + 0x61);
    final second = String.fromCharCode(runes[1] - 0x1F1E6 + 0x61);
    return '$first$second';
  }
  for (final entry in _nameHints.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  final match = RegExp(r'(?:^|[^a-z])([a-z]{2})(?:[^a-z]|$)').firstMatch(lower);
  if (match != null && _codeFlags.containsKey(match.group(1))) {
    return match.group(1)!;
  }
  return '';
}

String flagForName(String name) => _codeFlags[_twoLetterCode(name)] ?? '🌐';

String countryForName(String name) =>
    _countryNames[_twoLetterCode(name)] ?? 'نامشخص';

/// Flag emoji for an ISO 3166-1 alpha-2 code such as `IR`.
String flagForCode(String? code) {
  final key = (code ?? '').toLowerCase();
  final known = _codeFlags[key];
  if (known != null) return known;
  if (key.length != 2) return '🌐';
  final first = key.codeUnitAt(0);
  final second = key.codeUnitAt(1);
  if (first < 0x61 || first > 0x7A || second < 0x61 || second > 0x7A)
    return '🌐';
  return String.fromCharCodes(
      <int>[0x1F1E6 + first - 0x61, 0x1F1E6 + second - 0x61]);
}

/// Persian country name for an ISO 3166-1 alpha-2 code, falling back to [raw].
String countryForCode(String? code, {String? raw}) {
  final name = _countryNames[(code ?? '').toLowerCase()];
  if (name != null) return name;
  if ((raw ?? '').trim().isNotEmpty) return raw!.trim();
  return 'نامشخص';
}

/// A single proxy configuration parsed from a share link.
class ProxyNode {
  ProxyNode({
    required this.id,
    required this.name,
    required this.type,
    required this.host,
    required this.port,
    this.credential = '',
    this.method,
    this.network = 'tcp',
    this.security = 'none',
    this.sni,
    this.hostHeader,
    this.path,
    this.serviceName,
    this.alpn = const <String>[],
    this.fingerprint,
    this.publicKey,
    this.shortId,
    this.flow,
    this.allowInsecure = false,
    this.obfs,
    this.obfsPassword,
    this.congestionControl,
    this.udpRelayMode,
    this.ping = -1,
    this.sourceLink,
  });

  final String id;
  String name;
  final String type;
  final String host;
  final int port;
  final String credential;
  final String? method;
  final String network;
  final String security;
  final String? sni;
  final String? hostHeader;
  final String? path;
  final String? serviceName;
  final List<String> alpn;
  final String? fingerprint;
  final String? publicKey;
  final String? shortId;
  final String? flow;
  final bool allowInsecure;
  final String? obfs;
  final String? obfsPassword;
  final String? congestionControl;
  final String? udpRelayMode;
  final String? sourceLink;
  int ping;

  String get protocol => _protocolLabels[type] ?? type;
  String get flag => flagForName(name);
  String get country => countryForName(name);
  bool get supportsXray => _xrayProtocols.contains(type);
  bool get usesTls => security == 'tls' || security == 'reality';
  String get endpoint => host.contains(':') ? '[$host]:$port' : '$host:$port';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'type': type,
        'host': host,
        'port': port,
        'credential': credential,
        'method': method,
        'network': network,
        'security': security,
        'sni': sni,
        'hostHeader': hostHeader,
        'path': path,
        'serviceName': serviceName,
        'alpn': alpn,
        'fingerprint': fingerprint,
        'publicKey': publicKey,
        'shortId': shortId,
        'flow': flow,
        'allowInsecure': allowInsecure,
        'obfs': obfs,
        'obfsPassword': obfsPassword,
        'congestionControl': congestionControl,
        'udpRelayMode': udpRelayMode,
        'ping': ping,
        'sourceLink': sourceLink,
      };

  static ProxyNode fromJson(Map<String, dynamic> json) => ProxyNode(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? '',
        type: (json['type'] as String?) ?? 'vless',
        host: (json['host'] as String?) ?? '',
        port: (json['port'] as num?)?.toInt() ?? 443,
        credential: (json['credential'] as String?) ?? '',
        method: json['method'] as String?,
        network: (json['network'] as String?) ?? 'tcp',
        security: (json['security'] as String?) ?? 'none',
        sni: json['sni'] as String?,
        hostHeader: json['hostHeader'] as String?,
        path: json['path'] as String?,
        serviceName: json['serviceName'] as String?,
        alpn:
            (json['alpn'] as List<dynamic>?)?.map((item) => '$item').toList() ??
                const <String>[],
        fingerprint: json['fingerprint'] as String?,
        publicKey: json['publicKey'] as String?,
        shortId: json['shortId'] as String?,
        flow: json['flow'] as String?,
        allowInsecure: json['allowInsecure'] == true,
        obfs: json['obfs'] as String?,
        obfsPassword: json['obfsPassword'] as String?,
        congestionControl: json['congestionControl'] as String?,
        udpRelayMode: json['udpRelayMode'] as String?,
        ping: (json['ping'] as num?)?.toInt() ?? -1,
        sourceLink: json['sourceLink'] as String?,
      );
}

/// Converts western digits to Persian digits so numbers match the UI typography.
String faNum(Object value) {
  const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  var text = value.toString();
  for (var i = 0; i < western.length; i++) {
    text = text.replaceAll(western[i], persian[i]);
  }
  return text;
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '۰';
  const units = ['بایت', 'کیلوبایت', 'مگابایت', 'گیگابایت', 'ترابایت'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final rounded =
      value >= 100 ? value.round().toString() : value.toStringAsFixed(1);
  return '${faNum(rounded)} ${units[unit]}';
}

/// A subscription group: either a remote subscription URL or local configs.
class ProxySubscription {
  ProxySubscription({
    required this.id,
    required this.name,
    required this.kind,
    required this.nodes,
    this.url,
    this.quotaRaw,
    this.downloadBytes = 0,
    this.uploadBytes = 0,
    this.totalBytes = 0,
    this.expireAt,
  });

  final String id;
  String name;
  final String kind;
  final List<ProxyNode> nodes;
  final String? url;
  String? quotaRaw;
  int downloadBytes;
  int uploadBytes;
  int totalBytes;
  DateTime? expireAt;

  int get usedBytes => downloadBytes + uploadBytes;
  int get remainingBytes =>
      totalBytes <= 0 ? 0 : (totalBytes - usedBytes).clamp(0, totalBytes);

  String get quota {
    if (totalBytes <= 0) {
      if (usedBytes > 0) return '${formatBytes(usedBytes)} مصرف‌شده';
      return 'نامحدود';
    }
    return '${formatBytes(remainingBytes)} باقی‌مانده';
  }

  String get expiry {
    final expire = expireAt;
    if (expire == null) return 'بدون تاریخ انقضا';
    final days = expire.difference(DateTime.now()).inDays;
    if (days < 0) return 'منقضی شده';
    if (days > 3650) return 'بدون تاریخ انقضا';
    return '${faNum(days)} روز باقی‌مانده';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'kind': kind,
        'url': url,
        'nodes': nodes.map((node) => node.toJson()).toList(),
        'quotaRaw': quotaRaw,
        'downloadBytes': downloadBytes,
        'uploadBytes': uploadBytes,
        'totalBytes': totalBytes,
        'expireAt': expireAt?.toIso8601String(),
      };

  static ProxySubscription fromJson(Map<String, dynamic> json) =>
      ProxySubscription(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? 'اشتراک',
        kind: (json['kind'] as String?) ?? 'لینک اشتراک',
        url: json['url'] as String?,
        quotaRaw: json['quotaRaw'] as String?,
        downloadBytes: (json['downloadBytes'] as num?)?.toInt() ?? 0,
        uploadBytes: (json['uploadBytes'] as num?)?.toInt() ?? 0,
        totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
        expireAt: DateTime.tryParse((json['expireAt'] as String?) ?? ''),
        nodes: (json['nodes'] as List<dynamic>? ?? const <dynamic>[])
            .map((item) =>
                ProxyNode.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

/// User preferences that shape the generated core config.
class AppSettings {
  AppSettings({
    this.core = CoreKind.auto,
    this.directIran = true,
    this.adBlock = false,
    this.autoConnect = false,
    this.showMap = true,
    this.animations = true,
    this.preferFastest = true,
    this.autoSwitch = true,
    this.showIp = true,
    this.mtu = 1500,
    this.remoteDns = 'https://1.1.1.1/dns-query',
  });

  CoreKind core;
  bool directIran;
  bool adBlock;
  bool autoConnect;
  bool showMap;
  bool animations;
  bool preferFastest;

  /// Keeps testing every server in automatic mode and reconnects to the best.
  bool autoSwitch;

  /// Shows the public IP card and the IP based map.
  bool showIp;
  int mtu;
  String remoteDns;

  /// How often the automatic mode re-tests the servers.
  static const Duration probeInterval = Duration(seconds: 10);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'core': core.name,
        'directIran': directIran,
        'adBlock': adBlock,
        'autoConnect': autoConnect,
        'showMap': showMap,
        'animations': animations,
        'preferFastest': preferFastest,
        'autoSwitch': autoSwitch,
        'showIp': showIp,
        'mtu': mtu,
        'remoteDns': remoteDns,
      };

  static AppSettings fromJson(Map<String, dynamic> json) => AppSettings(
        core: CoreKind.fromName(json['core'] as String?),
        directIran: json['directIran'] != false,
        adBlock: json['adBlock'] == true,
        autoConnect: json['autoConnect'] == true,
        showMap: json['showMap'] != false,
        animations: json['animations'] != false,
        preferFastest: json['preferFastest'] != false,
        autoSwitch: json['autoSwitch'] != false,
        showIp: json['showIp'] != false,
        mtu: (json['mtu'] as num?)?.toInt() ?? 1500,
        remoteDns:
            (json['remoteDns'] as String?) ?? 'https://1.1.1.1/dns-query',
      );
}

/// Serialises a node back into the canonical share link for that protocol.
String nodeToLink(ProxyNode node) {
  final query = <String, String>{};
  void add(String key, String? value) {
    if (value != null && value.isNotEmpty) query[key] = value;
  }

  if (node.network != 'tcp') add('type', node.network);
  add('security', node.security == 'none' ? null : node.security);
  add('sni', node.sni);
  add('host', node.hostHeader);
  add('path', node.path);
  add('serviceName', node.serviceName);
  add('fp', node.fingerprint);
  add('pbk', node.publicKey);
  add('sid', node.shortId);
  add('flow', node.flow);
  if (node.alpn.isNotEmpty) add('alpn', node.alpn.join(','));
  if (node.allowInsecure) add('allowInsecure', '1');

  final suffix = query.entries
      .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');
  final fragment = '#${Uri.encodeComponent(node.name)}';
  final hostPart = node.host.contains(':')
      ? '[${node.host}]:${node.port}'
      : '${node.host}:${node.port}';
  final tail = suffix.isEmpty ? fragment : '?$suffix$fragment';

  switch (node.type) {
    case 'vmess':
      final payload = jsonEncode(<String, dynamic>{
        'v': '2',
        'ps': node.name,
        'add': node.host,
        'port': '${node.port}',
        'id': node.credential,
        'aid': '0',
        'scy': 'auto',
        'net': node.network,
        'type': 'none',
        'host': node.hostHeader ?? '',
        'path': node.path ?? '',
        'tls': node.usesTls ? 'tls' : '',
        'sni': node.sni ?? '',
        'alpn': node.alpn.join(','),
      });
      return 'vmess://${base64Encode(utf8.encode(payload))}';
    case 'shadowsocks':
      final userInfo = base64Url
          .encode(
              utf8.encode('${node.method ?? 'aes-256-gcm'}:${node.credential}'))
          .replaceAll('=', '');
      return 'ss://$userInfo@$hostPart$fragment';
    default:
      final scheme = node.type;
      return '$scheme://${Uri.encodeComponent(node.credential)}@$hostPart$tail';
  }
}
