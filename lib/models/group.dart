class GroupMemberModel {
  final String id;
  String name;
  String phone;
  bool saved;

  GroupMemberModel({
    required this.id,
    required this.name,
    required this.phone,
    this.saved = true,
  });

  Map<String, dynamic> toMap(String groupId) => {
        'id': id,
        'group_id': groupId,
        'name': name,
        'phone': phone,
        'saved': saved ? 1 : 0,
      };

  factory GroupMemberModel.fromMap(Map<String, dynamic> map) =>
      GroupMemberModel(
        id: map['id'] as String,
        name: map['name'] as String? ?? '',
        phone: map['phone'] as String? ?? '',
        saved: ((map['saved'] as int?) ?? 1) == 1,
      );
}

class GroupModel {
  final String id;
  String name;
  String description;
  final DateTime createdAt;
  DateTime updatedAt;
  List<GroupMemberModel> members;

  GroupModel({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    List<GroupMemberModel>? members,
  }) : members = members ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory GroupModel.fromMap(Map<String, dynamic> map) => GroupModel(
        id: map['id'] as String,
        name: map['name'] as String? ?? '',
        description: map['description'] as String? ?? '',
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int? ?? 0),
        updatedAt:
            DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int? ?? 0),
      );
}
