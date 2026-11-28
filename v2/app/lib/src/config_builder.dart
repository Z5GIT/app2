import 'models.dart';

/// Local ports used between the core, the tun2socks bridge and the UI.
class CorePorts {
  static const int socks = 2080;

  /// Plain HTTP proxy inbound. The app talks to it to learn its tunneled IP.
  static const int http = 2081;
  static const int clashApi = 9090;
  static const int xrayApi = 10085;
}

/// File names of the rule-sets that are bundled inside the APK.
const Map<String, String> _ruleSetFiles = <String, String>{
  'geoip-ir': 'geoip-ir.srs',
  'geosite-ir': 'geosite-ir.srs',
  'geosite-ads': 'geosite-category-ads-all.srs',
};

/// Builds a sing-box 1.14 `config.json` for the given node.
Map<String, dynamic> buildSingBoxConfig({
  required ProxyNode node,
  required AppSettings settings,
  String? ruleSetDir,
}) {
  final ruleSets = <Map<String, dynamic>>[];
  final rules = <Map<String, dynamic>>[];

  // The rule-sets ship with the APK. Downloading them at start-up is what used
  // to abort the core on filtered networks before it opened the SOCKS port.
  final localRuleSets = ruleSetDir != null && ruleSetDir.isNotEmpty;

  if (settings.directIran && localRuleSets) {
    ruleSets
      ..add(_localRuleSet('geoip-ir', ruleSetDir))
      ..add(_localRuleSet('geosite-ir', ruleSetDir));
    rules.add(<String, dynamic>{
      'rule_set': <String>['geoip-ir', 'geosite-ir'],
      'action': 'route',
      'outbound': 'direct',
    });
  }
  if (settings.adBlock && localRuleSets) {
    ruleSets.add(_localRuleSet('geosite-ads', ruleSetDir));
    rules.add(<String, dynamic>{
      'rule_set': <String>['geosite-ads'],
      'action': 'reject',
    });
  }

  final config = <String, dynamic>{
    'log': <String, dynamic>{'level': 'info', 'timestamp': true},
    'inbounds': <Map<String, dynamic>>[
      <String, dynamic>{
        'type': 'socks',
        'tag': 'socks-in',
        'listen': '127.0.0.1',
        'listen_port': CorePorts.socks,
        'users': <Map<String, dynamic>>[],
      },
      <String, dynamic>{
        'type': 'http',
        'tag': 'http-in',
        'listen': '127.0.0.1',
        'listen_port': CorePorts.http,
      },
    ],
    'outbounds': <Map<String, dynamic>>[
      _singBoxOutbound(node),
      <String, dynamic>{'type': 'direct', 'tag': 'direct'},
    ],
    'route': <String, dynamic>{
      if (ruleSets.isNotEmpty) 'rule_set': ruleSets,
      if (rules.isNotEmpty) 'rules': rules,
      'final': 'proxy',
    },
    'experimental': <String, dynamic>{
      'clash_api': <String, dynamic>{
        'external_controller': '127.0.0.1:${CorePorts.clashApi}',
        'default_mode': 'rule',
      },
    },
  };
  return config;
}

Map<String, dynamic> _localRuleSet(String tag, String dir) => <String, dynamic>{
      'tag': tag,
      'type': 'local',
      'format': 'binary',
      'path': '$dir/${_ruleSetFiles[tag]}',
    };

Map<String, dynamic> _singBoxTls(ProxyNode node) {
  final tls = <String, dynamic>{
    'enabled': true,
    'server_name': node.sni ?? node.hostHeader ?? node.host,
    'insecure': node.allowInsecure,
  };
  if (node.alpn.isNotEmpty) tls['alpn'] = node.alpn;
  if (node.fingerprint != null && node.fingerprint!.isNotEmpty) {
    tls['utls'] = <String, dynamic>{
      'enabled': true,
      'fingerprint': node.fingerprint
    };
  }
  if (node.security == 'reality' && (node.publicKey ?? '').isNotEmpty) {
    tls['reality'] = <String, dynamic>{
      'enabled': true,
      'public_key': node.publicKey,
      'short_id': node.shortId ?? '',
    };
  }
  return tls;
}

Map<String, dynamic>? _singBoxTransport(ProxyNode node) {
  switch (node.network) {
    case 'ws':
      final transport = <String, dynamic>{
        'type': 'ws',
        'path': node.path ?? '/',
      };
      if ((node.hostHeader ?? '').isNotEmpty) {
        transport['headers'] = <String, String>{'Host': node.hostHeader!};
      }
      return transport;
    case 'grpc':
      return <String, dynamic>{
        'type': 'grpc',
        'service_name': node.serviceName ?? node.path ?? '',
      };
    case 'http':
      return <String, dynamic>{
        'type': 'http',
        'host': <String>[node.hostHeader ?? node.host],
        'path': node.path ?? '/',
      };
    default:
      return null;
  }
}

Map<String, dynamic> _singBoxOutbound(ProxyNode node) {
  final outbound = <String, dynamic>{
    'type': node.type,
    'tag': 'proxy',
    'server': node.host,
    'server_port': node.port,
  };
  switch (node.type) {
    case 'vless':
      outbound['uuid'] = node.credential;
      if ((node.flow ?? '').isNotEmpty) outbound['flow'] = node.flow;
    case 'vmess':
      outbound['uuid'] = node.credential;
      outbound['alter_id'] = 0;
      outbound['security'] = 'auto';
    case 'trojan':
      outbound['password'] = node.credential;
    case 'shadowsocks':
      outbound['method'] = node.method ?? 'aes-256-gcm';
      outbound['password'] = node.credential;
    case 'hysteria2':
      outbound['password'] = node.credential;
      if ((node.obfs ?? '').isNotEmpty) {
        outbound['obfs'] = <String, dynamic>{
          'type': node.obfs,
          'password': node.obfsPassword ?? '',
        };
      }
    case 'tuic':
      outbound['uuid'] = node.credential;
      outbound['password'] = node.method ?? '';
      if ((node.congestionControl ?? '').isNotEmpty) {
        outbound['congestion_control'] = node.congestionControl;
      }
      if ((node.udpRelayMode ?? '').isNotEmpty)
        outbound['udp_relay_mode'] = node.udpRelayMode;
  }

  if (node.type != 'shadowsocks' && node.usesTls) {
    outbound['tls'] = _singBoxTls(node);
  }
  final transport = _singBoxTransport(node);
  if (transport != null && node.usesTls) outbound['transport'] = transport;
  return outbound;
}

/// Builds an Xray-core `config.json` for the given node.
Map<String, dynamic> buildXrayConfig({
  required ProxyNode node,
  required AppSettings settings,
}) {
  return <String, dynamic>{
    'log': <String, dynamic>{'loglevel': 'warning'},
    'stats': <String, dynamic>{},
    'policy': <String, dynamic>{
      'system': <String, dynamic>{
        'statsInboundUplink': true,
        'statsInboundDownlink': true,
        'statsOutboundUplink': true,
        'statsOutboundDownlink': true,
      },
    },
    'api': <String, dynamic>{
      'tag': 'api',
      'services': <String>['StatsService'],
    },
    'inbounds': <Map<String, dynamic>>[
      <String, dynamic>{
        'tag': 'socks-in',
        'listen': '127.0.0.1',
        'port': CorePorts.socks,
        'protocol': 'socks',
        'settings': <String, dynamic>{'auth': 'noauth', 'udp': true},
      },
      <String, dynamic>{
        'tag': 'http-in',
        'listen': '127.0.0.1',
        'port': CorePorts.http,
        'protocol': 'http',
        'settings': <String, dynamic>{},
      },
      <String, dynamic>{
        'tag': 'api',
        'listen': '127.0.0.1',
        'port': CorePorts.xrayApi,
        'protocol': 'dokodemo-door',
        'settings': <String, dynamic>{'address': '127.0.0.1'},
      },
    ],
    'outbounds': <Map<String, dynamic>>[
      _xrayOutbound(node),
      <String, dynamic>{
        'tag': 'direct',
        'protocol': 'freedom',
        'settings': <String, dynamic>{'domainStrategy': 'UseIP'},
      },
      <String, dynamic>{'tag': 'blocked', 'protocol': 'blackhole'},
    ],
    'routing': <String, dynamic>{
      'domainStrategy': 'AsIs',
      'rules': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'field',
          'inboundTag': <String>['api'],
          'outboundTag': 'api',
        },
      ],
    },
  };
}

Map<String, dynamic> _xrayStream(ProxyNode node) {
  final stream = <String, dynamic>{
    'network': node.network == 'grpc'
        ? 'grpc'
        : (node.network == 'ws'
            ? 'ws'
            : (node.network == 'http' ? 'http' : 'tcp')),
    'security': node.security == 'reality'
        ? 'reality'
        : (node.usesTls ? 'tls' : 'none'),
  };
  if (node.security == 'reality') {
    stream['realitySettings'] = <String, dynamic>{
      'serverName': node.sni ?? node.hostHeader ?? node.host,
      'fingerprint': node.fingerprint ?? 'chrome',
      'publicKey': node.publicKey ?? '',
      'shortId': node.shortId ?? '',
      'show': false,
    };
  } else if (node.usesTls) {
    stream['tlsSettings'] = <String, dynamic>{
      'serverName': node.sni ?? node.hostHeader ?? node.host,
      'allowInsecure': node.allowInsecure,
      if (node.alpn.isNotEmpty) 'alpn': node.alpn,
      if ((node.fingerprint ?? '').isNotEmpty) 'fingerprint': node.fingerprint,
    };
  }
  if (node.network == 'ws') {
    stream['wsSettings'] = <String, dynamic>{
      'path': node.path ?? '/',
      if ((node.hostHeader ?? '').isNotEmpty)
        'headers': <String, String>{'Host': node.hostHeader!},
    };
  } else if (node.network == 'grpc') {
    stream['grpcSettings'] = <String, dynamic>{
      'serviceName': node.serviceName ?? node.path ?? ''
    };
  } else if (node.network == 'http') {
    stream['httpSettings'] = <String, dynamic>{
      'host': <String>[node.hostHeader ?? node.host],
      'path': node.path ?? '/',
    };
  }
  return stream;
}

Map<String, dynamic> _xrayOutbound(ProxyNode node) {
  final outbound = <String, dynamic>{'tag': 'proxy'};
  switch (node.type) {
    case 'vless':
      outbound['protocol'] = 'vless';
      outbound['settings'] = <String, dynamic>{
        'vnext': <Map<String, dynamic>>[
          <String, dynamic>{
            'address': node.host,
            'port': node.port,
            'users': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': node.credential,
                'encryption': 'none',
                if ((node.flow ?? '').isNotEmpty) 'flow': node.flow,
              },
            ],
          },
        ],
      };
    case 'vmess':
      outbound['protocol'] = 'vmess';
      outbound['settings'] = <String, dynamic>{
        'vnext': <Map<String, dynamic>>[
          <String, dynamic>{
            'address': node.host,
            'port': node.port,
            'users': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': node.credential,
                'alterId': 0,
                'security': 'auto'
              },
            ],
          },
        ],
      };
    case 'trojan':
      outbound['protocol'] = 'trojan';
      outbound['settings'] = <String, dynamic>{
        'servers': <Map<String, dynamic>>[
          <String, dynamic>{
            'address': node.host,
            'port': node.port,
            'password': node.credential
          },
        ],
      };
    case 'shadowsocks':
      outbound['protocol'] = 'shadowsocks';
      outbound['settings'] = <String, dynamic>{
        'servers': <Map<String, dynamic>>[
          <String, dynamic>{
            'address': node.host,
            'port': node.port,
            'method': node.method ?? 'aes-256-gcm',
            'password': node.credential,
          },
        ],
      };
  }
  outbound['streamSettings'] = _xrayStream(node);
  return outbound;
}

/// Which engine can run this node with the current preference.
///
/// `auto` looks at the config itself: the protocols that only sing-box speaks
/// (Hysteria2/TUIC) always use sing-box, as do configs that need the rule-sets
/// bundled for sing-box. Everything else prefers Xray when it is installed,
/// because it starts faster for VLESS/VMess/Trojan/Shadowsocks.
CoreKind resolveCore(ProxyNode node, AppSettings settings,
    {bool xrayAvailable = true}) {
  switch (settings.core) {
    case CoreKind.xray:
      return node.supportsXray && xrayAvailable
          ? CoreKind.xray
          : CoreKind.singBox;
    case CoreKind.singBox:
      return CoreKind.singBox;
    case CoreKind.auto:
      if (!xrayAvailable) return CoreKind.singBox;
      if (!node.supportsXray) return CoreKind.singBox;
      // The bundled geo rule-sets are sing-box binaries, so routing rules that
      // depend on them cannot run on Xray.
      if (settings.directIran || settings.adBlock) return CoreKind.singBox;
      return CoreKind.xray;
  }
}

/// Builds the config document for the resolved engine, serialised as JSON text.
String buildConfigFor(
  ProxyNode node,
  CoreKind core,
  AppSettings settings, {
  String? ruleSetDir,
}) {
  final map = core == CoreKind.xray
      ? buildXrayConfig(node: node, settings: settings)
      : buildSingBoxConfig(
          node: node, settings: settings, ruleSetDir: ruleSetDir);
  return const JsonEncoderPretty().convert(map);
}

class JsonEncoderPretty {
  const JsonEncoderPretty();

  String convert(Object? value) => _encode(value, 0);

  String _encode(Object? value, int depth) {
    final pad = '  ' * (depth + 1);
    final endPad = '  ' * depth;
    if (value is Map) {
      if (value.isEmpty) return '{}';
      final entries = value.entries.map(
          (entry) => '$pad"${entry.key}": ${_encode(entry.value, depth + 1)}');
      return '{\n${entries.join(',\n')}\n$endPad}';
    }
    if (value is List) {
      if (value.isEmpty) return '[]';
      final items = value.map((item) => '$pad${_encode(item, depth + 1)}');
      return '[\n${items.join(',\n')}\n$endPad]';
    }
    if (value is String) return _quote(value);
    if (value is num || value is bool) return '$value';
    if (value == null) return 'null';
    return _quote('$value');
  }

  String _quote(String value) {
    final buffer = StringBuffer('"');
    for (final unit in value.codeUnits) {
      switch (unit) {
        case 0x22:
          buffer.write(r'\"');
        case 0x5c:
          buffer.write(r'\\');
        case 0x0a:
          buffer.write(r'\n');
        case 0x0d:
          buffer.write(r'\r');
        case 0x09:
          buffer.write(r'\t');
        default:
          if (unit < 0x20) {
            buffer.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
          } else {
            buffer.writeCharCode(unit);
          }
      }
    }
    buffer.write('"');
    return buffer.toString();
  }
}
