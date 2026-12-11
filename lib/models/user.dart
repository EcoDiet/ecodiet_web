import 'package:flutter/material.dart';

/// Modèle représentant un utilisateur
class User {
  final String? userId;
  final String email;
  final String? nom;
  final String? prenom;

  User({
    this.userId,
    required this.email,
    this.nom,
    this.prenom,
  });
}

/// Modèle représentant un dossier utilisateur
class UserFolder {
  final int? folderId;
  final String userId;
  final String label;
  final Color color;
  final DateTime? createdAt;
  int recipeCount;

  UserFolder({
    this.folderId,
    required this.userId,
    required this.label,
    required this.color,
    this.createdAt,
    this.recipeCount = 0,
  });

  factory UserFolder.fromMap(Map<String, dynamic> map) {
    return UserFolder(
      folderId: map['folder_id'] as int?,
      userId: map['user_id'].toString(),
      label: map['label'] as String,
      color: Color(map['color'] as int),
      createdAt: map['created_at'] != null 
          ? DateTime.parse(map['created_at'] as String) 
          : null,
      recipeCount: map['recipe_count'] as int? ?? 0,
    );
  }
}

/// Préférences alimentaires du profil (table `utilisateurs`), en codes de
/// l'inscription : régime (`vegetarian`…) et allergies (`gluten`, `nuts`…).
class UserPreferences {
  /// Régime, ou `null` sans contrainte.
  final String? regime;
  final Set<String> allergies;

  const UserPreferences({this.regime, this.allergies = const {}});

  bool get isEmpty => regime == null && allergies.isEmpty;
}
