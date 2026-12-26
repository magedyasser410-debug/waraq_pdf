import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Hub tab for local conversion tools (Images -> PDF and Word -> PDF).
class ConverterTab extends StatelessWidget {
  const ConverterTab({
    super.key,
    required this.onOpenImagesToPdf,
    required this.onOpenWordToPdf,
    required this.convertedCount,
  });

  final VoidCallback onOpenImagesToPdf;
  final VoidCallback onOpenWordToPdf;
  final int convertedCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'أدوات التحويل إلى PDF',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'كل التحويلات تتم محلياً داخل جهازك بدون إنترنت وبدون تسجيل دخول.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        _ConverterFeatureCard(
          title: 'تحويل الصور إلى PDF',
          subtitle:
              'اجمع صور المعرض أو صوّر بالكاميرا، رتب الصفحات، دوّر كل صورة، واختر المقاس والهوامش.',
          badge: 'JPG / PNG / كاميرا',
          icon: Icons.collections_rounded,
          accentColor: AppTheme.imageAccent,
          onTap: onOpenImagesToPdf,
        ),
        const SizedBox(height: 14),
        _ConverterFeatureCard(
          title: 'تحويل Word إلى PDF',
          subtitle:
              'حوّل مستندات Word (.docx) مع دعم الخطوط العربية، العناوين، الجداول، القوائم، والصور المدمجة.',
          badge: 'DOCX • عربي RTL',
          icon: Icons.description_rounded,
          accentColor: AppTheme.wordAccent,
          onTap: onOpenWordToPdf,
        ),
        const SizedBox(height: 20),
        Card(
          color: theme.colorScheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الملفات المحوّلة في مكتبتك',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        convertedCount == 0
                            ? 'لم يتم تحويل ملفات بعد — ابدأ بأحد الأدوات بالأعلى.'
                            : 'لديك $convertedCount ملف محفوظ في قسم الملفات.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ConverterFeatureCard extends StatelessWidget {
  const _ConverterFeatureCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 30, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
