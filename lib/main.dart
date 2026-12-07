import 'dart:async';

import 'package:flutter/material.dart';

import 'models/pokedex.dart';
import 'services/api_service.dart';

const Color ink = Color(0xFF20231F);
const Color mutedInk = Color(0xFF777B74);
const Color canvas = Color(0xFFF8F7F3);
const Color accent = Color(0xFFE8734A);
const Color paleGreen = Color(0xFFE8EDE5);

typedef ProductLoader = Future<Pokedex> Function();

enum _ProductSort { recommended, priceLow, priceHigh, rating, discount }

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.loadProducts = fetchProducts});

  final ProductLoader? loadProducts;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mira Market',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          primary: accent,
          surface: Colors.white,
        ),
        fontFamily: 'Roboto',
      ),
      home: ProductScreen(loadProducts: loadProducts ?? fetchProducts),
    );
  }
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, this.loadProducts = fetchProducts});

  final ProductLoader? loadProducts;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Product> _products = [];
  final Set<int> _savedIds = {};
  final Map<int, int> _cart = {};
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _selectedCategory = 'All';
  String _searchQuery = '';
  int _selectedTab = 0;
  _ProductSort _sortOption = _ProductSort.recommended;
  bool _dealsOnly = false;
  bool _topRatedOnly = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _updateSearch(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _searchQuery = value.trim());
    });
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await (widget.loadProducts ?? fetchProducts)();
      if (!mounted) return;
      setState(() {
        _products = response.products;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  List<String> get _categories {
    final categories =
        _products.map((product) => product.category).toSet().toList()..sort();
    return ['All', ...categories];
  }

  List<Product> get _visibleProducts {
    Iterable<Product> result = _products;
    if (_selectedCategory != 'All') {
      result = result.where((product) => product.category == _selectedCategory);
    }
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      result = result.where(
        (product) =>
            product.title.toLowerCase().contains(query) ||
            product.category.toLowerCase().contains(query) ||
            product.tags.any((tag) => tag.toLowerCase().contains(query)),
      );
    }
    if (_dealsOnly) {
      result = result.where((product) => product.discountPercentage > 0);
    }
    if (_topRatedOnly) {
      result = result.where((product) => product.rating >= 4);
    }
    final products = result.toList();
    switch (_sortOption) {
      case _ProductSort.priceLow:
        products.sort((a, b) => a.price.compareTo(b.price));
        break;
      case _ProductSort.priceHigh:
        products.sort((a, b) => b.price.compareTo(a.price));
        break;
      case _ProductSort.rating:
        products.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case _ProductSort.discount:
        products.sort(
          (a, b) => b.discountPercentage.compareTo(a.discountPercentage),
        );
        break;
      case _ProductSort.recommended:
        break;
    }
    return products;
  }

  int get _activeFilterCount =>
      (_dealsOnly ? 1 : 0) +
      (_topRatedOnly ? 1 : 0) +
      (_sortOption == _ProductSort.recommended ? 0 : 1);

  Future<void> _showSortAndFilter() async {
    var sortOption = _sortOption;
    var dealsOnly = _dealsOnly;
    var topRatedOnly = _topRatedOnly;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8D8D2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Sort & filter',
                  style: TextStyle(
                    color: ink,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'SORT BY',
                  style: TextStyle(
                    color: mutedInk,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _ProductSort.values.map((option) {
                    return ChoiceChip(
                      label: Text(_sortLabel(option)),
                      selected: sortOption == option,
                      onSelected: (_) =>
                          setSheetState(() => sortOption = option),
                      showCheckmark: false,
                      selectedColor: ink,
                      backgroundColor: canvas,
                      labelStyle: TextStyle(
                        color: sortOption == option ? Colors.white : ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide.none,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Deals only',
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Show discounted products'),
                  value: dealsOnly,
                  activeTrackColor: accent,
                  onChanged: (value) => setSheetState(() => dealsOnly = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Top rated',
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Products rated 4 stars and above'),
                  value: topRatedOnly,
                  activeTrackColor: accent,
                  onChanged: (value) =>
                      setSheetState(() => topRatedOnly = value),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setSheetState(() {
                        sortOption = _ProductSort.recommended;
                        dealsOnly = false;
                        topRatedOnly = false;
                      }),
                      child: const Text('Reset', style: TextStyle(color: ink)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () {
                            setState(() {
                              _sortOption = sortOption;
                              _dealsOnly = dealsOnly;
                              _topRatedOnly = topRatedOnly;
                            });
                            Navigator.pop(sheetContext);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: ink,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Show results'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Product> get _savedProducts =>
      _products.where((product) => _savedIds.contains(product.id)).toList();

  List<Product> get _cartProducts =>
      _products.where((product) => (_cart[product.id] ?? 0) > 0).toList();

  int get _cartCount => _cart.values.fold(0, (total, count) => total + count);

  double get _cartTotal => _cartProducts.fold(
    0,
    (total, product) => total + product.price * (_cart[product.id] ?? 0),
  );

  void _toggleSaved(Product product) {
    setState(() {
      if (!_savedIds.add(product.id)) _savedIds.remove(product.id);
    });
  }

  void _addToCart(Product product) {
    setState(
      () => _cart.update(product.id, (count) => count + 1, ifAbsent: () => 1),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${product.title} added to your bag'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _changeQuantity(Product product, int change) {
    setState(() {
      final next = (_cart[product.id] ?? 0) + change;
      if (next <= 0) {
        _cart.remove(product.id);
      } else {
        _cart[product.id] = next;
      }
    });
  }

  void _openProduct(Product product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailPage(
          product: product,
          relatedProducts: _products
              .where(
                (item) =>
                    item.category == product.category && item.id != product.id,
              )
              .take(8)
              .toList(),
          savedIds: _savedIds,
          onToggleSaved: _toggleSaved,
          onAddToCart: _addToCart,
          onOpenProduct: _openProduct,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MIRA',
              style: TextStyle(
                color: ink,
                fontSize: 21,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.4,
              ),
            ),
            Text(
              'THE EVERYDAY EDIT',
              style: TextStyle(
                color: mutedInk,
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.65,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Shopping bag',
            onPressed: () => setState(() => _selectedTab = 3),
            icon: Badge(
              isLabelVisible: _cartCount > 0,
              label: Text('$_cartCount'),
              child: const Icon(Icons.shopping_bag_outlined, color: ink),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: accent),
                  SizedBox(height: 14),
                  Text(
                    'Finding your good finds...',
                    style: TextStyle(
                      color: mutedInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          : _errorMessage != null
          ? _ErrorState(message: _errorMessage!, onRetry: _loadProducts)
          : _buildSelectedPage(),
      bottomNavigationBar: NavigationBar(
        height: 68,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFFBE9E2),
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          setState(() {
            _selectedTab = index;
            if (index == 0) {
              _searchDebounce?.cancel();
              _selectedCategory = 'All';
              _searchQuery = '';
              _searchController.clear();
            }
          });
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _savedIds.isNotEmpty,
              label: Text('${_savedIds.length}'),
              child: const Icon(Icons.favorite_border_rounded),
            ),
            selectedIcon: const Icon(Icons.favorite_rounded),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _cartCount > 0,
              label: Text('$_cartCount'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: const Icon(Icons.shopping_bag_rounded),
            label: 'Bag',
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedPage() {
    switch (_selectedTab) {
      case 1:
        return _buildCategoriesPage();
      case 2:
        return _buildSavedPage();
      case 3:
        return _buildCartPage();
      default:
        return _buildHomePage();
    }
  }

  Widget _buildHomePage() {
    final products = _visibleProducts;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Find your next\nfavorite thing.',
                  style: TextStyle(
                    color: ink,
                    fontSize: 31,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Good finds, made for your everyday.',
                  style: TextStyle(color: mutedInk, fontSize: 14),
                ),
                const SizedBox(height: 20),
                _SearchField(
                  controller: _searchController,
                  onChanged: _updateSearch,
                ),
              ],
            ),
          ),
        ),
        if (_searchQuery.isEmpty && _selectedCategory == 'All')
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 25),
              child: _PromoCarousel(
                products: _products.take(5).toList(),
                onShopNow: _openProduct,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: _SectionHeading(
            title: 'Shop by category',
            action: 'See all',
            onTap: () => setState(() => _selectedTab = 1),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 13),
            child: SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 9),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return _CategoryChip(
                    label: category == 'All'
                        ? 'All finds'
                        : _prettyCategory(category),
                    selected: category == _selectedCategory,
                    onTap: () => setState(() => _selectedCategory = category),
                  );
                },
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _searchQuery.isNotEmpty
                        ? 'Search results'
                        : _selectedCategory == 'All'
                        ? 'Curated for you'
                        : _prettyCategory(_selectedCategory),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                Text(
                  '${products.length} items',
                  style: const TextStyle(
                    color: mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _showSortAndFilter,
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: Text(
                    _activeFilterCount == 0
                        ? 'Sort & filter'
                        : 'Sort & filter ($_activeFilterCount)',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE6E4DE)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  _sortLabel(_sortOption),
                  style: const TextStyle(color: mutedInk, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        if (products.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: _EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Nothing found',
                message: 'Try another search or category.',
              ),
            ),
          )
        else
          _ProductGrid(
            products: products,
            savedIds: _savedIds,
            onOpen: _openProduct,
            onToggleSaved: _toggleSaved,
            onAdd: _addToCart,
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  Widget _buildCategoriesPage() {
    final categories = _categories.skip(1).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const Text(
          'Explore',
          style: TextStyle(
            color: ink,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'A little inspiration for every kind of day.',
          style: TextStyle(color: mutedInk, fontSize: 14),
        ),
        const SizedBox(height: 22),
        ...categories.map((category) {
          final categoryProducts = _products
              .where((product) => product.category == category)
              .toList();
          final sample = categoryProducts.first;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() {
                    _selectedCategory = category;
                    _selectedTab = 0;
                  });
                },
                child: SizedBox(
                  height: 98,
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(20),
                        ),
                        child: ProductImage(
                          url: sample.thumbnail,
                          width: 104,
                          height: 98,
                          cacheWidth: 256,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _prettyCategory(category),
                              style: const TextStyle(
                                color: ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${categoryProducts.length} handpicked finds',
                              style: const TextStyle(
                                color: mutedInk,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(right: 17),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: mutedInk,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSavedPage() {
    return _ProductCollectionPage(
      title: 'Your saved finds',
      subtitle: 'The ones you loved, all in one place.',
      products: _savedProducts,
      savedIds: _savedIds,
      onOpen: _openProduct,
      onToggleSaved: _toggleSaved,
      onAdd: _addToCart,
      emptyIcon: Icons.favorite_border_rounded,
      emptyTitle: 'Save a little something',
      emptyMessage: 'Tap the heart on any product to keep it here.',
    );
  }

  Widget _buildCartPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const Text(
          'Your bag',
          style: TextStyle(
            color: ink,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '$_cartCount ${_cartCount == 1 ? 'thoughtful find' : 'thoughtful finds'}',
          style: const TextStyle(color: mutedInk, fontSize: 14),
        ),
        const SizedBox(height: 20),
        if (_cartProducts.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 70),
            child: _EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your bag is taking a breather',
              message: 'Add something you love and it will show up here.',
            ),
          )
        else ...[
          ..._cartProducts.map(
            (product) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CartItemTile(
                product: product,
                quantity: _cart[product.id] ?? 0,
                onOpen: () => _openProduct(product),
                onChange: (change) => _changeQuantity(product, change),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _PriceLine(label: 'Subtotal', value: _money(_cartTotal)),
                const SizedBox(height: 11),
                const _PriceLine(label: 'Shipping', value: 'Free'),
                const Divider(height: 25),
                _PriceLine(
                  label: 'Total',
                  value: _money(_cartTotal),
                  isTotal: true,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Checkout is ready to connect to your store.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Text(
                      'Continue to checkout',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search products, tags, and more',
        hintStyle: const TextStyle(color: mutedInk, fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, color: mutedInk),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: const Icon(Icons.close_rounded, size: 19),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(16),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(16),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: accent, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class _PromoCarousel extends StatefulWidget {
  const _PromoCarousel({required this.products, required this.onShopNow});

  final List<Product> products;
  final ValueChanged<Product> onShopNow;

  @override
  State<_PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<_PromoCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.products.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height: 184,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.products.length,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) {
              final product = widget.products[index];
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _PromoCard(
                  product: product,
                  onTap: () => widget.onShopNow(product),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.products.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: index == _page ? 19 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: index == _page ? accent : const Color(0xFFD8D8D2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFE9EDE5), Color(0xFFD6DED2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -14,
                top: -25,
                bottom: -25,
                width: 190,
                child: ProductImage(
                  url: product.thumbnail,
                  fit: BoxFit.contain,
                ),
              ),
              Positioned(
                left: 19,
                top: 20,
                bottom: 17,
                width: 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Text(
                        'THE WEEKEND EDIT',
                        style: TextStyle(
                          color: ink,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      product.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 20,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${product.discountPercentage.round()}% off · a little treat for you',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: ink, fontSize: 10),
                    ),
                    const SizedBox(height: 9),
                    const Row(
                      children: [
                        Text(
                          'SHOP THE EDIT',
                          style: TextStyle(
                            color: ink,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        SizedBox(width: 5),
                        Icon(Icons.arrow_forward_rounded, size: 13, color: ink),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.action,
    this.onTap,
  });

  final String title;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          GestureDetector(
            onTap: onTap,
            child: Text(
              action,
              style: TextStyle(
                color: onTap == null ? mutedInk : accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
      labelStyle: TextStyle(
        color: selected ? Colors.white : ink,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.white,
      selectedColor: ink,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.savedIds,
    required this.onOpen,
    required this.onToggleSaved,
    required this.onAdd,
  });

  final List<Product> products;
  final Set<int> savedIds;
  final ValueChanged<Product> onOpen;
  final ValueChanged<Product> onToggleSaved;
  final ValueChanged<Product> onAdd;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1000
        ? 4
        : width >= 650
        ? 3
        : 2;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final product = products[index];
            return _ProductCard(
              product: product,
              isSaved: savedIds.contains(product.id),
              onOpen: () => onOpen(product),
              onToggleSaved: () => onToggleSaved(product),
              onAdd: () => onAdd(product),
            );
          },
          childCount: products.length,
          addAutomaticKeepAlives: false,
        ),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 11,
          mainAxisSpacing: 12,
          childAspectRatio: width < 360 ? 0.62 : 0.68,
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.isSaved,
    required this.onOpen,
    required this.onToggleSaved,
    required this.onAdd,
  });

  final Product product;
  final bool isSaved;
  final VoidCallback onOpen;
  final VoidCallback onToggleSaved;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImage(
                    url: product.thumbnail,
                    cacheWidth: 420,
                    fit: BoxFit.contain,
                    backgroundColor: const Color(0xFFF3F2ED),
                  ),
                  Positioned(
                    top: 9,
                    left: 9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '-${product.discountPercentage.round()}%',
                        style: const TextStyle(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: IconButton(
                      onPressed: onToggleSaved,
                      tooltip: isSaved ? 'Remove from saved' : 'Save product',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        minimumSize: const Size(32, 32),
                        maximumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        isSaved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border,
                        size: 17,
                        color: isSaved ? accent : ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _prettyCategory(product.category).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: mutedInk,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF2B94B),
                        size: 14,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        product.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          color: mutedInk,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _money(product.price),
                        style: const TextStyle(
                          color: ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 5),
                      InkWell(
                        onTap: onAdd,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 27,
                          height: 27,
                          decoration: BoxDecoration(
                            color: ink,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductCollectionPage extends StatelessWidget {
  const _ProductCollectionPage({
    required this.title,
    required this.subtitle,
    required this.products,
    required this.savedIds,
    required this.onOpen,
    required this.onToggleSaved,
    required this.onAdd,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final String title;
  final String subtitle;
  final List<Product> products;
  final Set<int> savedIds;
  final ValueChanged<Product> onOpen;
  final ValueChanged<Product> onToggleSaved;
  final ValueChanged<Product> onAdd;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: mutedInk, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
        if (products.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              message: emptyMessage,
            ),
          )
        else
          _ProductGrid(
            products: products,
            savedIds: savedIds,
            onOpen: onOpen,
            onToggleSaved: onToggleSaved,
            onAdd: onAdd,
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({
    required this.product,
    required this.quantity,
    required this.onOpen,
    required this.onChange,
  });

  final Product product;
  final int quantity;
  final VoidCallback onOpen;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onOpen,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ProductImage(
                url: product.thumbnail,
                width: 78,
                height: 78,
                cacheWidth: 192,
                fit: BoxFit.cover,
                backgroundColor: const Color(0xFFF3F2ED),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: onOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _money(product.price),
                    style: const TextStyle(
                      color: accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Row(
            children: [
              _QuantityButton(
                icon: Icons.remove_rounded,
                onTap: () => onChange(-1),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '$quantity',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              _QuantityButton(
                icon: Icons.add_rounded,
                onTap: () => onChange(1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 27,
        height: 27,
        decoration: BoxDecoration(
          color: canvas,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: ink),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: ink,
      fontSize: isTotal ? 16 : 13,
      fontWeight: isTotal ? FontWeight.w800 : FontWeight.w500,
    );
    return Row(
      children: [
        Text(label, style: style),
        const Spacer(),
        Text(value, style: style),
      ],
    );
  }
}

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({
    required this.product,
    required this.relatedProducts,
    required this.savedIds,
    required this.onToggleSaved,
    required this.onAddToCart,
    required this.onOpenProduct,
    super.key,
  });

  final Product product;
  final List<Product> relatedProducts;
  final Set<int> savedIds;
  final ValueChanged<Product> onToggleSaved;
  final ValueChanged<Product> onAddToCart;
  final ValueChanged<Product> onOpenProduct;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late bool _isSaved = widget.savedIds.contains(widget.product.id);
  int _imageIndex = 0;

  List<String> get _images {
    final images = widget.product.images.isEmpty
        ? [widget.product.thumbnail]
        : widget.product.images;
    return images.toSet().toList();
  }

  void _toggleSaved(Product product) {
    widget.onToggleSaved(product);
    setState(() {
      if (product.id == widget.product.id) {
        _isSaved = !_isSaved;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'The details',
          style: TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () => _toggleSaved(product),
            tooltip: _isSaved ? 'Remove from saved' : 'Save product',
            icon: Icon(
              _isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _isSaved ? accent : ink,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildGallery()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _prettyCategory(product.category).toUpperCase(),
                    style: const TextStyle(
                      color: mutedInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    product.title,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 27,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF2B94B),
                        size: 19,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${product.rating.toStringAsFixed(1)}  ·  ${product.reviews.length} reviews',
                        style: const TextStyle(
                          color: mutedInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${product.discountPercentage.round()}% off',
                        style: const TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _money(product.price),
                        style: const TextStyle(
                          color: ink,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        _money(
                          product.price /
                              (1 - product.discountPercentage / 100),
                        ),
                        style: const TextStyle(
                          color: mutedInk,
                          fontSize: 14,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    product.description,
                    style: const TextStyle(
                      color: mutedInk,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  if (product.tags.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'A few good things',
                      style: TextStyle(
                        color: ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: product.tags
                          .map((tag) => _DetailTag(label: tag))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _ProductInfoRow(
                    icon: Icons.inventory_2_outlined,
                    title: 'Availability',
                    value: product.availabilityStatus,
                  ),
                  _ProductInfoRow(
                    icon: Icons.local_shipping_outlined,
                    title: 'Delivery',
                    value: product.shippingInformation,
                  ),
                  _ProductInfoRow(
                    icon: Icons.assignment_return_outlined,
                    title: 'Returns',
                    value: product.returnPolicy,
                  ),
                  _ProductInfoRow(
                    icon: Icons.verified_outlined,
                    title: 'Warranty',
                    value: product.warrantyInformation,
                  ),
                  if (product.reviews.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Kind words',
                            style: TextStyle(
                              color: ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${product.reviews.length} reviews',
                          style: const TextStyle(color: mutedInk, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...product.reviews
                        .take(2)
                        .map((review) => _ReviewCard(review: review)),
                  ],
                  if (widget.relatedProducts.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    const Text(
                      'More to love',
                      style: TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 13),
                    SizedBox(
                      height: 205,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.relatedProducts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 11),
                        itemBuilder: (context, index) {
                          final related = widget.relatedProducts[index];
                          return SizedBox(
                            width: 145,
                            child: _ProductCard(
                              product: related,
                              isSaved: widget.savedIds.contains(related.id),
                              onOpen: () => widget.onOpenProduct(related),
                              onToggleSaved: () => _toggleSaved(related),
                              onAdd: () => widget.onAddToCart(related),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x10000000),
                blurRadius: 16,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TODAY\'S PRICE',
                      style: TextStyle(
                        color: mutedInk,
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _money(product.price),
                      style: const TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 49,
                  child: FilledButton.icon(
                    onPressed: () => widget.onAddToCart(product),
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: const Text(
                      'Add to bag',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGallery() {
    return Column(
      children: [
        SizedBox(
          height: 345,
          child: PageView.builder(
            itemCount: _images.length,
            onPageChanged: (index) => setState(() => _imageIndex = index),
            itemBuilder: (context, index) => ProductImage(
              url: _images[index],
              cacheWidth: 1024,
              fit: BoxFit.contain,
              backgroundColor: const Color(0xFFF0EFEA),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _images.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: index == _imageIndex ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: index == _imageIndex ? accent : const Color(0xFFD8D8D2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailTag extends StatelessWidget {
  const _DetailTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: paleGreen,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: ink,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ProductInfoRow extends StatelessWidget {
  const _ProductInfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 19),
          const SizedBox(width: 11),
          SizedBox(
            width: 78,
            child: Text(
              title,
              style: const TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: mutedInk,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.reviewerName,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.star_rounded,
                color: Color(0xFFF2B94B),
                size: 15,
              ),
              const SizedBox(width: 3),
              Text(
                '${review.rating}',
                style: const TextStyle(
                  color: ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            review.comment,
            style: const TextStyle(color: mutedInk, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class ProductImage extends StatelessWidget {
  const ProductImage({
    required this.url,
    this.width,
    this.height,
    this.cacheWidth = 480,
    this.fit = BoxFit.cover,
    this.backgroundColor = Colors.white,
    super.key,
  });

  final String url;
  final double? width;
  final double? height;
  final int cacheWidth;
  final BoxFit fit;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: backgroundColor,
      alignment: Alignment.center,
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, error, stackTrace) => Icon(
          Icons.image_not_supported_outlined,
          color: mutedInk.withValues(alpha: 0.55),
          size: 30,
        ),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 35),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: paleGreen,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: ink, size: 27),
            ),
            const SizedBox(height: 15),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: mutedInk,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: accent, size: 44),
            const SizedBox(height: 14),
            const Text(
              'We couldn\'t load the shop',
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: mutedInk, fontSize: 12),
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(backgroundColor: ink),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

String _prettyCategory(String category) {
  return category
      .split('-')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

String _sortLabel(_ProductSort sort) {
  return switch (sort) {
    _ProductSort.recommended => 'Recommended',
    _ProductSort.priceLow => 'Price: low to high',
    _ProductSort.priceHigh => 'Price: high to low',
    _ProductSort.rating => 'Top rated',
    _ProductSort.discount => 'Biggest discount',
  };
}

String _money(double amount) => '\$${amount.toStringAsFixed(2)}';
