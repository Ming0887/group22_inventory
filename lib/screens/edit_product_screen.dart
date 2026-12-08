import 'package:flutter/material.dart';
import '../models/product.dart';
import '../widgets/product_editor_form.dart';

class EditProductScreen extends StatelessWidget {
  final Product product;
  final Future<void> Function(Product) onSave;
  const EditProductScreen({
    super.key,
    required this.product,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit product')),
    body: SafeArea(
      child: ProductEditorForm(
        initial: product,
        onSave: onSave,
        closeAfterSave: true,
      ),
    ),
  );
}
