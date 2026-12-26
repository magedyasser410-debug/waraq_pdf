import 'package:material_ui/material_ui.dart';

import 'data/repositories/annotation_repository.dart';
import 'data/repositories/document_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/file_management_service.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/home/view_models/home_view_model.dart';
import 'ui/features/home/views/home_shell.dart';

/// Root widget configuring Arabic RTL localization, light/dark themes, and DI.
class WaraqPdfApp extends StatefulWidget {
  const WaraqPdfApp({
    super.key,
    this.homeViewModel,
    this.documentRepository,
    this.annotationRepository,
    this.fileService,
  });

  final HomeViewModel? homeViewModel;
  final DocumentRepository? documentRepository;
  final AnnotationRepository? annotationRepository;
  final FileManagementService? fileService;

  @override
  State<WaraqPdfApp> createState() => _WaraqPdfAppState();
}

class _WaraqPdfAppState extends State<WaraqPdfApp> {
  late final FileManagementService _fileService =
      widget.fileService ?? FileManagementService();
  late final DocumentRepository _documentRepository =
      widget.documentRepository ?? DocumentRepository(fileService: _fileService);
  late final AnnotationRepository _annotationRepository =
      widget.annotationRepository ?? AnnotationRepository();
  late final SettingsRepository _settingsRepository = SettingsRepository();
  late final HomeViewModel _homeViewModel = widget.homeViewModel ??
      HomeViewModel(
        documentRepository: _documentRepository,
        annotationRepository: _annotationRepository,
        settingsRepository: _settingsRepository,
        fileService: _fileService,
      );

  @override
  void initState() {
    super.initState();
    _homeViewModel.initialize();
  }

  @override
  void dispose() {
    if (widget.homeViewModel == null) {
      _homeViewModel.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _homeViewModel,
      builder: (context, _) {
        return MaterialApp(
          title: 'ورق PDF',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _homeViewModel.settings.themeMode,
          home: HomeShell(
            viewModel: _homeViewModel,
            documentRepository: _documentRepository,
            annotationRepository: _annotationRepository,
            fileService: _fileService,
          ),
        );
      },
    );
  }
}
