import 'package:flutter/material.dart';

import 'whatsapp.dart';

class ContactModel {
  final String id;
  String name;
  String phone;
  bool favorite;
  bool saved;
  final Color avatarColor;

  ContactModel({
    required this.id,
    required this.name,
    required this.phone,
    this.favorite = false,
    this.saved = true,
    required this.avatarColor,
  });

  bool? hasWhatsApp(bool detectionEnabled) =>
      whatsAppAvailabilityFor(phone, detectionEnabled: detectionEnabled);

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'favorite': favorite ? 1 : 0,
        'saved': saved ? 1 : 0,
        'avatar_color': avatarColor.toARGB32(),
      };

  factory ContactModel.fromMap(Map<String, dynamic> map) => ContactModel(
        id: map['id'] as String,
        name: map['name'] as String? ?? '',
        phone: map['phone'] as String? ?? '',
        favorite: ((map['favorite'] as int?) ?? 0) == 1,
        saved: ((map['saved'] as int?) ?? 1) == 1,
        avatarColor: Color(map['avatar_color'] as int? ?? 0xFF16305C),
      );
}
