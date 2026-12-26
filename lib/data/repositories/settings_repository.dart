import '../../domain/models/app_settings.dart';
import '../services/local_storage_service.dart';

/// Repository managing local user preferences.
class SettingsRepository {
  SettingsRepository({LocalStorageService? storageService})
      : _storageService = storageService ?? const LocalStorageService();

  final LocalStorageService _storageService;
  AppSettings? _cached;

  Future<AppSettings> loadSettings() async {
    if (_cached != null) return _cached!;
    try {
      final json = await _storageService.readSettingsJson();
      _cached = json == null ? const AppSettings() : AppSettings.fromJson(json);
    } catch (_) {
      _cached = const AppSettings();
    }
    return _cached!;
  }

  Future<AppSettings> saveSettings(AppSettings settings) async {
    _cached = settings;
    await _storageService.writeSettingsJson(settings.toJson());
    return settings;
  }
}
