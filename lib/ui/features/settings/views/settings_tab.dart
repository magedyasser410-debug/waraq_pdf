import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/reading_mode.dart';
import '../../home/view_models/home_view_model.dart';

/// Settings tab for app theme, default reading preferences, and local storage cleanup.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.viewModel});

  final HomeViewModel viewModel;

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onConfirm();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تنفيذ الإجراء بنجاح')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = viewModel.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'المظهر',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_rounded),
                  label: Text('النظام'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_rounded),
                  label: Text('فاتح'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_rounded),
                  label: Text('داكن'),
                ),
              ],
              selected: <ThemeMode>{settings.themeMode},
              onSelectionChanged: (sel) =>
                  viewModel.updateThemeMode(sel.first),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'إعدادات القراءة الافتراضية',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'وضع الإضاءة عند فتح الملفات',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ReadingMode.values.map((mode) {
                    return ChoiceChip(
                      label: Text(mode.labelAr),
                      selected: settings.defaultReadingMode == mode,
                      onSelected: (_) =>
                          viewModel.updateDefaultReadingMode(mode),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  'اتجاه التمرير الافتراضي',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<Axis>(
                  segments: const [
                    ButtonSegment(
                      value: Axis.vertical,
                      icon: Icon(Icons.swap_vert_rounded),
                      label: Text('عمودي'),
                    ),
                    ButtonSegment(
                      value: Axis.horizontal,
                      icon: Icon(Icons.swap_horiz_rounded),
                      label: Text('أفقي'),
                    ),
                  ],
                  selected: <Axis>{settings.defaultScrollDirection},
                  onSelectionChanged: (sel) =>
                      viewModel.updateDefaultScrollDirection(sel.first),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تذكّر آخر صفحة مفتوحة'),
                  value: settings.rememberLastPage,
                  onChanged: viewModel.updateRememberLastPage,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'البيانات والخصوصية',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.folder_copy_outlined),
                title: const Text('الملفات المحفوظة في القائمة'),
                trailing: Text(
                  '${viewModel.documents.length}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: const Text('ملفات بها تعليقات ورسومات'),
                trailing: Text(
                  '${viewModel.annotatedDocsCount}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.history_rounded,
                  color: theme.colorScheme.error,
                ),
                title: const Text('مسح سجل الملفات الأخيرة'),
                onTap: () => _confirmAction(
                  context,
                  title: 'مسح السجل',
                  message:
                      'هل تريد إزالة جميع العناصر من قائمة الملفات الأخيرة؟ لن يؤثر ذلك على الملفات الأصلية في جهازك.',
                  confirmLabel: 'مسح',
                  onConfirm: viewModel.clearHistory,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.layers_clear_rounded,
                  color: theme.colorScheme.error,
                ),
                title: const Text('مسح جميع الملاحظات والرسومات'),
                onTap: () => _confirmAction(
                  context,
                  title: 'مسح التعديلات',
                  message:
                      'هل تريد حذف جميع الملاحظات والرسومات المحفوظة محلياً؟ لا يمكن التراجع عن ذلك.',
                  confirmLabel: 'حذف',
                  onConfirm: viewModel.clearAllAnnotations,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Card(
          color: theme.colorScheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'ورق PDF',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    const Text('الإصدار 1.0.0'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'تطبيق محلي بالكامل لفتح وتعديل ملفات PDF وتحويل الصور وملفات Word (.docx) إلى PDF بدون إنترنت وبدون تسجيل دخول.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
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
