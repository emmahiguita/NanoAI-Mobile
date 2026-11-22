import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_document_samples.dart';
import '../../engine/business/business_facts.dart';
import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/catalog_pdf_generator.dart';
import '../../engine/business/proposals/pdf_product_extractor.dart';
import '../../engine/business/proposals/pdf_text_extraction_service.dart';
import '../widgets/dialogs/product_dialog.dart';
import 'business_document_actions.dart';
import 'business_document_preview_viewer.dart';
import 'business_folder_actions.dart';
import 'business_library_section_tabs.dart';
import 'store/business_store_product_actions.dart';
import '../widgets/conversation_pdf_viewer.dart';
import 'business_document_library_view.dart';
import 'proposals/pdf_product_review_dialog.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

part 'business_document_library_dialog_view.part.dart';
part 'business_document_library_dialog_actions.part.dart';
part 'business_document_library_product_actions.part.dart';

/// Comparte el catálogo y la biblioteca para mantener un único estado de
/// inventario, documentos y selección al cambiar de sección.
final class BusinessDocumentLibraryDialog extends ConsumerStatefulWidget {
  final BusinessFacts facts;
  final BusinessLibrarySection initialSection;
  final bool documentsOnly;
  final ValueChanged<List<BusinessDocument>>? onSendToChat;
  final ValueChanged<BusinessProduct>? onSendProductToChat;

  const BusinessDocumentLibraryDialog({
    super.key,
    required this.facts,
    this.initialSection = BusinessLibrarySection.documents,
    this.documentsOnly = false,
    this.onSendToChat,
    this.onSendProductToChat,
  });

  /// Abre una página cuando se puede acceder a la Tienda, incluso si el acceso
  /// empieza por Biblioteca. Un selector exclusivo de archivos sigue siendo modal.
  static Future<void> show(
    BuildContext context,
    BusinessFacts facts, {
    BusinessLibrarySection initialSection = BusinessLibrarySection.documents,
    bool documentsOnly = false,
    ValueChanged<List<BusinessDocument>>? onSendToChat,
    ValueChanged<BusinessProduct>? onSendProductToChat,
  }) async {
    final router =
        (!documentsOnly && onSendToChat == null && onSendProductToChat == null)
        ? GoRouter.maybeOf(context)
        : null;
    if (router != null) {
      router.go('/store?section=${initialSection.name}');
      return;
    }
    final library = BusinessDocumentLibraryDialog(
      facts: facts,
      initialSection: documentsOnly ? BusinessLibrarySection.documents : initialSection,
      documentsOnly: documentsOnly,
      onSendToChat: onSendToChat,
      onSendProductToChat: onSendProductToChat,
    );
    if (documentsOnly) {
      await showNanoGlassWindow<void>(
        context: context,
        chrome: NanoWindowChrome.contentOwned,
        constraints: const BoxConstraints(maxWidth: 580),
        builder: (context) => SizedBox(
          height: math.min(720.0, MediaQuery.sizeOf(context).height * .88),
          child: library,
        ),
      );
      return;
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    await navigator.push<void>(
      MaterialPageRoute(builder: (_) => themes.wrap(library)),
    );
  }

  @override
  ConsumerState<BusinessDocumentLibraryDialog> createState() =>
      _BusinessDocumentLibraryDialogState();
}

final class _BusinessDocumentLibraryDialogState
    extends ConsumerState<BusinessDocumentLibraryDialog> {
  final _library = const BusinessDocumentLibrary();
  static const _pdfText = PdfTextExtractionService();
  static const _pdfProducts = PdfProductExtractor();
  late BusinessFacts _facts;
  late String _storageBusiness;
  BusinessLibrarySection _section = BusinessLibrarySection.documents;
  String _category = BusinessDocumentLibrary.allCategory,
      _sortBy = 'date',
      _query = '';
  String _fileType = 'all';
  List<BusinessFolderInfo> _folders = const [];
  List<BusinessDocument> _documents = const [];
  List<BusinessDocument> _allDocuments = const [];
  final Set<String> _selectedPaths = {};
  bool _isSelectionMode = false, _isGridView = false, _busy = false;
  String? _loadError;
  int _loadRevision = 0;

  String get _business => _facts.businessName.trim().isEmpty
      ? defaultBusinessFacts.businessName
      : _facts.businessName.trim();
  int get _totalSize => _allDocuments.fold<int>(0, (sum, d) => sum + d.sizeBytes);

  List<BusinessDocument> get _visibleDocuments {
    final q = _query.toLowerCase().trim();
    final list = _documents.where((d) {
      final mQ = q.isEmpty || d.name.toLowerCase().contains(q) || d.category.toLowerCase().contains(q);
      final mT = switch (_fileType) {
        'pdf' => d.isPdf,
        'sheet' => d.isSheet,
        'image' => d.isImage,
        'video' => d.isVideo,
        _ => true,
      };
      return mQ && mT;
    }).toList();
    switch (_sortBy) {
      case 'name':
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case 'size':
        list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
      default:
        list.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    _facts = widget.facts;
    _section = widget.initialSection;
    _storageBusiness = _business;
    _refresh();
  }

  Future<void> _refresh() async {
    final rev = ++_loadRevision;
    try {
      if (_facts.isEmpty) {
        await ref.read(businessFactsNotifierProvider.notifier).ready;
        if (!mounted || rev != _loadRevision) return;
        _facts = ref.read(businessFactsNotifierProvider);
      }
      final storageBusiness = await _library.resolveStorageBusiness(_business);
      await BusinessDocumentSamples.seedIfEmpty(_library, storageBusiness);
      final f = await _library.listFolders(storageBusiness);
      final d = await _library.list(storageBusiness, _category);
      final all = _category == BusinessDocumentLibrary.allCategory
          ? d
          : await _library.list(storageBusiness, BusinessDocumentLibrary.allCategory);
      if (!mounted || rev != _loadRevision) return;
      setState(() {
        _storageBusiness = storageBusiness;
        _folders = f;
        _documents = d;
        _allDocuments = all;
        _loadError = null;
      });
    } catch (e, stackTrace) {
      debugPrint('BusinessDocumentLibrary: no se pudo cargar: $e');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted && rev == _loadRevision) {
        setState(() => _loadError = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<BusinessFacts>(businessFactsNotifierProvider, (previous, next) {
      final businessChanged = previous?.businessName != next.businessName;
      if (!mounted) return;
      setState(() => _facts = next);
      if (businessChanged) _refresh();
    });
    return _buildLibrary(context);
  }
}
