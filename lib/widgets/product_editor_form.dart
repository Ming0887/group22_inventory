import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';
import 'design_widgets.dart';

/// Shared form used by both Add Product tab and Edit Product page.
/// ImagePicker opens the REAL device camera or gallery; after save,
/// the ViewModel copies the selected file into permanent app storage.
class ProductEditorForm extends StatefulWidget {
  final Product? initial;
  final Future<void> Function(Product product) onSave;
  final bool closeAfterSave;

  /// Every product already in the inventory. Used to refuse a name that is
  /// already taken before the save is attempted, so the user sees the clash
  /// while the form is still open instead of losing the input to an error.
  final List<Product> existing;

  const ProductEditorForm({
    super.key,
    this.initial,
    required this.onSave,
    this.closeAfterSave = false,
    this.existing = const [],
  });

  @override
  State<ProductEditorForm> createState() => _ProductEditorFormState();
}

class _ProductEditorFormState extends State<ProductEditorForm> {
  final _key = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _name;
  late final TextEditingController _sku;
  late final TextEditingController _quantity;
  late final TextEditingController _minStock;
  late final TextEditingController _notes;
  late String _category;
  late String _photo;
  DateTime? _expiry;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _name = TextEditingController(text: p?.name ?? '');
    _sku = TextEditingController(text: p?.sku ?? '');
    _quantity = TextEditingController(text: p?.quantity.toString() ?? '');
    _minStock = TextEditingController(text: p?.minStock.toString() ?? '');
    _notes = TextEditingController(text: p?.notes ?? '');
    _category = p?.category ?? 'Food';
    _expiry = p?.expiryDate;
    _photo = p?.imagePath ?? '';
    _recoverLostImage();
  }

  Future<void> _recoverLostImage() async {
    try {
      final result = await _picker.retrieveLostData();
      if (!mounted || result.isEmpty) return;
      final file = result.files?.isNotEmpty == true
          ? result.files!.first
          : null;
      if (file != null) setState(() => _photo = file.path);
    } catch (_) {
      // No pending Android image picker result; the form is still usable.
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _sku.dispose();
    _quantity.dispose();
    _minStock.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _reset() {
    _name.clear();
    _sku.clear();
    _quantity.clear();
    _minStock.clear();
    _notes.clear();
    setState(() {
      _category = 'Food';
      _expiry = null;
      _photo = '';
    });
  }

  static const Set<String> _allowedImageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (!mounted || image == null) return;
      // The picker can hand back HEIC or other formats that neither the image
      // widget nor the upload path handles, so reject them before saving.
      final extension = image.path.split('.').last.toLowerCase();
      if (!_allowedImageExtensions.contains(extension)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Only JPG, PNG or WebP images are supported'),
          ),
        );
        return;
      }
      final bytes = await File(image.path).length();
      if (bytes > 10 * 1024 * 1024) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Image must be smaller than 10 MB')),
          );
        return;
      }
      setState(() => _photo = image.path);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open camera/gallery: $e')),
        );
    }
  }

  Future<void> _choosePhoto() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 5, 15, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Add product photo',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Take a photo'),
                subtitle: const Text('Open device camera'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Choose from gallery'),
                subtitle: const Text('Select an existing picture'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.gallery);
                },
              ),
              if (_photo.isNotEmpty)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.red,
                  ),
                  title: const Text('Remove current photo'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() => _photo = '');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (result != null && mounted) setState(() => _expiry = result);
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_key.currentState!.validate()) return;
    // One row per name: a clash is reported while the form is still open, so
    // the user can rename or edit the existing product instead. Editing a
    // product never clashes with itself.
    final nameKey = productNameKey(_name.text);
    final clash = widget.existing.any(
      (product) =>
          product.id != widget.initial?.id && product.nameKey == nameKey,
    );
    if (clash) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_name.text.trim()} already exists in your inventory'),
        ),
      );
      return;
    }
    if (_expiry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an expiration date')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        Product(
          id: widget.initial?.id,
          name: _name.text.trim(),
          sku: _sku.text.trim(),
          category: _category,
          quantity: int.parse(_quantity.text),
          minStock: int.parse(_minStock.text),
          expiryDate: _expiry!,
          imagePath: _photo,
          notes: _notes.text.trim(),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.initial == null
                ? 'Product saved on this device'
                : 'Product updated successfully',
          ),
        ),
      );
      if (widget.closeAfterSave) {
        Navigator.pop(context);
      } else {
        _reset();
      }
    } on DuplicateProductNameException catch (e) {
      // The ViewModel or the database refused the name; show the rule itself
      // rather than a generic storage failure.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save product: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _key,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          PageIntro(
            eyebrow: widget.initial == null
                ? 'SMART DATA SUBMISSION'
                : 'UPDATE YOUR CATALOG',
            title: widget.initial == null ? 'Add a product' : 'Edit product',
            subtitle:
                'Capture a photo, fill in the details, then save securely on this device.',
          ),
          const SizedBox(height: 20),
          InkWell(
            onTap: _saving ? null : _choosePhoto,
            borderRadius: BorderRadius.circular(23),
            child: Container(
              height: 184,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE2F5E9), Color(0xFFF7F7E7)],
                ),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: const Color(0xFFD6EBDD)),
              ),
              child: Stack(
                children: [
                  if (_photo.isNotEmpty)
                    Positioned.fill(
                      child:
                          _photo.startsWith('http://') ||
                              _photo.startsWith('https://')
                          ? Image.network(
                              _photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, error, stack) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 52,
                                  color: AppColors.grey,
                                ),
                              ),
                            )
                          : Image.file(
                              File(_photo),
                              fit: BoxFit.cover,
                              errorBuilder: (_, error, stack) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 52,
                                  color: AppColors.grey,
                                ),
                              ),
                            ),
                    )
                  else
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ToneIcon(
                            icon: Icons.add_a_photo_rounded,
                            color: AppColors.primary,
                            size: 65,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Add product image',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.ink,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Camera or Gallery • max 10 MB',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_photo.isNotEmpty)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.edit_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Change photo',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeading(title: 'Product information'),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Product name *',
              prefixIcon: Icon(Icons.sell_rounded),
            ),
            validator: (value) => (value == null || value.trim().length < 2)
                ? 'Enter at least 2 characters'
                : null,
          ),
          const SizedBox(height: 5),
          TextFormField(
            controller: _sku,
            maxLength: 35,
            decoration: const InputDecoration(
              labelText: 'SKU / barcode (optional)',
              prefixIcon: Icon(Icons.qr_code_rounded),
            ),
          ),
          const SizedBox(height: 5),
          DropdownButtonFormField<String>(
            value: _category,
            decoration: const InputDecoration(
              labelText: 'Category *',
              prefixIcon: Icon(Icons.category_rounded),
            ),
            items: const ['Food', 'Dairy', 'Drinks', 'Others']
                .map(
                  (item) =>
                      DropdownMenuItem<String>(value: item, child: Text(item)),
                )
                .toList(),
            onChanged: _saving
                ? null
                : (value) {
                    if (value != null) setState(() => _category = value);
                  },
          ),
          const SizedBox(height: 25),
          const SectionHeading(title: 'Stock levels'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantity *',
                    prefixIcon: Icon(Icons.numbers_rounded),
                  ),
                  validator: (value) {
                    final n = int.tryParse(value?.trim() ?? '');
                    return n == null || n < 0 ? 'Enter 0 or more' : null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _minStock,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Min. stock *'),
                  validator: (value) {
                    final n = int.tryParse(value?.trim() ?? '');
                    return n == null || n < 0 ? 'Enter 0 or more' : null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),
          const SectionHeading(title: 'Freshness tracking'),
          const SizedBox(height: 12),
          InkWell(
            onTap: _saving ? null : _pickDate,
            borderRadius: BorderRadius.circular(18),
            child: Panel(
              child: Row(
                children: [
                  const ToneIcon(
                    icon: Icons.event_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Expiration date *',
                          style: TextStyle(fontSize: 11, color: AppColors.grey),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _expiry == null
                              ? 'Choose an expiry date'
                              : formatDate(_expiry!),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 25),
          const SectionHeading(title: 'Extra notes'),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            maxLines: 3,
            maxLength: 350,
            decoration: const InputDecoration(
              hintText:
                  'Storage location, batch details, or anything helpful...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                _saving
                    ? 'Saving...'
                    : widget.initial == null
                    ? 'Save product'
                    : 'Update product',
              ),
            ),
          ),
          if (widget.initial == null)
            Center(
              child: TextButton(
                onPressed: _saving ? null : _reset,
                child: const Text('Clear form'),
              ),
            ),
        ],
      ),
    );
  }
}
