import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPanel extends StatefulWidget {
  final String storeId;
  final String storeTmZn;

  const AdminPanel({super.key, required this.storeId, required this.storeTmZn});

  @override
  _AdminPanelState createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _searchController = TextEditingController();

  String _unitType = 'KG';
  String _category = 'meat';
  bool _isPacked = false;
  List<String> _categories = [];
  bool _loadingCategories = true;

  // New variable for the category filter
  String _selectedCategoryFilter = 'All';

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _filteredProducts = [];
  String? _editingProductId;

  String get _tableName => '${widget.storeId}_products';

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _loadCategories();
    // Listen to search changes and apply both search & category filters
    _searchController.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  // Unified filter function handling both text search and category selection
  void _applyFilters() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredProducts = _products.where((p) {
        final matchesSearch = (p['name'] ?? '').toString().toLowerCase().contains(query);
        final matchesCategory = _selectedCategoryFilter == 'All' || p['category'] == _selectedCategoryFilter;

        return matchesSearch && matchesCategory;
      }).toList();
    });
  }

  Future<void> _loadProducts() async {
    final response = await Supabase.instance.client
        .from(_tableName)
        .select()
        .order('name', ascending: true)
        .execute();

    if (response.status == 200) {
      final data = List<Map<String, dynamic>>.from(response.data as List);
      setState(() {
        _products = data;
      });
      _applyFilters(); // Apply active filters immediately after loading
    } else {
      final errorMsg = response.statusText ?? 'Unknown error';
      _showSnackBar('Error loading products: $errorMsg', isError: true);
    }
  }

  Future<void> _loadCategories() async {
    final tableName = "${widget.storeId}_category";
    final response = await Supabase.instance.client
        .from(tableName)
        .select('category')
        .order('category')
        .execute();

    if (response.status == 200) {
      final data = List<Map<String, dynamic>>.from(response.data as List);

      setState(() {
        _categories = data.map((row) => row['category'] as String).toList();
        if (_categories.isNotEmpty && !_categories.contains(_category)) {
          _category = _categories.first;
        }
        // Reset filter to 'All' if the currently selected filter is deleted/missing
        if (_selectedCategoryFilter != 'All' && !_categories.contains(_selectedCategoryFilter)) {
          _selectedCategoryFilter = 'All';
        }
        _loadingCategories = false;
      });
    } else {
      final errorMsg = response.statusText ?? 'Unknown error';
      _showSnackBar('Error loading categories: $errorMsg', isError: true);
      setState(() => _loadingCategories = false);
    }
  }

  String _generateProductId() {
    final existingNumbers = _products
        .map((p) => p['product_id'])
        .whereType<String>()
        .map((id) => int.tryParse(id.replaceFirst('pdct', '')) ?? 0)
        .toList();

    int nextNumber = 1;
    if (existingNumbers.isNotEmpty) {
      nextNumber = (existingNumbers.reduce((a, b) => a > b ? a : b)) + 1;
    }
    return 'pdct$nextNumber';
  }

  Future<bool> _addOrUpdateProduct() async {
    if (!_formKey.currentState!.validate()) return false;

    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim()) ?? 0.0;

    if (_editingProductId != null) {
      final response = await Supabase.instance.client
          .from(_tableName)
          .update({
        'name': name,
        'price': price,
        'unit_type': _unitType,
        'category': _category,
        'is_packed': _isPacked,
      })
          .eq('product_id', _editingProductId)
          .execute();

      if (response.status >= 400) {
        final errorMsg = response.statusText ?? 'Unknown error';
        _showSnackBar('Failed to update product: $errorMsg', isError: true);
        return false;
      } else {
        _showSnackBar('Product updated successfully');
        _loadProducts();
        return true;
      }
    } else {
      final newProductId = _generateProductId();
      final response = await Supabase.instance.client.from(_tableName).insert({
        'product_id': newProductId,
        'store_id': widget.storeId,
        'name': name,
        'price': price,
        'unit_type': _unitType,
        'category': _category,
        'is_packed': _isPacked,
      }).execute();

      if (response.status >= 400) {
        final errorMsg = response.statusText ?? 'Unknown error';
        _showSnackBar('Failed to add product: $errorMsg', isError: true);
        return false;
      } else {
        _showSnackBar('Product added successfully');
        _loadProducts();
        return true;
      }
    }
  }

  void _clearForm() {
    _nameController.clear();
    _priceController.clear();
    _unitType = 'KG';
    if (_categories.isNotEmpty) _category = _categories.first;
    _isPacked = false;
    _editingProductId = null;
  }

  void _editProduct(Map<String, dynamic> product) {
    _nameController.text = product['name'] ?? '';
    _priceController.text = (product['price'] ?? '').toString();
    _unitType = product['unit_type'] ?? 'KG';
    _category = product['category'] ?? 'meat';
    _isPacked = product['is_packed'] ?? false;
    _editingProductId = product['product_id'];

    _showProductFormDialog(isEditing: true);
  }

  Future<void> _deleteProduct(String productId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Confirm Deletion'),
        content: const Text('Are you sure you want to delete this product?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final response = await Supabase.instance.client
        .from(_tableName)
        .delete()
        .eq('product_id', productId)
        .execute();

    if (response.status >= 400) {
      final errorMsg = response.statusText ?? 'Unknown error';
      _showSnackBar('Failed to delete product: $errorMsg', isError: true);
    } else {
      _showSnackBar('Product deleted');
      _loadProducts();
    }
  }

  void _showProductFormDialog({bool isEditing = false}) {
    if (!isEditing) _clearForm();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              insetPadding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isEditing ? 'Edit Product' : 'Add New Product',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.teal,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.grey),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _nameController,
                          decoration: _buildInputDecoration('Product Name', Icons.shopping_bag_outlined),
                          validator: (value) => value == null || value.isEmpty ? 'Enter product name' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _priceController,
                          decoration: _buildInputDecoration('Price', Icons.attach_money_rounded),
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (value == null || value.isEmpty) return 'Enter price';
                            if (double.tryParse(value) == null) return 'Enter valid number';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true, // 1. ADD THIS LINE
                                value: _unitType,
                                icon: const Icon(Icons.arrow_drop_down_rounded, color: Colors.teal),
                                items: const [
                                  DropdownMenuItem(value: 'KG', child: Text('KG')),
                                  DropdownMenuItem(value: 'piece', child: Text('Piece')),
                                  DropdownMenuItem(value: 'SC', child: Text('SC')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setStateDialog(() => _unitType = val);
                                },
                                decoration: _buildInputDecoration('Unit Type', Icons.scale_rounded),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _loadingCategories
                                  ? const Center(child: CircularProgressIndicator())
                                  : DropdownButtonFormField<String>(
                                isExpanded: true, // 2. ADD THIS LINE
                                value: _categories.contains(_category) ? _category : null,
                                icon: const Icon(Icons.arrow_drop_down_rounded, color: Colors.teal),
                                items: _categories.map((cat) {
                                  return DropdownMenuItem(
                                      value: cat,
                                      child: Text(cat, overflow: TextOverflow.ellipsis) // Optional: prevents text clipping if category name is long
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setStateDialog(() => _category = val);
                                },
                                decoration: _buildInputDecoration('Category', Icons.category_outlined),
                                validator: (val) => val == null ? 'Select a category' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          title: const Text('Is Packed Product?', style: TextStyle(fontWeight: FontWeight.w500)),
                          activeColor: Colors.teal,
                          contentPadding: EdgeInsets.zero,
                          value: _isPacked,
                          onChanged: (val) => setStateDialog(() => _isPacked = val),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final success = await _addOrUpdateProduct();
                              if (success && mounted) {
                                Navigator.pop(context);
                              }
                            },
                            icon: Icon(
                              isEditing ? Icons.save_outlined : Icons.add_circle_outline,
                              color: Colors.white,
                            ),
                            label: Text(
                              isEditing ? 'Update Product' : 'Add Product',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  InputDecoration _buildInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.grey.shade700, fontSize: 14),
      prefixIcon: Icon(icon, color: Colors.teal, size: 20),
      filled: true,
      fillColor: Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.teal, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.teal,
        centerTitle: true,
        title: Column(
          children: [
            const Text(
              'Store Inventory',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'ID: ${widget.storeId}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle, size: 28),
            tooltip: 'Add Product',
            onPressed: () => _showProductFormDialog(isEditing: false),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // SEARCH & FILTER BAR
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search products...',
                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                        // NEW: Clear button that only shows when there is text
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear(); // Clears the text
                            FocusScope.of(context).unfocus(); // Hides the keyboard
                          },
                        )
                            : null,
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // ... Keep your existing Filter Dropdown Button here ...
                  // Filter Dropdown Button
                  Container(
                    decoration: BoxDecoration(
                      color: _selectedCategoryFilter == 'All'
                          ? Colors.grey.shade100
                          : Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: PopupMenuButton<String>(
                      tooltip: 'Filter by Category',
                      icon: Icon(
                        Icons.filter_list_rounded,
                        color: _selectedCategoryFilter == 'All'
                            ? Colors.grey.shade700
                            : Colors.teal,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      position: PopupMenuPosition.under,
                      onSelected: (value) {
                        setState(() => _selectedCategoryFilter = value);
                        _applyFilters();
                      },
                      itemBuilder: (context) {
                        final options = ['All', ..._categories];
                        return options.map((cat) {
                          final isSelected = _selectedCategoryFilter == cat;
                          return PopupMenuItem<String>(
                            value: cat,
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                                  color: isSelected ? Colors.teal : Colors.grey.shade400,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  cat,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    color: isSelected ? Colors.teal : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // PRODUCT LIST
            Expanded(
              child: _filteredProducts.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.inventory_2_outlined,
                        size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text('No products found',
                        style: TextStyle(color: Colors.grey.shade600)),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filteredProducts.length,
                itemBuilder: (context, index) {
                  final product = _filteredProducts[index];
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          // Info Column
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product['name'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${product['price']}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.green,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.teal.shade50,
                                        borderRadius:
                                        BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        product['category'] ?? 'N/A',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color:
                                            Colors.teal.shade700),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius:
                                        BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        product['unit_type'] ?? 'N/A',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700),
                                      ),
                                    ),
                                    if (product['is_packed'] == true) ...[
                                      const SizedBox(width: 8),
                                      Icon(Icons.check_circle,
                                          size: 16,
                                          color: Colors.green.shade400)
                                    ]
                                  ],
                                )
                              ],
                            ),
                          ),
                          // Action Column
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  icon: const Icon(Icons.edit_outlined,
                                      size: 20, color: Colors.orange),
                                  onPressed: () => _editProduct(product),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      size: 20, color: Colors.red),
                                  onPressed: () => _deleteProduct(
                                      product['product_id']),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on PostgrestResponse {
  get statusText => null;
}
