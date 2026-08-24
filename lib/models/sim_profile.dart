class SimProfile {
  final int id;
  final String carrierName;
  final String label;

  const SimProfile({
    required this.id,
    required this.carrierName,
    required this.label,
  });

  @override
  bool operator ==(Object other) => other is SimProfile && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
