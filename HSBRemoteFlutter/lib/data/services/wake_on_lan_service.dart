import 'dart:io';
import 'dart:typed_data';

/// 跨平台 Wake-on-LAN 魔法包发送服务（移植自 `WakeOnLAN.swift`）
class WakeOnLanService {
  static Uint8List buildMagicPacket(String mac) {
    final normalized = mac.trim().toLowerCase().replaceAll('-', ':');
    final parts = normalized.split(':');
    if (parts.length != 6) {
      throw FormatException('Invalid MAC address: $mac');
    }
    final octets = parts.map((p) => int.parse(p, radix: 16)).toList();
    if (octets.any((b) => b < 0 || b > 255)) {
      throw FormatException('Invalid MAC octet in: $mac');
    }

    final packet = Uint8List(6 + 16 * 6);
    for (var i = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (var r = 0; r < 16; r++) {
      final offset = 6 + r * 6;
      for (var i = 0; i < 6; i++) {
        packet[offset + i] = octets[i];
      }
    }
    return packet;
  }

  static Future<void> send({
    required String mac,
    String? targetIp,
    int port = 9,
  }) async {
    final packet = buildMagicPacket(mac);
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    try {
      socket.broadcastEnabled = true;
      final destinations = <String>['255.255.255.255'];
      if (targetIp != null && targetIp.trim().isNotEmpty) {
        final ip = targetIp.trim();
        final segs = ip.split('.');
        if (segs.length == 4) {
          destinations.insert(0, '${segs[0]}.${segs[1]}.${segs[2]}.255');
        }
        destinations.add(ip);
      }
      for (final dest in destinations) {
        final addr = InternetAddress.tryParse(dest);
        if (addr != null) {
          socket.send(packet, addr, port);
        }
      }
    } finally {
      socket.close();
    }
  }
}
