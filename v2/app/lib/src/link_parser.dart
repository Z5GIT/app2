import 'dart:convert';

import 'models.dart';

/// Result of decoding a subscription body.
class ParsedSubscription {
  ParsedSubscription({required this.nodes, this.quotaRaw});

  final List<ProxyNode> nodes;
  final String? quotaRaw;
}

/// Parses VLESS / VMess / Trojan / Shadowsocks / Hysteria2 / TUIC share links
/// and whole subscription payloads (plain or base64 encoded).
class LinkParser {
  static String _dec(String value) {
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value.replaceAll('+', ' ');
    }
  }

  static String? _b64(String input) {
    var text = input
        .replaceAll('-', '+')
        .replaceAll('_', '/')
        .replaceAll(RegExp(r'\s'), '');
    if (text.isEmpty) return null;
    final remainder = text.length % 4;
    if (remainder != 0)
      text = text.padRight(text.length + (4 - remainder), '=');
    try {
      return utf8.decode(base64Decode(text));
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _query(String raw) {
    final result = <String, String>{};
    for (final part in raw.split('&')) {
      if (part.isEmpty) continue;
      final index = part.indexOf('=');
      if (index < 0) {
        result[_dec(part).toLowerCase()] = '';
      } else {
        result[_dec(part.substring(0, index)).toLowerCase()] =
            _dec(part.substring(index + 1));
      }
    }
    return result;
  }

  /// Splits `host:port` / `[ipv6]:port`.
  static ({String host, int port})? _hostPort(String raw) {
    final body = raw.trim();
    if (body.startsWith('[')) {
      final close = body.indexOf(']');
      if (close < 0) return null;
      final host = body.substring(1, close);
      final rest = body.substring(close + 1);
      final port = int.tryParse(rest.replaceFirst(':', ''));
      if (port == null) return null;
      return (host: host, port: port);
    }
    final index = body.lastIndexOf(':');
    if (index <= 0) return null;
    final host = body.substring(0, index);
    final port = int.tryParse(body.substring(index + 1));
    if (port == null || port <= 0 || port > 65535) return null;
    return (host: host, port: port);
  }

  static String _nodeId(String type, String host, int port, String credential) {
    var hash = 0;
    final seed = '$type|$host|$port|$credential';
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return '${type}_${host.hashCode.abs().toRadixString(16)}_${port}_${hash.toRadixString(16)}';
  }

  /// Parses one share link. Returns `null` when the link is not supported.
  static ProxyNode? parseLink(String input, {String? fallbackName}) {
    final raw = input.trim();
    if (raw.isEmpty) return null;
    final schemeEnd = raw.indexOf('://');
    if (schemeEnd <= 0) return null;
    final scheme = raw.substring(0, schemeEnd).toLowerCase();
    final rest = raw.substring(schemeEnd + 3);

    switch (scheme) {
      case 'vless':
      case 'trojan':
      case 'hysteria2':
      case 'hy2':
      case 'tuic':
        return _parseUriStyle(
            scheme == 'hy2' ? 'hysteria2' : scheme, rest, fallbackName);
      case 'vmess':
        return _parseVmess(rest, fallbackName);
      case 'ss':
        return _parseShadowsocks(rest, fallbackName);
      default:
        return null;
    }
  }

  static ProxyNode? _parseUriStyle(
      String type, String rest, String? fallbackName) {
    var body = rest;
    var name = '';
    final hashIndex = body.lastIndexOf('#');
    if (hashIndex >= 0) {
      name = _dec(body.substring(hashIndex + 1)).trim();
      body = body.substring(0, hashIndex);
    }
    var queryRaw = '';
    final queryIndex = body.indexOf('?');
    if (queryIndex >= 0) {
      queryRaw = body.substring(queryIndex + 1);
      body = body.substring(0, queryIndex);
    }
    final atIndex = body.lastIndexOf('@');
    if (atIndex <= 0) return null;
    final userInfo = _dec(body.substring(0, atIndex));
    final hostPort = _hostPort(body.substring(atIndex + 1));
    if (hostPort == null) return null;
    final params = _query(queryRaw);

    var credential = userInfo;
    String? method;
    if (type == 'tuic') {
      final separator = userInfo.indexOf(':');
      if (separator > 0) {
        credential = userInfo.substring(0, separator);
        method = userInfo.substring(separator + 1);
      }
    }

    final network =
        (params['type'] ?? 'tcp').toLowerCase().replaceAll('h2', 'http');
    final defaultSecurity =
        (type == 'trojan' || type == 'hysteria2' || type == 'tuic')
            ? 'tls'
            : 'none';
    final security = (params['security'] ?? defaultSecurity).toLowerCase();

    return ProxyNode(
      id: _nodeId(type, hostPort.host, hostPort.port, credential),
      name: name.isEmpty
          ? (fallbackName ?? '${hostPort.host}:${hostPort.port}')
          : name,
      type: type,
      host: hostPort.host,
      port: hostPort.port,
      credential: credential,
      method: method,
      network: network,
      security: security,
      sni: params['sni'] ?? params['peer'] ?? params['host']?.split(',').first,
      hostHeader: params['host']?.split(',').first,
      path: params['path'],
      serviceName: params['servicename'],
      alpn: (params['alpn'] ?? '')
          .split(',')
          .where((item) => item.isNotEmpty)
          .toList(),
      fingerprint: params['fp'],
      publicKey: params['pbk'],
      shortId: params['sid'],
      flow: params['flow'],
      allowInsecure:
          params['allowinsecure'] == '1' || params['insecure'] == '1',
      obfs: params['obfs'],
      obfsPassword: params['obfs-password'],
      congestionControl: params['congestion_control'],
      udpRelayMode: params['udp_relay_mode'],
      sourceLink: '$type://$rest',
    );
  }

  static ProxyNode? _parseVmess(String rest, String? fallbackName) {
    final payload = _b64(rest.split('#').first);
    if (payload == null) return null;
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      json = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    final host = '${json['add'] ?? ''}';
    final port = int.tryParse('${json['port'] ?? ''}') ?? 0;
    final uuid = '${json['id'] ?? ''}';
    if (host.isEmpty || port <= 0 || uuid.isEmpty) return null;
    final network =
        '${json['net'] ?? 'tcp'}'.toLowerCase().replaceAll('h2', 'http');
    final tls = '${json['tls'] ?? ''}'.toLowerCase();
    final name = '${json['ps'] ?? ''}'.trim();
    return ProxyNode(
      id: _nodeId('vmess', host, port, uuid),
      name: name.isEmpty ? (fallbackName ?? '$host:$port') : name,
      type: 'vmess',
      host: host,
      port: port,
      credential: uuid,
      network: network,
      security: tls == 'tls' || tls == 'reality' ? tls : 'none',
      sni: '${json['sni'] ?? ''}'.isEmpty ? null : '${json['sni']}',
      hostHeader: '${json['host'] ?? ''}'.isEmpty
          ? null
          : '${json['host']}'.split(',').first,
      path: '${json['path'] ?? ''}'.isEmpty ? null : '${json['path']}',
      serviceName: '${json['path'] ?? ''}'.isEmpty ? null : '${json['path']}',
      alpn: '${json['alpn'] ?? ''}'
          .split(',')
          .where((item) => item.isNotEmpty)
          .toList(),
      fingerprint: '${json['fp'] ?? ''}'.isEmpty ? null : '${json['fp']}',
      sourceLink: 'vmess://$rest',
    );
  }

  static ProxyNode? _parseShadowsocks(String rest, String? fallbackName) {
    var body = rest;
    var name = '';
    final hashIndex = body.lastIndexOf('#');
    if (hashIndex >= 0) {
      name = _dec(body.substring(hashIndex + 1)).trim();
      body = body.substring(0, hashIndex);
    }
    String method;
    String password;

    if (body.contains('@')) {
      final atIndex = body.lastIndexOf('@');
      final userInfo = body.substring(0, atIndex);
      final hostPort = _hostPort(body.substring(atIndex + 1));
      if (hostPort == null) return null;
      final decoded = _b64(userInfo) ?? _dec(userInfo);
      final separator = decoded.indexOf(':');
      if (separator <= 0) return null;
      method = decoded.substring(0, separator);
      password = decoded.substring(separator + 1);
      return ProxyNode(
        id: _nodeId('shadowsocks', hostPort.host, hostPort.port, password),
        name: name.isEmpty
            ? (fallbackName ?? '${hostPort.host}:${hostPort.port}')
            : name,
        type: 'shadowsocks',
        host: hostPort.host,
        port: hostPort.port,
        credential: password,
        method: method,
        sourceLink: 'ss://$rest',
      );
    }

    final decoded = _b64(body);
    if (decoded == null) return null;
    final atIndex = decoded.lastIndexOf('@');
    if (atIndex <= 0) return null;
    final userInfo = decoded.substring(0, atIndex);
    final hostPort = _hostPort(decoded.substring(atIndex + 1));
    if (hostPort == null) return null;
    final separator = userInfo.indexOf(':');
    if (separator <= 0) return null;
    method = userInfo.substring(0, separator);
    password = userInfo.substring(separator + 1);
    return ProxyNode(
      id: _nodeId('shadowsocks', hostPort.host, hostPort.port, password),
      name: name.isEmpty
          ? (fallbackName ?? '${hostPort.host}:${hostPort.port}')
          : name,
      type: 'shadowsocks',
      host: hostPort.host,
      port: hostPort.port,
      credential: password,
      method: method,
      sourceLink: 'ss://$rest',
    );
  }

  /// Parses the body returned by a subscription URL.
  static ParsedSubscription parseSubscription(String body,
      {Map<String, String> headers = const {}}) {
    String? quota;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'subscription-userinfo') {
        quota = entry.value;
        break;
      }
    }

    var text = body.trim();
    if (text.isEmpty)
      return ParsedSubscription(nodes: const [], quotaRaw: quota);

    if (!text.contains('://')) {
      final decoded = _b64(text);
      if (decoded != null && decoded.contains('://')) text = decoded.trim();
    }

    final nodes = <ProxyNode>[];
    final seen = <String>{};
    for (final line in const LineSplitter().convert(text)) {
      final candidate = line.trim();
      if (candidate.isEmpty || candidate.startsWith('#')) continue;
      final node = parseLink(candidate);
      if (node == null) continue;
      if (seen.add(node.id)) nodes.add(node);
    }
    return ParsedSubscription(nodes: nodes, quotaRaw: quota);
  }
}
