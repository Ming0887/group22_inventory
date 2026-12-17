import 'package:flutter/material.dart';
import '../models/product.dart';
import '../widgets/product_editor_form.dart';

class AddProductScreen extends StatelessWidget {
  final Future<void> Function(Product) onAdd;

  /// Products already stored, passed to the form so a name that is already
  /// taken is refused before the save is attempted.
  final List<Product> existing;
  const AddProductScreen({
    super.key,
    required this.onAdd,
    this.existing = const [],
  });

  @override
  Widget build(BuildContext context) =>
      ProductEditorForm(onSave: onAdd, existing: existing);
}
