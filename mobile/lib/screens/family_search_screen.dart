import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';
import 'family_dashboard_screen.dart';

enum SearchScope {
  all('All'),
  members('Members'),
  brands('Brands'),
  sizes('Sizes'),
  purchases('Purchases');

  const SearchScope(this.label);

  final String label;
}

class FamilySearchScreen extends StatefulWidget {
  const FamilySearchScreen({
    required this.familyId,
    this.initialScope = SearchScope.all,
    super.key,
  });

  final int familyId;
  final SearchScope initialScope;

  @override
  State<FamilySearchScreen> createState() => _FamilySearchScreenState();
}

class _FamilySearchScreenState extends State<FamilySearchScreen> {
  final FamilyApi _api = FamilyApi();
  final TextEditingController _queryController = TextEditingController();

  late SearchScope _scope;
  String? _selectedRelationship;
  int? _selectedBrandId;
  int? _selectedMemberId;

  List<FamilyMember> _allMembers = const [];
  List<BrandSummary> _allBrands = const [];
  Map<int, String> _brandNames = const {};
  Map<int, String> _memberNames = const {};
  Map<int, SizeSummary> _sizeById = const {};

  Future<_SearchResults>? _resultsFuture;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    _resultsFuture = _runSearch(loadFilterOptions: true);
  }

  @override
  void dispose() {
    _queryController.dispose();
    _api.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _queryController.text.trim().isNotEmpty ||
      _scope != SearchScope.all ||
      _selectedRelationship != null ||
      _selectedBrandId != null ||
      _selectedMemberId != null;

  void _triggerSearch() {
    setState(() {
      _resultsFuture = _runSearch(loadFilterOptions: false);
    });
  }

  void _clearFilters() {
    _queryController.clear();
    setState(() {
      _scope = SearchScope.all;
      _selectedRelationship = null;
      _selectedBrandId = null;
      _selectedMemberId = null;
      _resultsFuture = _runSearch(loadFilterOptions: true);
    });
  }

  Future<_SearchResults> _runSearch({required bool loadFilterOptions}) async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before searching your family space.');
    }
    if (mounted) setState(() => _isSearching = true);
    try {
      if (loadFilterOptions || _allBrands.isEmpty || _allMembers.isEmpty) {
        final membersFuture = _api.getMembers(widget.familyId, token);
        final brandsFuture = _api.getBrands(token);
        final loadedMembers = await membersFuture;
        final loadedBrands = await brandsFuture;
        final allSizeGroups = await Future.wait(
          loadedBrands.map((brand) => _api.getBrandSizes(brand.id, token)),
        );
        final sizeMap = <int, SizeSummary>{};
        for (final group in allSizeGroups) {
          for (final size in group) {
            sizeMap[size.id] = size;
          }
        }
        _allMembers = loadedMembers;
        _allBrands = loadedBrands;
        _brandNames = {for (final b in loadedBrands) b.id: b.name};
        _memberNames = {for (final m in loadedMembers) m.id: m.name};
        _sizeById = sizeMap;
      }

      final q = _queryController.text.trim();
      final queryParam = q.isEmpty ? null : q;

      final includeMembers =
          _scope == SearchScope.all || _scope == SearchScope.members;
      final includeBrands =
          _scope == SearchScope.all || _scope == SearchScope.brands;
      final includeSizes =
          _scope == SearchScope.all || _scope == SearchScope.sizes;
      final includePurchases =
          _scope == SearchScope.all || _scope == SearchScope.purchases;

      final membersFuture = includeMembers
          ? _api.getMembers(
              widget.familyId,
              token,
              query: queryParam,
              relationship: _selectedRelationship,
            )
          : Future.value(const <FamilyMember>[]);

      final brandsFuture = includeBrands
          ? _api.getBrands(token, query: queryParam)
          : Future.value(const <BrandSummary>[]);

      final purchasesFuture = includePurchases
          ? _api.getPurchases(
              widget.familyId,
              token,
              query: queryParam,
              memberId: _selectedMemberId,
              brandId: _selectedBrandId,
            )
          : Future.value(const <PurchaseSummary>[]);

      Future<List<SizeSummary>> sizesFuture;
      if (includeSizes) {
        final targetBrands = _selectedBrandId != null
            ? _allBrands.where((b) => b.id == _selectedBrandId).toList()
            : _allBrands;
        sizesFuture = Future.wait(
          targetBrands.map(
            (brand) => _api.getBrandSizes(
              brand.id,
              token,
              query: queryParam,
            ),
          ),
        ).then((groups) => groups.expand((g) => g).toList(growable: false));
      } else {
        sizesFuture = Future.value(const <SizeSummary>[]);
      }

      return _SearchResults(
        members: await membersFuture,
        brands: await brandsFuture,
        sizes: await sizesFuture,
        purchases: await purchasesFuture,
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  List<String> get _relationships {
    final values = _allMembers
        .map((m) => m.relationship.trim())
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return values;
  }

  Future<void> _selectMember(FamilyMember member) async {
    final action = await showDialog<_MemberSelectAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(member.name),
        content: Text('Relationship: ${member.relationship}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(_MemberSelectAction.close),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_MemberSelectAction.measurements),
            child: const Text('Measurements'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_MemberSelectAction.sizes),
            child: const Text('Brand sizes'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_MemberSelectAction.notes),
            child: const Text('Notes'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(_MemberSelectAction.members),
            child: const Text('Open members'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _MemberSelectAction.measurements:
        context.go(
          '/family/${widget.familyId}/members/${member.id}/measurements',
        );
        break;
      case _MemberSelectAction.sizes:
        context.go('/family/${widget.familyId}/members/${member.id}/sizes');
        break;
      case _MemberSelectAction.notes:
        context.go('/family/${widget.familyId}/members/${member.id}/notes');
        break;
      case _MemberSelectAction.members:
        context.go('/family/${widget.familyId}/members');
        break;
      case _MemberSelectAction.close:
      case null:
        break;
    }
  }

  Future<void> _selectBrand(BrandSummary brand) async {
    final action = await showDialog<_BrandSelectAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(brand.name),
        content: Text(
          brand.websiteUrl?.isNotEmpty == true
              ? 'Website: ${brand.websiteUrl}'
              : 'Brand saved in catalog.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(_BrandSelectAction.close),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_BrandSelectAction.sizes),
            child: const Text('View sizes'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(_BrandSelectAction.brands),
            child: const Text('Open brands'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _BrandSelectAction.sizes:
        context.go('/family/${widget.familyId}/sizes');
        break;
      case _BrandSelectAction.brands:
        context.go('/family/${widget.familyId}/brands');
        break;
      case _BrandSelectAction.close:
      case null:
        break;
    }
  }

  Future<void> _selectSize(SizeSummary size) async {
    final brandName = _brandNames[size.brandId] ?? 'Brand #${size.brandId}';
    final openSizes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$brandName · ${size.label}'),
        content: Text(
          'Category: ${size.category}\nSize system: ${size.sizeSystem}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Open sizes'),
          ),
        ],
      ),
    );
    if (openSizes == true && mounted) {
      context.go('/family/${widget.familyId}/sizes');
    }
  }

  Future<void> _selectPurchase(PurchaseSummary purchase) async {
    final memberName = _memberNames[purchase.familyMemberId] ??
        'Member #${purchase.familyMemberId}';
    final size = _sizeById[purchase.sizeId];
    final brandName =
        size == null ? '' : (_brandNames[size.brandId] ?? 'Brand #${size.brandId}');
    final priceText = purchase.price == null
        ? 'Not recorded'
        : '${purchase.currencyCode} ${purchase.price!.toStringAsFixed(2)}';
    final openPurchases = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(purchase.productName),
        content: Text(
          [
            'Member: $memberName',
            if (brandName.isNotEmpty) 'Brand: $brandName',
            if (size != null) 'Size: ${size.label} (${size.category})',
            'Purchased on: ${purchase.purchasedOn}',
            'Price: $priceText',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Open purchases'),
          ),
        ],
      ),
    );
    if (openPurchases == true && mounted) {
      context.go('/family/${widget.familyId}/purchases');
    }
  }

  @override
  Widget build(BuildContext context) {
    final relationships = _relationships;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to dashboard',
          onPressed: () => context.go('/family/${widget.familyId}'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Search & filter'),
        actions: [
          IconButton(
            tooltip: 'Refresh search results',
            onPressed: _isSearching
                ? null
                : () => setState(() {
                      _resultsFuture = _runSearch(loadFilterOptions: true);
                    }),
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FamilyFeatureNavigation(
                    familyId: widget.familyId,
                    active: 'search',
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _queryController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _triggerSearch(),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Search members, brands, sizes, purchases',
                              hintText: 'Type a name, brand, size, or product...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _queryController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search text',
                                      onPressed: () {
                                        _queryController.clear();
                                        _triggerSearch();
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final scope in SearchScope.values)
                                ChoiceChip(
                                  label: Text(scope.label),
                                  selected: _scope == scope,
                                  onSelected: (selected) {
                                    if (!selected) return;
                                    setState(() {
                                      _scope = scope;
                                      if (scope != SearchScope.members &&
                                          scope != SearchScope.all) {
                                        _selectedRelationship = null;
                                      }
                                      if (scope != SearchScope.sizes &&
                                          scope != SearchScope.purchases &&
                                          scope != SearchScope.all) {
                                        _selectedBrandId = null;
                                      }
                                      if (scope != SearchScope.purchases &&
                                          scope != SearchScope.all) {
                                        _selectedMemberId = null;
                                      }
                                    });
                                    _triggerSearch();
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              if ((_scope == SearchScope.all ||
                                      _scope == SearchScope.members) &&
                                  relationships.isNotEmpty)
                                SizedBox(
                                  width: 220,
                                  child: DropdownButtonFormField<String?>(
                                    key: ValueKey('rel-$_selectedRelationship'),
                                    initialValue: _selectedRelationship,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Relationship',
                                    ),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('All relationships'),
                                      ),
                                      for (final rel in relationships)
                                        DropdownMenuItem<String?>(
                                          value: rel,
                                          child: Text(rel),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      setState(() => _selectedRelationship = value);
                                      _triggerSearch();
                                    },
                                  ),
                                ),
                              if ((_scope == SearchScope.all ||
                                      _scope == SearchScope.sizes ||
                                      _scope == SearchScope.purchases) &&
                                  _allBrands.isNotEmpty)
                                SizedBox(
                                  width: 220,
                                  child: DropdownButtonFormField<int?>(
                                    key: ValueKey('brand-$_selectedBrandId'),
                                    initialValue: _selectedBrandId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Brand',
                                    ),
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text('All brands'),
                                      ),
                                      for (final brand in _allBrands)
                                        DropdownMenuItem<int?>(
                                          value: brand.id,
                                          child: Text(brand.name),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      setState(() => _selectedBrandId = value);
                                      _triggerSearch();
                                    },
                                  ),
                                ),
                              if ((_scope == SearchScope.all ||
                                      _scope == SearchScope.purchases) &&
                                  _allMembers.isNotEmpty)
                                SizedBox(
                                  width: 220,
                                  child: DropdownButtonFormField<int?>(
                                    key: ValueKey('member-$_selectedMemberId'),
                                    initialValue: _selectedMemberId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Member',
                                    ),
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text('All members'),
                                      ),
                                      for (final member in _allMembers)
                                        DropdownMenuItem<int?>(
                                          value: member.id,
                                          child: Text(member.name),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      setState(() => _selectedMemberId = value);
                                      _triggerSearch();
                                    },
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: _isSearching ? null : _triggerSearch,
                                icon: _isSearching
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.search_rounded),
                                label: const Text('Search'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _isSearching || !_hasActiveFilters
                                    ? null
                                    : _clearFilters,
                                icon: const Icon(Icons.filter_alt_off_rounded),
                                label: const Text('Clear filters'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FutureBuilder<_SearchResults>(
                    future: _resultsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(28),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: FamilygridColors.coral,
                                  size: 38,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Search failed',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  userFacingError(snapshot.error!),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: _triggerSearch,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      final results = snapshot.requireData;
                      if (results.isEmpty) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 38,
                                  color: FamilygridColors.teal,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No matching results found.',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Try a different keyword or clear your filters.',
                                ),
                                if (_hasActiveFilters) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _clearFilters,
                                    icon: const Icon(Icons.filter_alt_off_rounded),
                                    label: const Text('Clear filters'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (results.members.isNotEmpty) ...[
                            _ResultSection(
                              title: 'Family members (${results.members.length})',
                              children: [
                                for (final member in results.members)
                                  ListTile(
                                    leading: const Icon(Icons.person_outline_rounded),
                                    title: Text(member.name),
                                    subtitle: Text(member.relationship),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => _selectMember(member),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (results.brands.isNotEmpty) ...[
                            _ResultSection(
                              title: 'Brands (${results.brands.length})',
                              children: [
                                for (final brand in results.brands)
                                  ListTile(
                                    leading: const Icon(Icons.sell_outlined),
                                    title: Text(brand.name),
                                    subtitle: brand.websiteUrl?.isNotEmpty == true
                                        ? Text(brand.websiteUrl!)
                                        : null,
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => _selectBrand(brand),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (results.sizes.isNotEmpty) ...[
                            _ResultSection(
                              title: 'Sizes (${results.sizes.length})',
                              children: [
                                for (final size in results.sizes)
                                  ListTile(
                                    leading: const Icon(Icons.straighten_rounded),
                                    title: Text(
                                      '${_brandNames[size.brandId] ?? 'Brand #${size.brandId}'} · ${size.label}',
                                    ),
                                    subtitle: Text(
                                      '${size.category} · ${size.sizeSystem}',
                                    ),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => _selectSize(size),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (results.purchases.isNotEmpty)
                            _ResultSection(
                              title: 'Purchases (${results.purchases.length})',
                              children: [
                                for (final purchase in results.purchases)
                                  ListTile(
                                    leading: const Icon(Icons.shopping_bag_outlined),
                                    title: Text(purchase.productName),
                                    subtitle: Text(
                                      '${_memberNames[purchase.familyMemberId] ?? 'Member #${purchase.familyMemberId}'} · ${purchase.purchasedOn}',
                                    ),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => _selectPurchase(purchase),
                                  ),
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _MemberSelectAction { close, measurements, sizes, notes, members }

enum _BrandSelectAction { close, sizes, brands }

class _SearchResults {
  const _SearchResults({
    required this.members,
    required this.brands,
    required this.sizes,
    required this.purchases,
  });

  final List<FamilyMember> members;
  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
  final List<PurchaseSummary> purchases;

  bool get isEmpty =>
      members.isEmpty && brands.isEmpty && sizes.isEmpty && purchases.isEmpty;
}

class _ResultSection extends StatelessWidget {
  const _ResultSection({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: FamilygridColors.teal,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}
