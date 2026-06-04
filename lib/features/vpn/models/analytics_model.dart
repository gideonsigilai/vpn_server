class SessionHistoryModel {
  final String id;
  final String serverName;
  final String flag;
  final String date;
  final String duration;
  final String download;
  final String upload;
  final String protocol;

  const SessionHistoryModel({
    required this.id,
    required this.serverName,
    required this.flag,
    required this.date,
    required this.duration,
    required this.download,
    required this.upload,
    required this.protocol,
  });

  factory SessionHistoryModel.fromJson(Map<String, dynamic> json) {
    return SessionHistoryModel(
      id: json['id'] as String,
      serverName: json['server_name'] as String,
      flag: json['flag'] as String,
      date: json['date'] as String,
      duration: json['duration'] as String,
      download: json['download'] as String,
      upload: json['upload'] as String,
      protocol: json['protocol'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'server_name': serverName,
      'flag': flag,
      'date': date,
      'duration': duration,
      'download': download,
      'upload': upload,
      'protocol': protocol,
    };
  }

  static const List<SessionHistoryModel> defaultSessions = [
    SessionHistoryModel(
      id: '1',
      serverName: 'USA - New York',
      flag: '🇺🇸',
      date: 'Today, 10:24 AM',
      duration: '01:45:12',
      download: '1.2 GB',
      upload: '245 MB',
      protocol: 'WireGuard',
    ),
    SessionHistoryModel(
      id: '2',
      serverName: 'Germany - Frankfurt',
      flag: '🇩🇪',
      date: 'Yesterday, 4:15 PM',
      duration: '03:12:45',
      download: '4.8 GB',
      upload: '890 MB',
      protocol: 'WireGuard',
    ),
    SessionHistoryModel(
      id: '3',
      serverName: 'Netherlands - Amsterdam',
      flag: '🇳🇱',
      date: 'May 20, 9:02 AM',
      duration: '00:52:18',
      download: '450 MB',
      upload: '85 MB',
      protocol: 'OpenVPN (UDP)',
    ),
    SessionHistoryModel(
      id: '4',
      serverName: 'United Kingdom - London',
      flag: '🇬🇧',
      date: 'May 18, 2:30 PM',
      duration: '08:24:00',
      download: '12.4 GB',
      upload: '2.1 GB',
      protocol: 'WireGuard',
    ),
    SessionHistoryModel(
      id: '5',
      serverName: 'Japan - Tokyo',
      flag: '🇯🇵',
      date: 'May 15, 11:15 PM',
      duration: '02:05:30',
      download: '1.8 GB',
      upload: '310 MB',
      protocol: 'IKEv2',
    ),
  ];
}

class WeeklyUsagePoint {
  final String day;
  final double download;
  final double upload;

  const WeeklyUsagePoint({
    required this.day,
    required this.download,
    required this.upload,
  });

  static const List<WeeklyUsagePoint> defaultUsage = [
    WeeklyUsagePoint(day: 'Mon', download: 4.2, upload: 0.8),
    WeeklyUsagePoint(day: 'Tue', download: 5.8, upload: 1.1),
    WeeklyUsagePoint(day: 'Wed', download: 3.1, upload: 0.6),
    WeeklyUsagePoint(day: 'Thu', download: 7.4, upload: 1.5),
    WeeklyUsagePoint(day: 'Fri', download: 8.9, upload: 2.1),
    WeeklyUsagePoint(day: 'Sat', download: 12.4, upload: 3.2),
    WeeklyUsagePoint(day: 'Sun', download: 6.5, upload: 1.4),
  ];
}

class HourlyPatternPoint {
  final int hour;
  final double speed;

  const HourlyPatternPoint({
    required this.hour,
    required this.speed,
  });

  static const List<HourlyPatternPoint> defaultPattern = [
    HourlyPatternPoint(hour: 0, speed: 12.0),
    HourlyPatternPoint(hour: 2, speed: 8.0),
    HourlyPatternPoint(hour: 4, speed: 5.0),
    HourlyPatternPoint(hour: 6, speed: 15.0),
    HourlyPatternPoint(hour: 8, speed: 45.0),
    HourlyPatternPoint(hour: 10, speed: 68.0),
    HourlyPatternPoint(hour: 12, speed: 55.0),
    HourlyPatternPoint(hour: 14, speed: 72.0),
    HourlyPatternPoint(hour: 16, speed: 89.0),
    HourlyPatternPoint(hour: 18, speed: 94.0),
    HourlyPatternPoint(hour: 20, speed: 78.0),
    HourlyPatternPoint(hour: 22, speed: 40.0),
  ];
}

class TrafficCategory {
  final String name;
  final double percentage;
  final int colorIndex;

  const TrafficCategory({
    required this.name,
    required this.percentage,
    required this.colorIndex,
  });

  static const List<TrafficCategory> defaultCategories = [
    TrafficCategory(name: 'Web Browsing', percentage: 24.0, colorIndex: 0),
    TrafficCategory(name: 'Streaming', percentage: 45.0, colorIndex: 1),
    TrafficCategory(name: 'P2P & Sharing', percentage: 18.0, colorIndex: 2),
    TrafficCategory(name: 'Gaming', percentage: 8.0, colorIndex: 3),
    TrafficCategory(name: 'System Updates', percentage: 5.0, colorIndex: 4),
  ];
}
