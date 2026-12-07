// business_library_section_tabs.dart
//
// QUÉ HACE:
// Cápsula flotante de cristal para alternar entre "Archivos" y "Tienda".
//
// CÓMO FUNCIONA:
// - Replica la píldora flotante del hub MCP con GlassSurface centrada.
// - "Archivos" resalta en azul Nano (#3B82F6) y "Tienda" en ámbar (#F59E0B),
//   con conteo numérico limpio y sin bordes rígidos de formulario.
//
// POR QUÉ:
// Unifica la navegación superior con la estética flotante de Nano y MCP.

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

enum BusinessLibrarySection { documents, store }

class BusinessLibrarySectionTabs extends StatelessWidget {
  final BusinessLibrarySection currentSection;
  final int documentsCount;
  final int productsCount;
  final ValueChanged<BusinessLibrarySection> onSectionChanged;

  const BusinessLibrarySectionTabs({
    super.key,
    required this.currentSection,
    required this.documentsCount,
    required this.productsCount,
    required this.onSectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: GlassSurface(
        margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
        padding: const EdgeInsets.all(2.5),
        radius: 22,
        borderWidth: 0,
        depth: 0,
        interactive: false,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            _SectionPillTab(
              label: 'Archivos',
              count: documentsCount,
              accentColor: NanoThemeExtension.of(context).colors.accent,
              isSelected: currentSection == BusinessLibrarySection.documents,
              onTap: () => onSectionChanged(BusinessLibrarySection.documents),
            ),
            _SectionPillTab(
              label: 'Tienda',
              count: productsCount,
              accentColor: const Color(0xFFF59E0B),
              isSelected: currentSection == BusinessLibrarySection.store,
              onTap: () => onSectionChanged(BusinessLibrarySection.store),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionPillTab extends StatelessWidget {
  final String label;
  final int count;
  final Color accentColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _SectionPillTab({
    required this.label,
    required this.count,
    required this.accentColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: isSelected
                ? Border.all(
                    color: accentColor.withValues(alpha: 0.45),
                    width: 0.9,
                  )
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? accentColor.withValues(alpha: 0.34)
                      : scheme.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
