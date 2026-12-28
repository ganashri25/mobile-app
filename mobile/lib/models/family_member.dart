class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    required this.relationship,
  });

  final int id;
  final String name;
  final String relationship;

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: json['id'] as int,
      name: json['name'] as String,
      relationship: json['relationship'] as String,
    );
  }
}
