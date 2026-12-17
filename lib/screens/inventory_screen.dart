import 'package:flutter/material.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../widgets/design_widgets.dart';
import 'product_detail_screen.dart';
import 'edit_product_screen.dart';
import '../widgets/product_editor_form.dart';

class InventoryScreen extends StatefulWidget {
  final List<Product> products;
  final Future<void> Function(Product) onAdd;
  final Future<void> Function(Product) onEdit;
  final Future<void> Function(Product) onDelete;
  final VoidCallback onNearby;

  const InventoryScreen({
    super.key,
    required this.products,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onNearby,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final searchController = TextEditingController();
  String category = 'All';
  String sort = 'Name';
  final categories = ['All', 'Food', 'Dairy', 'Drinks', 'Others'];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _edit(Product p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProductScreen(
          product: p,
          onSave: widget.onEdit,
          existing: widget.products,
        ),
      ),
    );
  }

  Future<void> _delete(Product p) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('Remove ${p.name} from your inventory?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    try {
      await widget.onDelete(p);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Product deleted')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unable to delete: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = searchController.text.trim().toLowerCase();
    final matching = widget.products
        .where(
          (p) =>
              (p.name.toLowerCase().contains(query) ||
                  p.category.toLowerCase().contains(query) ||
                  p.sku.toLowerCase().contains(query)) &&
              (category == 'All' || category == p.category),
        )
        .toList();
    matching.sort((a, b) {
      if (sort == 'Expiry') return a.expiryDate.compareTo(b.expiryDate);
      if (sort == 'Quantity') return a.quantity.compareTo(b.quantity);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              const PageIntro(
                eyebrow: 'YOUR STOCK LIBRARY',
                title: 'Inventory',
                subtitle: 'Find everything in your store in seconds.',
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const ToneIcon(
                      icon: Icons.inventory_2_rounded,
                      color: AppColors.primary,
                      size: 48,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.products.length} products',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: AppColors.ink,
                            ),
                          ),
                          const Text(
                            'Stored offline on this device',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Nearby restock stores',
                      onPressed: widget.onNearby,
                      icon: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search name, SKU, or category',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: categories.map((c) {
                    final selected = category == c;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: selected,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppColors.grey,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        selectedColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        onSelected: (_) => setState(() => category = c),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 23),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${matching.length} items found',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Sort inventory',
                    onSelected: (value) => setState(() => sort = value),
                    itemBuilder: (_) => ['Name', 'Expiry', 'Quantity']
                        .map((s) => PopupMenuItem(value: s, child: Text(s)))
                        .toList(),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.swap_vert_rounded,
                          size: 17,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Sort: $sort',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (matching.isEmpty)
                const Panel(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 45,
                          color: AppColors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No matching products',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Try another keyword or category.',
                          style: TextStyle(color: AppColors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ...matching.map(
                (p) => ProductTile(
                  product: p,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductDetailScreen(
                        product: p,
                        onEdit: () {
                          Navigator.pop(context);
                          _edit(p);
                        },
                      ),
                    ),
                  ),
                  onEdit: () => _edit(p),
                  onDelete: () => _delete(p),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                // Main Add tab is the canonical image-enabled form.
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('New product')),
                      body: SafeArea(
                        child: ProductEditorForm(
                          onSave: widget.onAdd,
                          closeAfterSave: true,
                          existing: widget.products,
                        ),
                      ),
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add new product'),
            ),
          ),
        ),
      ],
    );
  }
}
