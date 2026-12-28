import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';

enum FamilyFeature {
  members('Family members', 'members'),
  sizes('Saved sizes', 'sizes'),
  brands('Brands', 'brands'),
  purchases('Purchases', 'purchases');

  const FamilyFeature(this.label, this.path);

  final String label;
  final String path;
}

class FamilyFeatureNavigation extends StatelessWidget {
  const FamilyFeatureNavigation({
    required this.familyId,
    required this.active,
    super.key,
  });

  final int familyId;
  final String active;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => context.go('/family/$familyId'),
            icon: const Icon(Icons.dashboard_outlined),
            label: const Text('Overview'),
          ),
          for (final feature in FamilyFeature.values)
            OutlinedButton.icon(
              onPressed: active == feature.path
                  ? null
                  : () => context.go('/family/$familyId/${feature.path}'),
              icon: Icon(_featureIcon(feature)),
              label: Text(feature.label),
            ),
        ],
      );
}

IconData _featureIcon(FamilyFeature feature) => switch (feature) {
      FamilyFeature.members => Icons.people_alt_outlined,
      FamilyFeature.sizes => Icons.straighten_rounded,
      FamilyFeature.brands => Icons.sell_outlined,
      FamilyFeature.purchases => Icons.shopping_bag_outlined,
    };

class FamilyDashboardScreen extends StatefulWidget {
  const FamilyDashboardScreen({required this.familyId, super.key});

  final int familyId;

  @override
  State<FamilyDashboardScreen> createState() => _FamilyDashboardScreenState();
}

class _FamilyDashboardScreenState extends State<FamilyDashboardScreen> {
  final FamilyApi _api = FamilyApi();
  late Future<FamilyDashboardData> _dashboard;

  @override
  void initState() {
    super.initState();
    _dashboard = _loadDashboard();
  }

  Future<FamilyDashboardData> _loadDashboard() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening a family dashboard.');
    }
    try {
      final familyRequest = _api.getFamily(widget.familyId, token);
      final membersRequest = _api.getMembers(widget.familyId, token);
      final purchasesRequest = _api.getPurchases(widget.familyId, token);
      final brandsRequest = _api.getBrands(token);
      final family = await familyRequest;
      final members = await membersRequest;
      final purchases = await purchasesRequest;
      final brands = await brandsRequest;
      final sizeGroups = await Future.wait(
        brands.map((brand) => _api.getBrandSizes(brand.id, token)),
      );
      return FamilyDashboardData(
        family: family,
        members: members,
        purchases: purchases,
        brands: brands,
        sizes: sizeGroups.expand((group) => group).toList(growable: false),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  void _reload() {
    setState(() => _dashboard = _loadDashboard());
  }

  Future<void> _signOut() async {
    try {
      final warning = await authController.signOut();
      if (!mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warning ?? 'You have signed out.')),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not securely clear the saved session: $error'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Family dashboard'),
          leading: IconButton(
            tooltip: 'Your families',
            onPressed: () => context.go('/family'),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh dashboard',
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Sign out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder<FamilyDashboardData>(
            future: _dashboard,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _DashboardError(
                  message: snapshot.error.toString(),
                  onRetry: _reload,
                );
              }
              final data = snapshot.requireData;
              return LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      constraints.maxWidth > 700 ? 32 : 20,
                      18,
                      constraints.maxWidth > 700 ? 32 : 20,
                      32,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 980),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _DashboardHeading(family: data.family),
                            const SizedBox(height: 18),
                            FamilyFeatureNavigation(
                              familyId: widget.familyId,
                              active: 'dashboard',
                            ),
                            const SizedBox(height: 18),
                            GridView.count(
                              crossAxisCount: columns,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: columns == 1 ? 2.35 : 1.2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              children: [
                                _DashboardFeatureCard(
                                  feature: FamilyFeature.members,
                                  count: data.members.length,
                                  description: 'People in your family space',
                                  familyId: widget.familyId,
                                ),
                                _DashboardFeatureCard(
                                  feature: FamilyFeature.sizes,
                                  count: data.sizes.length,
                                  description: 'Sizes in your saved catalog',
                                  familyId: widget.familyId,
                                ),
                                _DashboardFeatureCard(
                                  feature: FamilyFeature.brands,
                                  count: data.brands.length,
                                  description: 'Brands in your catalog',
                                  familyId: widget.familyId,
                                ),
                                _DashboardFeatureCard(
                                  feature: FamilyFeature.purchases,
                                  count: data.purchases.length,
                                  description: 'Purchases for this family',
                                  familyId: widget.familyId,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            _DashboardMembers(
                              members: data.members,
                              familyId: widget.familyId,
                            ),
                            const SizedBox(height: 14),
                            _DashboardSizes(
                              brands: data.brands,
                              sizes: data.sizes,
                              familyId: widget.familyId,
                            ),
                            const SizedBox(height: 14),
                            _DashboardBrands(
                              brands: data.brands,
                              familyId: widget.familyId,
                            ),
                            const SizedBox(height: 14),
                            _DashboardPurchases(
                              brands: data.brands,
                              members: data.members,
                              purchases: data.purchases,
                              sizes: data.sizes,
                              familyId: widget.familyId,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
}

class FamilyFeatureScreen extends StatefulWidget {
  const FamilyFeatureScreen({
    required this.familyId,
    required this.feature,
    super.key,
  });

  final int familyId;
  final FamilyFeature feature;

  @override
  State<FamilyFeatureScreen> createState() => _FamilyFeatureScreenState();
}

class _FamilyFeatureScreenState extends State<FamilyFeatureScreen> {
  final FamilyApi _api = FamilyApi();
  late Future<FamilyFeatureData> _data;

  @override
  void initState() {
    super.initState();
    _data = _loadFeature();
  }

  Future<FamilyFeatureData> _loadFeature() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening this family feature.');
    }
    try {
      final family = await _api.getFamily(widget.familyId, token);
      switch (widget.feature) {
        case FamilyFeature.brands:
          final brands = await _api.getBrands(token);
          return FamilyFeatureData(family: family, brands: brands);
        case FamilyFeature.sizes:
          final brands = await _api.getBrands(token);
          final groups = await Future.wait(
            brands.map((brand) => _api.getBrandSizes(brand.id, token)),
          );
          return FamilyFeatureData(
            family: family,
            brands: brands,
            sizes: groups.expand((group) => group).toList(growable: false),
          );
        case FamilyFeature.purchases:
          final membersRequest = _api.getMembers(widget.familyId, token);
          final purchasesRequest = _api.getPurchases(widget.familyId, token);
          final brands = await _api.getBrands(token);
          final members = await membersRequest;
          final purchases = await purchasesRequest;
          final groups = await Future.wait(
            brands.map((brand) => _api.getBrandSizes(brand.id, token)),
          );
          return FamilyFeatureData(
            family: family,
            members: members,
            purchases: purchases,
            brands: brands,
            sizes: groups.expand((group) => group).toList(growable: false),
          );
        case FamilyFeature.members:
          throw StateError('Family members use the family members screen.');
      }
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  void _reload() {
    setState(() => _data = _loadFeature());
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.feature.label),
          leading: IconButton(
            tooltip: 'Back to dashboard',
            onPressed: () => context.go('/family/${widget.familyId}'),
            icon: const Icon(Icons.dashboard_outlined),
          ),
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder<FamilyFeatureData>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _DashboardError(
                  message: snapshot.error.toString(),
                  onRetry: _reload,
                );
              }
              final data = snapshot.requireData;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          data.family.name,
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: FamilygridColors.teal,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.feature.label,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 16),
                        FamilyFeatureNavigation(
                          familyId: widget.familyId,
                          active: widget.feature.path,
                        ),
                        const SizedBox(height: 16),
                        if (widget.feature == FamilyFeature.brands)
                          _BrandList(brands: data.brands)
                        else if (widget.feature == FamilyFeature.sizes)
                          _SizeList(brands: data.brands, sizes: data.sizes)
                        else
                          _PurchaseList(
                            brands: data.brands,
                            members: data.members,
                            purchases: data.purchases,
                            sizes: data.sizes,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class FamilyDashboardData {
  const FamilyDashboardData({
    required this.family,
    required this.members,
    required this.purchases,
    required this.brands,
    required this.sizes,
  });

  final FamilySummary family;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
}

class FamilyFeatureData {
  const FamilyFeatureData({
    required this.family,
    this.members = const [],
    this.purchases = const [],
    this.brands = const [],
    this.sizes = const [],
  });

  final FamilySummary family;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
}

class _DashboardHeading extends StatelessWidget {
  const _DashboardHeading({required this.family});

  final FamilySummary family;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: FamilygridColors.cream,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: FamilygridColors.teal.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR HOME BASE',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: FamilygridColors.teal,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    family.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Your people, sizes, favorite brands, and recent purchases in one place.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: FamilygridColors.mint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.dashboard_rounded,
                color: FamilygridColors.deepNavy,
                size: 29,
              ),
            ),
          ],
        ),
      );
}

class _DashboardFeatureCard extends StatelessWidget {
  const _DashboardFeatureCard({
    required this.feature,
    required this.count,
    required this.description,
    required this.familyId,
  });

  final FamilyFeature feature;
  final int count;
  final String description;
  final int familyId;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/family/$familyId/${feature.path}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_featureIcon(feature)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        feature.label,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  '$count',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text(description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}

class _DashboardMembers extends StatelessWidget {
  const _DashboardMembers({
    required this.members,
    required this.familyId,
  });

  final List<FamilyMember> members;
  final int familyId;

  @override
  Widget build(BuildContext context) => _DashboardPanel(
        title: 'Family members',
        kicker: 'YOUR PEOPLE',
        actionLabel: 'View all',
        onAction: () => context.go('/family/$familyId/members'),
        child: members.isEmpty
            ? const Text('There aren’t any members here yet.')
            : Column(
                children: [
                  for (final member in members.take(4))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: FamilygridColors.mint,
                        foregroundColor: FamilygridColors.deepNavy,
                        child: Text(member.name.trim().isEmpty
                            ? '?'
                            : member.name.trim().substring(0, 1).toUpperCase()),
                      ),
                      title: Text(member.name),
                      subtitle: Text(member.relationship),
                    ),
                ],
              ),
      );
}

class _DashboardSizes extends StatelessWidget {
  const _DashboardSizes({
    required this.brands,
    required this.sizes,
    required this.familyId,
  });

  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
  final int familyId;

  @override
  Widget build(BuildContext context) {
    final brandsById = {for (final brand in brands) brand.id: brand.name};
    return _DashboardPanel(
      title: 'Saved sizes',
      kicker: 'SIZE COLLECTION',
      actionLabel: 'View all',
      onAction: () => context.go('/family/$familyId/sizes'),
      child: sizes.isEmpty
          ? const Text('There aren’t any sizes in the catalog yet.')
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in sizes.take(12))
                  Chip(
                    backgroundColor: FamilygridColors.mint.withValues(alpha: 0.45),
                    label: Text('${brandsById[size.brandId] ?? 'Brand'} · ${size.label}'),
                  ),
              ],
            ),
    );
  }
}

class _DashboardBrands extends StatelessWidget {
  const _DashboardBrands({required this.brands, required this.familyId});

  final List<BrandSummary> brands;
  final int familyId;

  @override
  Widget build(BuildContext context) => _DashboardPanel(
        title: 'Brands',
        kicker: 'YOUR LABELS',
        actionLabel: 'View all',
        onAction: () => context.go('/family/$familyId/brands'),
        child: brands.isEmpty
            ? const Text('There aren’t any brands in the catalog yet.')
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final brand in brands.take(8))
                    Chip(
                      backgroundColor: FamilygridColors.mint.withValues(alpha: 0.45),
                      label: Text(brand.name),
                    ),
                ],
              ),
      );
}

class _DashboardPurchases extends StatelessWidget {
  const _DashboardPurchases({
    required this.brands,
    required this.members,
    required this.purchases,
    required this.sizes,
    required this.familyId,
  });

  final List<BrandSummary> brands;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<SizeSummary> sizes;
  final int familyId;

  @override
  Widget build(BuildContext context) => _DashboardPanel(
        title: 'Recent purchases',
        kicker: 'RECENT ACTIVITY',
        actionLabel: 'View all',
        onAction: () => context.go('/family/$familyId/purchases'),
        child: purchases.isEmpty
            ? const Text('There aren’t any purchases to show yet.')
            : _PurchaseRows(
                brands: brands,
                members: members,
                purchases: purchases.take(5).toList(growable: false),
                sizes: sizes,
              ),
      );
}

class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({
    required this.title,
    required this.kicker,
    required this.child,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String kicker;
  final Widget child;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(19),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kicker,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: FamilygridColors.teal,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                        ),
                        const SizedBox(height: 5),
                        Text(title, style: Theme.of(context).textTheme.titleLarge),
                      ],
                    ),
                  ),
                  TextButton(onPressed: onAction, child: Text(actionLabel)),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      );
}

class _BrandList extends StatelessWidget {
  const _BrandList({required this.brands});

  final List<BrandSummary> brands;

  @override
  Widget build(BuildContext context) => _FeaturePanel(
        title: 'Brands (${brands.length})',
        emptyMessage: 'There aren’t any brands in the catalog yet.',
        isEmpty: brands.isEmpty,
        children: [
          for (final brand in brands)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sell_outlined),
              title: Text(brand.name),
              subtitle: brand.websiteUrl == null ? null : Text(brand.websiteUrl!),
            ),
        ],
      );
}

class _SizeList extends StatelessWidget {
  const _SizeList({required this.brands, required this.sizes});

  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;

  @override
  Widget build(BuildContext context) {
    final brandsById = {for (final brand in brands) brand.id: brand.name};
    return _FeaturePanel(
      title: 'Saved sizes (${sizes.length})',
      emptyMessage: 'There aren’t any sizes in the catalog yet.',
      isEmpty: sizes.isEmpty,
      children: [
        for (final size in sizes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.straighten_rounded),
            title: Text(size.label),
            subtitle: Text(
              '${brandsById[size.brandId] ?? 'Brand'} · ${size.category} · ${size.sizeSystem}',
            ),
          ),
      ],
    );
  }
}

class _PurchaseList extends StatelessWidget {
  const _PurchaseList({
    required this.brands,
    required this.members,
    required this.purchases,
    required this.sizes,
  });

  final List<BrandSummary> brands;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<SizeSummary> sizes;

  @override
  Widget build(BuildContext context) => _FeaturePanel(
        title: 'Purchases (${purchases.length})',
        emptyMessage: 'There aren’t any purchases to show yet.',
        isEmpty: purchases.isEmpty,
        children: [
          _PurchaseRows(
            brands: brands,
            members: members,
            purchases: purchases,
            sizes: sizes,
          ),
        ],
      );
}

class _PurchaseRows extends StatelessWidget {
  const _PurchaseRows({
    required this.brands,
    required this.members,
    required this.purchases,
    required this.sizes,
  });

  final List<BrandSummary> brands;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<SizeSummary> sizes;

  @override
  Widget build(BuildContext context) {
    final brandsById = {for (final brand in brands) brand.id: brand.name};
    final membersById = {for (final member in members) member.id: member.name};
    final sizesById = {for (final size in sizes) size.id: size};
    return Column(
      children: [
        for (final purchase in purchases)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.shopping_bag_outlined),
            title: Text(purchase.productName),
            subtitle: Text(
              '${membersById[purchase.familyMemberId] ?? 'Family member'} · '
              '${_purchaseSize(purchase, sizesById, brandsById)} · '
              '${purchase.purchasedOn}',
            ),
            trailing: purchase.price == null
                ? null
                : Text(
                    '${purchase.currencyCode} ${purchase.price!.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
          ),
      ],
    );
  }

  String _purchaseSize(
    PurchaseSummary purchase,
    Map<int, SizeSummary> sizesById,
    Map<int, String> brandsById,
  ) {
    final size = sizesById[purchase.sizeId];
    if (size == null) return 'Size unavailable';
    return '${brandsById[size.brandId] ?? 'Brand'} · ${size.label}';
  }
}

class _FeaturePanel extends StatelessWidget {
  const _FeaturePanel({
    required this.title,
    required this.emptyMessage,
    required this.isEmpty,
    required this.children,
  });

  final String title;
  final String emptyMessage;
  final bool isEmpty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(19),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              if (isEmpty) Text(emptyMessage) else ...children,
            ],
          ),
        ),
      );
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'We couldn’t load this family information.',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(message),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
