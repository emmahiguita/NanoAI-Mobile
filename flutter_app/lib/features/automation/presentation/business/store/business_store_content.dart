import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../../engine/business/business_product.dart';
import 'business_store_catalog_summary.dart';
import 'business_store_category_filters.dart';
import 'business_store_empty_state.dart';
import 'business_store_product_detail_sheet.dart';
import 'business_store_product_grid.dart';
import 'business_store_product_list_row.dart';
import 'business_store_search.dart';
import 'business_store_toolbar.dart';

part 'business_store_queries.part.dart';

/// Catálogo real de Nano Tienda: búsqueda, orden, filtros, edición y envío.
/// Elimina vitrinas editoriales ficticias para que el conteo y cada ficha
/// correspondan al 100% con el inventario real del usuario.
class BusinessStoreContent extends StatefulWidget {
  const BusinessStoreContent({
    super.key,
    required this.products,
    required this.onAddProduct,
    required this.onEditProduct,
    required this.onShareProduct,
    required this.onDeleteProduct,
  });

  final List<BusinessProduct> products;
  final VoidCallback onAddProduct;
  final ValueChanged<BusinessProduct> onEditProduct, onShareProduct, onDeleteProduct;

  @override
  State<BusinessStoreContent> createState() => _BusinessStoreContentState();
}

class _BusinessStoreContentState extends State<BusinessStoreContent> {
  String _query = '', _selectedCategory = '', _sortBy = 'name';
  bool _isGridView = true;
  bool _detailOpen = false;

  /// Una pulsación doble no debe apilar dos fichas sobre el catálogo.
  Future<void> _showDetail(BusinessProduct product) async {
    if (_detailOpen) return;
    _detailOpen = true;
    try {
      await BusinessStoreProductDetailSheet.show(
        context,
        product: product,
        onEdit: widget.onEditProduct,
        onShare: widget.onShareProduct,
        onDelete: widget.onDeleteProduct,
      );
    } finally {
      _detailOpen = false;
    }
  }

  /// La página contenedora administra el área segura. El catálogo añade solo
  /// espacio entre el último producto y el borde del contenido.
  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final category = categories.contains(_selectedCategory)
        ? _selectedCategory
        : '';
    final products = _filteredProducts(category);
    final filtering = _query.trim().isNotEmpty || category.isNotEmpty;

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: BusinessStoreToolbar(
            query: _query,
            sortBy: _sortBy,
            isGridView: _isGridView,
            showCatalogControls: widget.products.isNotEmpty,
            onQueryChanged: (q) => setState(() => _query = q),
            onSortChanged: (s) => setState(() => _sortBy = s),
            onToggleView: () => setState(() => _isGridView = !_isGridView),
          ),
        ),
        if (categories.length > 1)
          SliverToBoxAdapter(
            child: BusinessStoreCategoryFilters(
              categories: categories,
              selectedCategory: category,
              onCategorySelected: (value) =>
                  setState(() => _selectedCategory = value),
            ),
          ),
        if (products.isNotEmpty)
          SliverToBoxAdapter(
            child: BusinessStoreCatalogSummary(
              count: products.length,
              isFiltered: filtering,
            ),
          ),
        if (products.isEmpty)
          SliverToBoxAdapter(
            child: BusinessStoreEmptyState(
              isSearchOrFilter: filtering,
              onAction: filtering
                  ? () => setState(() {
                      _query = '';
                      _selectedCategory = '';
                    })
                  : widget.onAddProduct,
            ),
          )
        else if (_isGridView)
          BusinessStoreProductGrid(
            products: products,
            onTap: _showDetail,
            onEdit: widget.onEditProduct,
            onShare: widget.onShareProduct,
            onDelete: widget.onDeleteProduct,
          )
        else
          SliverList.separated(
            itemCount: products.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (_, index) => BusinessStoreProductListRow(
              key: ValueKey(products[index].id),
              product: products[index],
              onTap: _showDetail,
              onEdit: widget.onEditProduct,
              onShare: widget.onShareProduct,
              onDelete: widget.onDeleteProduct,
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: MediaQuery.orientationOf(context) == Orientation.landscape
                ? kNanoBarScrollReserveLandscape
                : kNanoBarScrollReserve,
          ),
        ),
      ],
    );
  }
}
