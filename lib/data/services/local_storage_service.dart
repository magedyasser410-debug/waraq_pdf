import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Stateless wrapper around [SharedPreferences] for local app persistence.
class LocalStorageService {
  const LocalStorageService();

  static const String _documentsKey = 'waraq_pdf_documents_v1';
  static const String _settingsKey = 'waraq_pdf_settings_v1';

  Future<String?> readDocumentsJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_documentsKey);
  }

  Future<void> writeDocumentsJson(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_documentsKey, json);
  }

  Future<Map<String, dynamic>?> readSettingsJson() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  Future<void> writeSettingsJson(Map<String, dynamic> json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(json));
  }
}
