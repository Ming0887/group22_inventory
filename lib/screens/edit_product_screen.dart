import 'package:flutter/material.dart';
import '../models/product.dart';
import '../widgets/product_editor_form.dart';

class EditProductScreen extends StatelessWidget {
  final Product product;
  final Future<void> Function(Product) onSave;

  /// Products already stored, passed to the form so renaming onto a name that
  /// is already taken is refused. The edited product never clashes with itself.
  final List<Product> existing;
  const EditProductScreen({
    super.key,
    required this.product,
    required this.onSave,
    this.existing = const [],
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit product')),
    body: SafeArea(
      child: ProductEditorForm(
        initial: product,
        onSave: onSave,
        closeAfterSave: true,
        existing: existing,
      ),
    ),
  );
}
