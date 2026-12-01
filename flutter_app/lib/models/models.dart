class Device {
  final String id;
  final String name;
  final String host;
  final String osType;
  final String token;
  final bool online;
  final String lastSeen;

  Device({
    required this.id,
    required this.name,
    required this.host,
    this.osType = '',
    this.token = '',
    this.online = false,
    this.lastSeen = '',
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      host: json['host'] ?? '',
      osType: json['os_type'] ?? '',
      token: json['token'] ?? '',
      online: json['online'] == true || json['online'] == 1,
      lastSeen: json['last_seen'] ?? '',
    );
  }
}

class Metric {
  final double cpu;
  final double memory;
  final int memoryTotal;
  final int memoryUsed;
  final int diskTotal;
  final int diskUsed;
  final double diskPercent;
  final int netSent;
  final int netRecv;
  final double load1;
  final double load5;
  final double load15;
  final int uptime;

  Metric({
    this.cpu = 0,
    this.memory = 0,
    this.memoryTotal = 0,
    this.memoryUsed = 0,
    this.diskTotal = 0,
    this.diskUsed = 0,
    this.diskPercent = 0,
    this.netSent = 0,
    this.netRecv = 0,
    this.load1 = 0,
    this.load5 = 0,
    this.load15 = 0,
    this.uptime = 0,
  });

  factory Metric.fromJson(Map<String, dynamic> json) {
    return Metric(
      cpu: (json['cpu_percent'] ?? 0).toDouble(),
      memory: (json['memory_percent'] ?? 0).toDouble(),
      memoryTotal: (json['memory_total'] ?? 0).toInt(),
      memoryUsed: (json['memory_used'] ?? 0).toInt(),
      diskTotal: (json['disk_total'] ?? 0).toInt(),
      diskUsed: (json['disk_used'] ?? 0).toInt(),
      diskPercent: (json['disk_percent'] ?? 0).toDouble(),
      netSent: (json['net_sent'] ?? 0).toInt(),
      netRecv: (json['net_recv'] ?? 0).toInt(),
      load1: (json['load_1'] ?? 0).toDouble(),
      load5: (json['load_5'] ?? 0).toDouble(),
      load15: (json['load_15'] ?? 0).toDouble(),
      uptime: (json['uptime'] ?? 0).toInt(),
    );
  }
}

class Incident {
  final int id;
  final String deviceId;
  final String deviceName;
  final String title;
  final String level;
  final bool resolved;
  final String createdAt;

  Incident({
    required this.id, required this.deviceId, required this.deviceName,
    required this.title, this.level = 'warning', this.resolved = false, this.createdAt = '',
  });

  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      id: (json['id'] ?? 0).toInt(),
      deviceId: json['device_id'] ?? '',
      deviceName: json['device_name'] ?? '',
      title: json['title'] ?? '',
      level: json['level'] ?? 'warning',
      resolved: json['resolved'] == true || json['resolved'] == 1,
      createdAt: json['created_at'] ?? '',
    );
  }
}

class WSMessage {
  final String type;
  final dynamic payload;
  final String? deviceId;

  WSMessage({required this.type, this.payload, this.deviceId});

  factory WSMessage.fromJson(Map<String, dynamic> json) {
    return WSMessage(
      type: json['type'] ?? '',
      payload: json['payload'],
      deviceId: json['device_id'],
    );
  }
}
