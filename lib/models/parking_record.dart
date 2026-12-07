class ParkingRecord {
  const ParkingRecord({
    required this.name,
    required this.phone,
    required this.plate,
    required this.time,
    this.vehicleType = 'Car',
  });

  final String name;
  final String phone;
  final String plate;
  final DateTime time;
  final String vehicleType;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'plate': plate,
    'time': time.toIso8601String(),
    'vehicleType': vehicleType,
  };

  factory ParkingRecord.fromJson(Map<String, dynamic> json) {
    return ParkingRecord(
      name: json['name'] as String,
      phone: json['phone'] as String,
      plate: json['plate'] as String,
      time: DateTime.parse(json['time'] as String),
      vehicleType: (json['vehicleType'] as String?) ?? 'Car',
    );
  }
}
