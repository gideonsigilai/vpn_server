class ClientSettingsModel {
  final bool threatProtection;
  final bool adBlock;
  final bool malwareBlock;
  final bool trackerBlock;

  const ClientSettingsModel({
    this.threatProtection = true,
    this.adBlock = true,
    this.malwareBlock = true,
    this.trackerBlock = true,
  });

  factory ClientSettingsModel.fromJson(Map<String, dynamic> json) {
    return ClientSettingsModel(
      threatProtection: json['threat_protection'] as bool? ?? true,
      adBlock: json['ad_block'] as bool? ?? true,
      malwareBlock: json['malware_block'] as bool? ?? true,
      trackerBlock: json['tracker_block'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'threat_protection': threatProtection,
      'ad_block': adBlock,
      'malware_block': malwareBlock,
      'tracker_block': trackerBlock,
    };
  }
}
