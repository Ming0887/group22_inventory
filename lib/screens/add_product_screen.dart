import 'package:flutter/material.dart';
import '../models/product.dart';
import '../widgets/product_editor_form.dart';

class AddProductScreen extends StatelessWidget {
  final Future<void> Function(Product) onAdd;
  const AddProductScreen({super.key, required this.onAdd});

  @override
  Widget build(BuildContext context) => ProductEditorForm(onSave: onAdd);
}
