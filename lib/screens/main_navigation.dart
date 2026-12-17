import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../models/product.dart';
import '../viewmodels/inventory_view_model.dart';
import 'dashboard_screen.dart';
import 'inventory_screen.dart';
import 'add_product_screen.dart';
import 'alerts_screen.dart';
import 'profile_screen.dart';
import 'nearby_stores_screen.dart';

class MainNavigation extends StatefulWidget {
  final String email;
  final String initialName;
  final String token;
  final Future<void> Function() onLogout;
  final ValueChanged<bool> onThemeChanged;
  const MainNavigation({
    super.key,
    required this.email,
    required this.initialName,
    required this.token,
    required this.onLogout,
    required this.onThemeChanged,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late final InventoryViewModel _inventory;
  int selectedIndex = 0;
  late String userName;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    userName = widget.initialName;
    _inventory = InventoryViewModel(ownerKey: widget.email);
    _inventory.addListener(_handleSessionExpired);
    _inventory.load(token: widget.token);
  }

  @override
  void dispose() {
    _inventory.removeListener(_handleSessionExpired);
    _inventory.dispose();
    super.dispose();
  }

  /// A rejected token is not a transient error, so the user is told once and
  /// sent back to the login screen instead of being left on a dead dashboard.
  void _handleSessionExpired() {
    if (!_inventory.sessionExpired || _signingOut) return;
    _signingOut = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please sign in again.'),
        ),
      );
      _inventory.acknowledgeSessionExpired();
      await widget.onLogout();
      // Reaching here means the sign-out did not tear this screen down; allow
      // another attempt rather than swallowing future expiry signals.
      _signingOut = false;
    });
  }

  Future<void> _addProduct(Product product) async {
    await _inventory.addProduct(product);
    if (mounted) setState(() => selectedIndex = 1);
  }

  void _openAlerts() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Smart alerts')),
          body: SafeArea(
            child: AnimatedBuilder(
              animation: _inventory,
              builder: (_, child) =>
                  AlertsScreen(products: _inventory.products),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _logout() => widget.onLogout();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _inventory,
      builder: (context, child) {
        if (_inventory.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_inventory.error != null) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.storage_rounded,
                        size: 54,
                        color: AppColors.orange,
                      ),
                      const SizedBox(height: 15),
                      Text(_inventory.error!, textAlign: TextAlign.center),
                      const SizedBox(height: 15),
                      FilledButton(
                        onPressed: _inventory.load,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final pages = [
          DashboardScreen(
            products: _inventory.products,
            onInventory: () => setState(() => selectedIndex = 1),
            onNearby: () => setState(() => selectedIndex = 3),
            onAlerts: _openAlerts,
          ),
          InventoryScreen(
            products: _inventory.products,
            onAdd: _addProduct,
            onEdit: _inventory.updateProduct,
            onDelete: _inventory.deleteProduct,
            onNearby: () => setState(() => selectedIndex = 3),
          ),
          AddProductScreen(
            onAdd: _addProduct,
            existing: _inventory.products,
          ),
          NearbyStoresScreen(lowStockCount: _inventory.lowStockCount),
          ProfileScreen(
            userName: userName,
            email: widget.email,
            onLogout: _logout,
            onThemeChanged: widget.onThemeChanged,
            onNameChanged: (name) => setState(() => userName = name),
            onNearby: () => setState(() => selectedIndex = 3),
            onAlerts: _openAlerts,
          ),
        ];
        final size = MediaQuery.sizeOf(context);
        final wide = size.width >= 700 && size.height >= 500;
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                if (wide) ...[
                  NavigationRail(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: (index) =>
                        setState(() => selectedIndex = index),
                    labelType: NavigationRailLabelType.all,
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.space_dashboard_outlined),
                        label: Text('Home'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.inventory_2_outlined),
                        label: Text('Stock'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.add_circle_outline),
                        label: Text('Add'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.location_on_outlined),
                        label: Text('Nearby'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.person_outline),
                        label: Text('Profile'),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: IndexedStack(
                        index: selectedIndex,
                        children: pages,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: wide
              ? null
              : Container(
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.04),
                        blurRadius: 18,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        _nav(
                          Icons.space_dashboard_outlined,
                          Icons.space_dashboard_rounded,
                          'Home',
                          0,
                        ),
                        _nav(
                          Icons.inventory_2_outlined,
                          Icons.inventory_2_rounded,
                          'Stock',
                          1,
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => selectedIndex = 2),
                            borderRadius: BorderRadius.circular(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 42,
                                  width: 50,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.primary,
                                        Color(0xFF2FA574),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    color: Colors.white,
                                    size: 25,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Add',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: selectedIndex == 2
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: selectedIndex == 2
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _nav(
                          Icons.location_on_outlined,
                          Icons.location_on_rounded,
                          'Nearby',
                          3,
                        ),
                        _nav(
                          Icons.person_outline_rounded,
                          Icons.person_rounded,
                          'Profile',
                          4,
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _nav(IconData outline, IconData filled, String label, int index) {
    final active = selectedIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedIndex = index),
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 39,
                width: 48,
                decoration: BoxDecoration(
                  color: active ? AppColors.mint : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  active ? filled : outline,
                  color: active ? AppColors.primary : AppColors.grey,
                  size: 22,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: active
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
