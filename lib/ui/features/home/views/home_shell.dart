import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/annotation_repository.dart';
import '../../../../data/repositories/document_repository.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../converter/views/converter_tab.dart';
import '../../converter/views/image_to_pdf_screen.dart';
import '../../converter/views/word_to_pdf_screen.dart';
import '../../reader/views/pdf_reader_screen.dart';
import '../../settings/views/settings_tab.dart';
import '../view_models/home_view_model.dart';
import 'files_tab.dart';

/// Root navigation shell with three tabs: الملفات | التحويل | الإعدادات.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.viewModel,
    required this.documentRepository,
    required this.annotationRepository,
    required this.fileService,
  });

  final HomeViewModel viewModel;
  final DocumentRepository documentRepository;
  final AnnotationRepository annotationRepository;
  final FileManagementService fileService;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  Future<void> _pickAndOpenPdf() async {
    try {
      final record = await widget.viewModel.pickAndImportPdf();
      if (!mounted || record == null) return;
      await _openReader(record);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح الملف: $e')),
      );
    }
  }

  Future<void> _openReader(PdfDocumentRecord record) async {
    final effectiveRecord = widget.viewModel.settings.rememberLastPage
        ? record
        : record.copyWith(lastPage: 1);

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(
          record: effectiveRecord,
          documentRepository: widget.documentRepository,
          annotationRepository: widget.annotationRepository,
          fileService: widget.fileService,
          initialReadingMode: widget.viewModel.settings.defaultReadingMode,
          initialScrollDirection:
              widget.viewModel.settings.defaultScrollDirection,
          onRecordUpdated: (_) => widget.viewModel.refreshLibrary(),
        ),
      ),
    );
    await widget.viewModel.refreshLibrary();
  }

  Future<void> _openImagesToPdf() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageToPdfScreen(
          documentRepository: widget.documentRepository,
          fileService: widget.fileService,
          onPdfReady: _openReader,
        ),
      ),
    );
    await widget.viewModel.refreshLibrary();
  }

  Future<void> _openWordToPdf() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordToPdfScreen(
          documentRepository: widget.documentRepository,
          fileService: widget.fileService,
          onPdfReady: _openReader,
        ),
      ),
    );
    await widget.viewModel.refreshLibrary();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titles = const <String>['ورق PDF', 'التحويل', 'الإعدادات'];

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                if (_currentIndex == 0) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(titles[_currentIndex]),
              ],
            ),
            actions: [
              if (_currentIndex == 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'محلي',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          body: IndexedStack(
            index: _currentIndex,
            children: [
              FilesTab(
                viewModel: widget.viewModel,
                onPickPdf: _pickAndOpenPdf,
                onOpenImagesToPdf: _openImagesToPdf,
                onOpenWordToPdf: _openWordToPdf,
                onOpenDocument: _openReader,
              ),
              ConverterTab(
                onOpenImagesToPdf: _openImagesToPdf,
                onOpenWordToPdf: _openWordToPdf,
                convertedCount: widget.viewModel.convertedCount,
              ),
              SettingsTab(viewModel: widget.viewModel),
            ],
          ),
          floatingActionButton: _currentIndex == 0
              ? FloatingActionButton.extended(
                  onPressed: _pickAndOpenPdf,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'فتح ملف',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              setState(() => _currentIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder_rounded),
                label: 'الملفات',
              ),
              NavigationDestination(
                icon: Icon(Icons.transform_rounded),
                selectedIcon: Icon(Icons.transform_rounded),
                label: 'التحويل',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'الإعدادات',
              ),
            ],
          ),
        );
      },
    );
  }
}
