import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RecentPatientEntry {
  final String id;
  final String organizationId;
  final String name;

  const RecentPatientEntry({
    required this.id,
    required this.organizationId,
    required this.name,
  });

  factory RecentPatientEntry.fromJson(Map<String, dynamic> json) {
    return RecentPatientEntry(
      id: json['id'] as String,
      organizationId: json['organizationId'] as String,
      name: json['name'] as String,
    );
  }

  Map<String, String> toJson() => {
    'id': id,
    'organizationId': organizationId,
    'name': name,
  };
}

class PersonalWorkspaceStorage {
  static String? get _userId =>
      Supabase.instance.client.auth.currentUser?.id;

  static String? get _recentKey {
    final userId = _userId;
    return userId == null ? null : 'recent_patients_$userId';
  }

  static String? get _notesKey {
    final userId = _userId;
    return userId == null ? null : 'personal_notes_$userId';
  }

  static Future<List<RecentPatientEntry>> loadRecentPatients() async {
    final key = _recentKey;
    if (key == null) return [];

    final preferences = await SharedPreferences.getInstance();
    final entries = preferences.getStringList(key) ?? [];
    return entries
        .map((entry) {
          try {
            return RecentPatientEntry.fromJson(
              jsonDecode(entry) as Map<String, dynamic>,
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<RecentPatientEntry>()
        .take(5)
        .toList();
  }

  static Future<void> rememberPatient({
    required String id,
    required String organizationId,
    required String name,
  }) async {
    final key = _recentKey;
    if (key == null) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      final recent = await loadRecentPatients();
      final updated = [
        RecentPatientEntry(id: id, organizationId: organizationId, name: name),
        ...recent.where((patient) => patient.id != id),
      ].take(5).map((patient) => jsonEncode(patient.toJson())).toList();
      await preferences.setStringList(key, updated);
    } catch (_) {
      // Abrir un expediente no debe depender del almacenamiento local.
    }
  }

  static Future<void> clearRecentPatients() async {
    final key = _recentKey;
    if (key == null) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(key);
    } catch (_) {
      // Un fallo local no debe impedir que la sesión se cierre.
    }
  }

  static Future<String> loadNotes() async {
    final key = _notesKey;
    if (key == null) return '';
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(key) ?? '';
  }

  static Future<void> saveNotes(String notes) async {
    final key = _notesKey;
    if (key == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(key, notes);
  }
}