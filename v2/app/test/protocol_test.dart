import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zoomx/src/config_builder.dart';
import 'package:zoomx/src/link_parser.dart';
import 'package:zoomx/src/models.dart';

void main() {
  test('parses a VLESS reality grpc link', () {
    final node = LinkParser.parseLink(
      'vless://11111111-2222-3333-4444-555555555555@example.com:443'
      '?type=grpc&security=reality&sni=cdn.example.com&pbk=PUBKEY&sid=ab12'
      '&flow=xtls-rprx-vision&serviceName=grpcsvc#Germany%2001',
    );

    expect(node, isNotNull);
    expect(node!.type, 'vless');
    expect(node.host, 'example.com');
    expect(node.port, 443);
    expect(node.network, 'grpc');
    expect(node.security, 'reality');
    expect(node.serviceName, 'grpcsvc');
    expect(node.name, 'Germany 01');
    expect(node.country, 'آلمان');
  });

  test('parses a VMess base64 payload', () {
    final payload = jsonEncode(<String, String>{
      'v': '2',
      'ps': 'NL 01',
      'add': 'nl.example.com',
      'port': '8080',
      'id': 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
      'net': 'ws',
      'path': '/ws',
      'host': 'nl.example.com',
      'tls': 'tls',
    });
    final node =
        LinkParser.parseLink('vmess://${base64Encode(utf8.encode(payload))}');

    expect(node, isNotNull);
    expect(node!.type, 'vmess');
    expect(node.network, 'ws');
    expect(node.security, 'tls');
    expect(node.path, '/ws');
    expect(node.port, 8080);
  });

  test('parses a shadowsocks SIP002 link', () {
    final userInfo = base64Url
        .encode(utf8.encode('aes-256-gcm:secretpass'))
        .replaceAll('=', '');
    final node =
        LinkParser.parseLink('ss://$userInfo@ss.example.com:8388#Netherlands');

    expect(node, isNotNull);
    expect(node!.type, 'shadowsocks');
    expect(node.method, 'aes-256-gcm');
    expect(node.credential, 'secretpass');
    expect(node.port, 8388);
  });

  test('decodes a base64 subscription body', () {
    final body = base64Encode(utf8.encode(
      'trojan://pwd@tr.example.com:443?sni=tr.example.com#Turkey\n'
      'tuic://uuid-1:pwd@tuic.example.com:8443?sni=tuic.example.com#Tuic',
    ));
    final parsed = LinkParser.parseSubscription(body, headers: <String, String>{
      'subscription-userinfo':
          'upload=10; download=20; total=100; expire=1900000000',
    });

    expect(parsed.nodes.length, 2);
    expect(parsed.nodes.first.type, 'trojan');
    expect(parsed.nodes.last.type, 'tuic');
    expect(parsed.quotaRaw, contains('total=100'));
  });

  test('builds sing-box outbound with tls and transport', () {
    final node = LinkParser.parseLink(
      'vless://uuid-value@example.com:443?type=ws&security=tls&sni=example.com&path=%2Fws&host=example.com#DE',
    )!;
    final config = buildSingBoxConfig(node: node, settings: AppSettings());

    final outbounds = config['outbounds'] as List<dynamic>;
    final proxy = outbounds.first as Map<String, dynamic>;
    expect(proxy['type'], 'vless');
    expect(proxy['server'], 'example.com');
    expect(proxy['uuid'], 'uuid-value');
    expect((proxy['tls'] as Map<String, dynamic>)['enabled'], true);
    expect((proxy['transport'] as Map<String, dynamic>)['type'], 'ws');
    expect((config['route'] as Map<String, dynamic>)['final'], 'proxy');
  });

  test('builds xray outbound for vless', () {
    final node = LinkParser.parseLink(
        'vless://uuid-value@example.com:443?security=tls&sni=example.com#DE')!;
    final config = buildXrayConfig(node: node, settings: AppSettings());

    final outbounds = config['outbounds'] as List<dynamic>;
    final proxy = outbounds.first as Map<String, dynamic>;
    expect(proxy['protocol'], 'vless');
    final settings = proxy['settings'] as Map<String, dynamic>;
    final vnext =
        (settings['vnext'] as List<dynamic>).first as Map<String, dynamic>;
    expect(vnext['address'], 'example.com');
    expect(proxy.containsKey('streamSettings'), isTrue);
  });

  test('xray is only chosen for supported protocols', () {
    final vless = LinkParser.parseLink('vless://uuid@a.com:443#A')!;
    final hysteria = LinkParser.parseLink('hysteria2://pwd@b.com:443#B')!;
    final xraySettings = AppSettings(core: CoreKind.xray);

    expect(resolveCore(vless, xraySettings), CoreKind.xray);
    expect(resolveCore(hysteria, xraySettings), CoreKind.singBox);
  });
}
