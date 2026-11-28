import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'config_builder.dart';
import 'models.dart';

/// The public identity of the phone, as seen by the internet.
///
/// It is fetched twice: once straight from the phone (before the tunnel is up)
/// and once through the tunnel, so the UI can show what actually changed.
class IpInfo {
  const IpInfo({
    required this.ip,
    this.countryCode = '',
    this.countryName = '',
    this.city = '',
    this.region = '',
    this.isp = '',
    this.latitude,
    this.longitude,
    this.roundTripMs = 0,
    required this.at,
    this.viaTunnel = false,
  });

  final String ip;
  final String countryCode;
  final String countryName;
  final String city;
  final String region;
  final String isp;
  final double? latitude;
  final double? longitude;
  final int roundTripMs;
  final DateTime at;
  final bool viaTunnel;

  bool get hasLocation => latitude != null && longitude != null;

  String get flag => flagForCode(countryCode);

  String get country => countryForCode(countryCode, raw: countryName);

  /// `تهران · ایران` when both are known, otherwise whatever is available.
  String get place {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (city.trim().toLowerCase() != country.toLowerCase()) country,
    ];
    return parts.isEmpty ? ip : parts.join(' · ');
  }

  String get provider => isp.trim().isEmpty ? 'نامشخص' : isp.trim();

  /// Short line for the map label: city, or the provider when there is no city.
  String get shortLabel => city.trim().isEmpty ? ip : city.trim();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ip': ip,
        'countryCode': countryCode,
        'countryName': countryName,
        'city': city,
        'region': region,
        'isp': isp,
        'latitude': latitude,
        'longitude': longitude,
        'roundTripMs': roundTripMs,
        'at': at.toIso8601String(),
        'viaTunnel': viaTunnel,
      };

  static IpInfo? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final ip = '${json['ip'] ?? ''}'.trim();
    if (ip.isEmpty) return null;
    return IpInfo(
      ip: ip,
      countryCode: '${json['countryCode'] ?? ''}',
      countryName: '${json['countryName'] ?? ''}',
      city: '${json['city'] ?? ''}',
      region: '${json['region'] ?? ''}',
      isp: '${json['isp'] ?? ''}',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      roundTripMs: (json['roundTripMs'] as num?)?.toInt() ?? 0,
      at: DateTime.tryParse('${json['at'] ?? ''}') ?? DateTime.now(),
      viaTunnel: json['viaTunnel'] == true,
    );
  }
}

/// Looks up the public IP directly and through the local core.
///
/// The app itself is excluded from the VPN, so a normal request always reports
/// the carrier IP. Requests for the tunneled address go through the local HTTP
/// inbound that the generated core config opens on [CorePorts.http].
class IpLookup {
  /// Endpoints are tried in order; the first valid answer wins.
  static const List<String> _endpoints = <String>[
    'https://ipwho.is/?fields=success,ip,country,country_code,city,region,latitude,longitude,connection,flag',
    'https://ipapi.co/json/',
    'https://ipinfo.io/json',
  ];

  static const Duration _timeout = Duration(seconds: 9);

  /// Public IP that the phone currently presents without any tunnel.
  static Future<IpInfo?> direct() => _lookup(proxyPort: null);

  /// Public IP as seen through the running tunnel.
  static Future<IpInfo?> throughTunnel() => _lookup(proxyPort: CorePorts.http);

  static Future<IpInfo?> _lookup({int? proxyPort}) async {
    for (final endpoint in _endpoints) {
      final info = await _request(endpoint, proxyPort: proxyPort);
      if (info != null) return info;
    }
    return null;
  }

  static Future<IpInfo?> _request(String endpoint, {int? proxyPort}) async {
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..idleTimeout = const Duration(seconds: 5)
      ..userAgent = 'ZoomX/3.2 (Flutter)';
    if (proxyPort != null) {
      client.findProxy = (Uri uri) => 'PROXY 127.0.0.1:$proxyPort';
    } else {
      client.findProxy = (Uri uri) => 'DIRECT';
    }
    final watch = Stopwatch()..start();
    try {
      final request =
          await client.getUrl(Uri.parse(endpoint)).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return null;
      }
      final body =
          await response.transform(utf8.decoder).join().timeout(_timeout);
      watch.stop();
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      return _parse(Map<String, dynamic>.from(decoded),
          watch.elapsedMilliseconds, proxyPort != null);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static IpInfo? _parse(
      Map<String, dynamic> json, int elapsed, bool viaTunnel) {
    // ipwho.is marks failures with success:false; the other providers simply
    // omit the fields we need.
    if (json['success'] == false) return null;
    final ip = '${json['ip'] ?? json['query'] ?? ''}'.trim();
    if (ip.isEmpty || !_looksLikeIp(ip)) return null;

    final connection = json['connection'];
    final connectionMap = connection is Map
        ? Map<String, dynamic>.from(connection)
        : const <String, dynamic>{};

    final countryCode =
        '${json['country_code'] ?? json['countryCode'] ?? json['country'] ?? ''}'
            .trim();
    // ipinfo.io returns the country in `country` as a 2 letter code and the
    // full name only in `country_name`; ipapi.co returns a 2 letter code too.
    final code = countryCode.length == 2 ? countryCode.toUpperCase() : '';

    final latitude = _toDouble(json['latitude'] ?? json['lat']);
    final longitude = _toDouble(json['longitude'] ?? json['lon']);

    return IpInfo(
      ip: ip,
      countryCode: code,
      countryName:
          '${json['country_name'] ?? (countryCode.length > 2 ? countryCode : '')}',
      city: '${json['city'] ?? ''}',
      region: '${json['region'] ?? json['regionName'] ?? ''}',
      isp:
          '${connectionMap['isp'] ?? connectionMap['org'] ?? json['org'] ?? json['asn'] ?? ''}',
      latitude: latitude,
      longitude: longitude,
      roundTripMs: elapsed,
      at: DateTime.now(),
      viaTunnel: viaTunnel,
    );
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static bool _looksLikeIp(String value) {
    final ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
    return ipv4.hasMatch(value) || value.contains(':');
  }
}
