class AddAdopter {
  final String adopterId;
  final String name;
  final String location;
  final bool isActive;

  AddAdopter({
    required this.adopterId,
    required this.name,
    required this.location,
    required this.isActive,
  });

  factory AddAdopter.fromJson(Map<String, dynamic> json) {
    return AddAdopter(
      adopterId: (json['user_id'] ?? json['adopter_id'] ?? '').toString(),
      name: json['name'] as String? ?? '',
      location: json['location'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': adopterId, // 🚀 Fixed: Changed from 'adopter_id' to 'user_id'
      'name': name,
      'location': location,
      'is_active': isActive,
    };
  }
}