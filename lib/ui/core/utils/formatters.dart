import 'package:intl/intl.dart';

/// Human-friendly Arabic formatting helpers.
abstract final class Formatters {
  static String fileSize(int bytes) {
    if (bytes <= 0) return '0 بايت';
    if (bytes < 1024) return '$bytes بايت';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} ك.ب';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} م.ب';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(2)} ج.ب';
  }

  static String relativeDate(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays == 1) return 'أمس';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} أيام';
    return DateFormat('d/M/yyyy').format(dateTime);
  }
}
