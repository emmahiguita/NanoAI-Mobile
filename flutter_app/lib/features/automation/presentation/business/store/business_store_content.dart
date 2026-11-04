import 'package:flutter/material.dart';
import '../../../engine/business/business_product.dart';
import 'business_store_category_filters.dart';
import 'business_store_empty_state.dart';
import 'business_store_product_grid.dart';
import 'business_store_product_detail_sheet.dart';
import 'business_store_product_list_row.dart';
import 'business_store_projects.dart';
import 'business_store_samples.dart';
import 'business_store_search.dart';
import 'business_store_showcase.dart';
import 'business_store_toolbar.dart';

part 'business_store_queries.part.dart';

/// Separa la vitrina editorial del inventario que puede editarse o compartirse.
class BusinessStoreContent extends StatefulWidget {
  const BusinessStoreContent({
    super.key,
    required this.products,
    required this.onAddProduct,
    required this.onEditProduct,
    required this.onShareProduct,
    this.isPicker = false,
  });

  final List<BusinessProduct> products;
  final VoidCallback onAddProduct;
  final ValueChanged<BusinessProduct> onEditProduct, onShareProduct;
  final bool isPicker;

  /// Los filtros viven en la tienda y se pueden restablecer sin tocar el inventario.
  @override
  State<BusinessStoreContent> createState() => _BusinessStoreContentState();
}

class _BusinessStoreContentState extends State<BusinessStoreContent> {
  String _query = '', _selectedCategory = '', _sortBy = 'name';
  bool _isGridView = false;
  late bool _catalogSelected = widget.products.isNotEmpty;

  /// Lleva al catálogo después de añadir una ficha desde la vitrina.
  @override
  void didUpdateWidget(covariant BusinessStoreContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.products.length > oldWidget.products.length) {
      _catalogSelected = true;
      _query = '';
      _selectedCategory = '';
    }
  }

  /// La ficha devuelve la acción; su ruta se cierra una sola vez.
  void _showDetail(BusinessProduct product) =>
      BusinessStoreProductDetailSheet.show(
        context,
        product: product,
        onEdit: widget.onEditProduct,
        onShare: widget.onShareProduct,
      );

  /// Conserva la búsqueda al cambiar de área y elimina el filtro anterior.
  void _selectCatalog(bool selected) => setState(() {
    _catalogSelected = selected;
    _selectedCategory = '';
  });

  /// Presenta una sola lista desplazable para no cruzar cabecera, filtros y fichas.
  @override
  Widget build(BuildContext context) {
    final catalog = widget.isPicker || _catalogSelected;
    final categories = catalog
        ? _categories
        : [for (final kind in StoreSampleKind.values) kind.label];
    final category = categories.contains(_selectedCategory)
        ? _selectedCategory
        : '';
    final products = catalog
        ? _filteredProducts(category)
        : <BusinessProduct>[];
    final samples = catalog
        ? <StoreSample>[]
        : BusinessStoreShowcase.matches(_query, category);
    final showProjects =
        !catalog &&
        (category.isEmpty || category == StoreSampleKind.project.label) &&
        BusinessStoreProjects.hasMatches(_query);
    final filtering = _query.trim().isNotEmpty || category.isNotEmpty;
    final empty = catalog ? products.isEmpty : samples.isEmpty && !showProjects;
    final theme = Theme.of(context);

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (!widget.isPicker)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: const Text('Vitrina'),
                    selected: !catalog,
                    onSelected: (_) => _selectCatalog(false),
                  ),
                  ChoiceChip(
                    label: const Text('Mi catálogo'),
                    selected: catalog,
                    onSelected: (_) => _selectCatalog(true),
                  ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: BusinessStoreToolbar(
            query: _query,
            sortBy: _sortBy,
            isGridView: _isGridView,
            showCatalogControls: catalog && widget.products.isNotEmpty,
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
        if (samples.isNotEmpty)
          SliverToBoxAdapter(child: BusinessStoreShowcase(samples: samples)),
        if (showProjects)
          SliverToBoxAdapter(child: BusinessStoreProjects(query: _query)),
        if (catalog && products.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Text(
                '${products.length} ${products.length == 1 ? 'ficha' : 'fichas'}',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        if (empty)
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
        else if (catalog && _isGridView)
          BusinessStoreProductGrid(
            products: products,
            onTap: _showDetail,
            onEdit: widget.onEditProduct,
            onShare: widget.onShareProduct,
          )
        else if (catalog)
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
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}
