import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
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
          OutlinedButton.icon(
            onPressed: active == 'search'
                ? null
                : () => context.go('/family/$familyId/search'),
            icon: const Icon(Icons.search_rounded),
            label: const Text('Search'),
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
          content: Text(
            userFacingError(
              error,
              fallback: 'Could not clear the saved session. Please try again.',
            ),
          ),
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
              tooltip: 'Profile',
              onPressed: () => context.go('/profile'),
              icon: const Icon(Icons.person_outline_rounded),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.go('/settings'),
              icon: const Icon(Icons.settings_outlined),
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
                  message: userFacingError(snapshot.error!),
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
          final notesRequest = _api.getNotes(widget.familyId, token);
          final brands = await _api.getBrands(token);
          final members = await membersRequest;
          final purchases = await purchasesRequest;
          final notes = await notesRequest;
          final groups = await Future.wait(
            brands.map((brand) => _api.getBrandSizes(brand.id, token)),
          );
          return FamilyFeatureData(
            family: family,
            members: members,
            purchases: purchases,
            notes: notes,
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
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: [
            IconButton(
              tooltip: 'Search family space',
              onPressed: () => context.go('/family/${widget.familyId}/search'),
              icon: const Icon(Icons.search_rounded),
            ),
            IconButton(
              tooltip: 'Refresh',
              onPressed: _reload,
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
            const SizedBox(width: 8),
          ],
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
                  message: userFacingError(snapshot.error!),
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
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: FamilygridColors.teal,
                                    fontWeight: FontWeight.w600,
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
                          _BrandList(
                            api: _api,
                            brands: data.brands,
                            onUnauthorized: () =>
                                authController.clearExpiredSession(),
                          )
                        else if (widget.feature == FamilyFeature.sizes)
                          _SizeList(
                            api: _api,
                            brands: data.brands,
                            sizes: data.sizes,
                            onUnauthorized: () =>
                                authController.clearExpiredSession(),
                          )
                        else
                          _PurchaseList(
                            api: _api,
                            familyId: widget.familyId,
                            brands: data.brands,
                            members: data.members,
                            purchases: data.purchases,
                            notes: data.notes,
                            sizes: data.sizes,
                            onUnauthorized: () =>
                                authController.clearExpiredSession(),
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
    this.notes = const [],
    this.brands = const [],
    this.sizes = const [],
  });

  final FamilySummary family;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<NoteSummary> notes;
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
                          fontWeight: FontWeight.w600,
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
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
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
                    backgroundColor:
                        FamilygridColors.mint.withValues(alpha: 0.45),
                    label: Text(
                        '${brandsById[size.brandId] ?? 'Brand'} · ${size.label}'),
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
                      backgroundColor:
                          FamilygridColors.mint.withValues(alpha: 0.45),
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
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: FamilygridColors.teal,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1,
                                  ),
                        ),
                        const SizedBox(height: 5),
                        Text(title,
                            style: Theme.of(context).textTheme.titleLarge),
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

class _BrandList extends StatefulWidget {
  const _BrandList({
    required this.api,
    required this.brands,
    required this.onUnauthorized,
  });

  final FamilyApi api;
  final List<BrandSummary> brands;
  final Future<void> Function() onUnauthorized;

  @override
  State<_BrandList> createState() => _BrandListState();
}

class _BrandListState extends State<_BrandList> {
  late List<BrandSummary> _brands;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _brands = List.of(widget.brands);
  }

  @override
  void didUpdateWidget(covariant _BrandList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.brands, widget.brands)) {
      _brands = List.of(widget.brands);
    }
  }

  Future<void> _saveBrand({BrandSummary? existing}) async {
    if (_busy) return;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final formKey = GlobalKey<FormState>();
    final submitted = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add brand' : 'Edit brand'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameController,
            maxLength: 120,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Brand name'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a brand name.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(nameController.text.trim());
              }
            },
            child: Text(existing == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    );
    nameController.dispose();
    if (submitted == null || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      final saved = existing == null
          ? await widget.api.createBrand(token, submitted)
          : await widget.api.updateBrand(existing.id, token, name: submitted);
      if (!mounted) return;
      setState(() {
        if (existing == null) {
          _brands = [..._brands, saved];
        } else {
          _brands = _brands
              .map((item) => item.id == saved.id ? saved : item)
              .toList();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'Brand added.' : 'Brand updated.'),
        ),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not save this brand. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteBrand(BrandSummary brand) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete brand?'),
        content: Text(
          'Permanently delete ${brand.name} and its unused sizes? Brands with recorded purchases cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteBrand(brand.id, token);
      if (!mounted) return;
      setState(() => _brands.removeWhere((item) => item.id == brand.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Brand deleted.')),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not delete this brand. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FeaturePanel(
        title: 'Brands (${_brands.length})',
        emptyMessage: 'There aren’t any brands in the catalog yet.',
        isEmpty: false,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _saveBrand(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add brand'),
            ),
          ),
          const SizedBox(height: 12),
          if (_brands.isEmpty)
            const Text('There aren’t any brands in the catalog yet.')
          else
            for (final brand in _brands)
              ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sell_outlined),
              title: Text(brand.name),
              subtitle:
                  brand.websiteUrl == null ? null : Text(brand.websiteUrl!),
              trailing: Wrap(
                spacing: 4,
                children: [
                  IconButton(
                    tooltip: 'Edit ${brand.name}',
                    onPressed: _busy ? null : () => _saveBrand(existing: brand),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete ${brand.name}',
                    onPressed: _busy ? null : () => _deleteBrand(brand),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ),
        ],
      );
}

class _SizeList extends StatefulWidget {
  const _SizeList({
    required this.api,
    required this.brands,
    required this.sizes,
    required this.onUnauthorized,
  });

  final FamilyApi api;
  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
  final Future<void> Function() onUnauthorized;

  @override
  State<_SizeList> createState() => _SizeListState();
}

class _SizeListState extends State<_SizeList> {
  late List<SizeSummary> _sizes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sizes = List.of(widget.sizes);
  }

  @override
  void didUpdateWidget(covariant _SizeList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sizes, widget.sizes)) {
      _sizes = List.of(widget.sizes);
    }
  }

  Future<void> _saveSize({SizeSummary? existing}) async {
    if (_busy || widget.brands.isEmpty) return;
    int selectedBrandId = existing?.brandId ?? widget.brands.first.id;
    final labelController = TextEditingController(text: existing?.label ?? '');
    final categoryController =
        TextEditingController(text: existing?.category ?? 'clothing');
    final systemController =
        TextEditingController(text: existing?.sizeSystem ?? 'standard');
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add size' : 'Edit size'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (existing == null) ...[
                    DropdownButtonFormField<int>(
                      initialValue: selectedBrandId,
                      decoration: const InputDecoration(labelText: 'Brand'),
                      items: [
                        for (final brand in widget.brands)
                          DropdownMenuItem(
                            value: brand.id,
                            child: Text(brand.name),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedBrandId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: labelController,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Size label'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a size label.'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: categoryController,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Category'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a category.'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: systemController,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Size system'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a size system.'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(context).pop(true);
                }
              },
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );
    final label = labelController.text.trim();
    final category = categoryController.text.trim();
    final sizeSystem = systemController.text.trim();
    labelController.dispose();
    categoryController.dispose();
    systemController.dispose();
    if (confirmed != true || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      final saved = existing == null
          ? await widget.api.createBrandSize(
              selectedBrandId,
              token,
              category: category,
              sizeSystem: sizeSystem,
              label: label,
            )
          : await widget.api.updateBrandSize(
              existing.id,
              token,
              category: category,
              sizeSystem: sizeSystem,
              label: label,
            );
      if (!mounted) return;
      setState(() {
        if (existing == null) {
          _sizes = [..._sizes, saved];
        } else {
          _sizes = _sizes
              .map((item) => item.id == saved.id ? saved : item)
              .toList();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'Size added.' : 'Size updated.'),
        ),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not save this size. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSize(SizeSummary size) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete size?'),
        content: Text(
          'Permanently delete size ${size.label} (${size.category})? Sizes used by purchases cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteBrandSize(size.id, token);
      if (!mounted) return;
      setState(() => _sizes.removeWhere((item) => item.id == size.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Size deleted.')),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not delete this size. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brandsById = {for (final brand in widget.brands) brand.id: brand.name};
    return _FeaturePanel(
      title: 'Saved sizes (${_sizes.length})',
      emptyMessage: 'There aren’t any sizes in the catalog yet.',
      isEmpty: false,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: (_busy || widget.brands.isEmpty) ? null : () => _saveSize(),
            icon: const Icon(Icons.add_rounded),
            label: Text(
              widget.brands.isEmpty ? 'Add a brand first' : 'Add size',
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_sizes.isEmpty)
          const Text('There aren’t any sizes in the catalog yet.')
        else
          for (final size in _sizes)
            ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.straighten_rounded),
            title: Text(size.label),
            subtitle: Text(
              '${brandsById[size.brandId] ?? 'Brand'} · ${size.category} · ${size.sizeSystem}',
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                IconButton(
                  tooltip: 'Edit ${size.label}',
                  onPressed: _busy ? null : () => _saveSize(existing: size),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete ${size.label}',
                  onPressed: _busy ? null : () => _deleteSize(size),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PurchaseList extends StatefulWidget {
  const _PurchaseList({
    required this.api,
    required this.familyId,
    required this.brands,
    required this.members,
    required this.purchases,
    required this.notes,
    required this.sizes,
    required this.onUnauthorized,
  });

  final FamilyApi api;
  final int familyId;
  final List<BrandSummary> brands;
  final List<FamilyMember> members;
  final List<PurchaseSummary> purchases;
  final List<NoteSummary> notes;
  final List<SizeSummary> sizes;
  final Future<void> Function() onUnauthorized;

  @override
  State<_PurchaseList> createState() => _PurchaseListState();
}

class _PurchaseListState extends State<_PurchaseList> {
  late List<PurchaseSummary> _purchases;
  late List<NoteSummary> _notes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _purchases = List.of(widget.purchases);
    _notes = List.of(widget.notes);
  }

  @override
  void didUpdateWidget(covariant _PurchaseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.purchases, widget.purchases)) {
      _purchases = List.of(widget.purchases);
    }
    if (!identical(oldWidget.notes, widget.notes)) {
      _notes = List.of(widget.notes);
    }
  }

  List<NoteSummary> _notesFor(int purchaseId) => _notes
      .where((note) => note.purchaseId == purchaseId)
      .toList(growable: false);

  Future<void> _editPurchase([PurchaseSummary? purchase]) async {
    if (widget.members.isEmpty || widget.sizes.isEmpty || _busy) return;
    final size =
        widget.sizes.where((item) => item.id == purchase?.sizeId).firstOrNull ??
            widget.sizes.first;
    final attachedNotes =
        purchase == null ? const <NoteSummary>[] : _notesFor(purchase.id);
    final draft = await showDialog<_PurchaseDraft>(
      context: context,
      builder: (context) => _PurchaseDialog(
        purchase: purchase,
        members: widget.members,
        brands: widget.brands,
        sizes: widget.sizes,
        initialBrandId: size.brandId,
        note: attachedNotes.firstOrNull?.body ?? '',
        additionalNoteCount:
            attachedNotes.length > 1 ? attachedNotes.length - 1 : 0,
      ),
    );
    if (draft == null || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      final saved = purchase == null
          ? await widget.api.addPurchase(
              widget.familyId,
              token,
              familyMemberId: draft.familyMemberId,
              sizeId: draft.sizeId,
              productName: draft.productName,
              purchasedOn: draft.purchasedOn,
              price: draft.price,
              currencyCode: draft.currencyCode,
            )
          : await widget.api.updatePurchase(
              widget.familyId,
              purchase.id,
              token,
              familyMemberId: draft.familyMemberId,
              sizeId: draft.sizeId,
              productName: draft.productName,
              purchasedOn: draft.purchasedOn,
              price: draft.price,
              currencyCode: draft.currencyCode,
            );
      if (!mounted) return;
      setState(() {
        _purchases = [
          saved,
          ..._purchases.where((item) => item.id != saved.id),
        ];
      });

      final body = draft.note.trim();
      try {
        if (body.isNotEmpty && attachedNotes.isNotEmpty) {
          final updated = await widget.api.updateNote(
            widget.familyId,
            attachedNotes.first.id,
            token,
            body,
          );
          if (!mounted) return;
          setState(() {
            _notes = _notes
                .map((note) => note.id == updated.id ? updated : note)
                .toList(growable: false);
          });
        } else if (body.isNotEmpty) {
          final created = await widget.api.addPurchaseNote(
            widget.familyId,
            saved.id,
            token,
            body,
          );
          if (!mounted) return;
          setState(() => _notes = [created, ..._notes]);
        } else if (attachedNotes.isNotEmpty) {
          await widget.api.deleteNote(
            widget.familyId,
            attachedNotes.first.id,
            token,
          );
          if (!mounted) return;
          setState(() => _notes.removeWhere(
                (note) => note.id == attachedNotes.first.id,
              ));
        }
      } on AuthApiException catch (error) {
        if (error.statusCode == 401) await widget.onUnauthorized();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content:
                    Text('Purchase saved, but note failed: ${error.message}')),
          );
        }
        return;
      } on Exception {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Purchase saved, but the note could not be saved. You can try again.',
              ),
            ),
          );
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                purchase == null ? 'Purchase added.' : 'Purchase updated.'),
          ),
        );
      }
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not save this purchase. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePurchase(PurchaseSummary purchase) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete purchase?'),
        content: Text(
          'Permanently delete ${purchase.productName}? Its attached notes will also be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await widget.api.deletePurchase(widget.familyId, purchase.id, token);
      if (!mounted) return;
      setState(() {
        _purchases.removeWhere((item) => item.id == purchase.id);
        _notes.removeWhere((note) => note.purchaseId == purchase.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase deleted.')),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) await widget.onUnauthorized();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not delete this purchase. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _viewPurchase(PurchaseSummary purchase) async {
    final size =
        widget.sizes.where((item) => item.id == purchase.sizeId).firstOrNull;
    final brand = widget.brands
        .where((item) => item.id == size?.brandId)
        .firstOrNull
        ?.name;
    final member = widget.members
        .where((item) => item.id == purchase.familyMemberId)
        .firstOrNull
        ?.name;
    final attachedNotes = _notesFor(purchase.id);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(purchase.productName),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Brand: ${brand ?? 'Unavailable'}'),
              Text('Size: ${size?.label ?? 'Unavailable'}'),
              Text('Family member: ${member ?? 'Unavailable'}'),
              Text(
                  'Price: ${purchase.currencyCode} ${purchase.price?.toStringAsFixed(2) ?? '—'}'),
              Text('Date: ${purchase.purchasedOn}'),
              const SizedBox(height: 12),
              Text('Notes', style: Theme.of(context).textTheme.titleSmall),
              if (attachedNotes.isEmpty)
                const Text('No notes for this purchase.')
              else
                for (final note in attachedNotes)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(note.body),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brandsById = {
      for (final brand in widget.brands) brand.id: brand.name
    };
    final membersById = {
      for (final member in widget.members) member.id: member.name
    };
    final sizesById = {for (final size in widget.sizes) size.id: size};
    final sortedPurchases = [..._purchases]
      ..sort((left, right) => right.purchasedOn.compareTo(left.purchasedOn));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Purchase History (${_purchases.length})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                FilledButton.icon(
                  onPressed:
                      _busy || widget.members.isEmpty || widget.sizes.isEmpty
                          ? null
                          : () => _editPurchase(),
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (widget.members.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Add a family member before recording a purchase.'),
              ),
            if (widget.sizes.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Add a catalog size before recording a purchase.'),
              ),
            if (sortedPurchases.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                    'There aren’t any purchases to show yet. Add one to start your history.'),
              )
            else
              for (final purchase in sortedPurchases)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.shopping_bag_outlined),
                  title: Text(purchase.productName),
                  subtitle: Text(
                    '${membersById[purchase.familyMemberId] ?? 'Family member'} · '
                    '${_purchaseSize(purchase, sizesById, brandsById)} · '
                    '${purchase.purchasedOn}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (purchase.price != null)
                        Text(
                          '${purchase.currencyCode} ${purchase.price!.toStringAsFixed(2)}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      PopupMenuButton<String>(
                        enabled: !_busy,
                        onSelected: (action) {
                          switch (action) {
                            case 'view':
                              _viewPurchase(purchase);
                              break;
                            case 'edit':
                              _editPurchase(purchase);
                              break;
                            case 'delete':
                              _deletePurchase(purchase);
                              break;
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'view', child: Text('View')),
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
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

class _PurchaseDraft {
  const _PurchaseDraft({
    required this.familyMemberId,
    required this.sizeId,
    required this.productName,
    required this.purchasedOn,
    required this.price,
    required this.currencyCode,
    required this.note,
  });

  final int familyMemberId;
  final int sizeId;
  final String productName;
  final String purchasedOn;
  final double price;
  final String currencyCode;
  final String note;
}

class _PurchaseDialog extends StatefulWidget {
  const _PurchaseDialog({
    required this.purchase,
    required this.members,
    required this.brands,
    required this.sizes,
    required this.initialBrandId,
    required this.note,
    required this.additionalNoteCount,
  });

  final PurchaseSummary? purchase;
  final List<FamilyMember> members;
  final List<BrandSummary> brands;
  final List<SizeSummary> sizes;
  final int initialBrandId;
  final String note;
  final int additionalNoteCount;

  @override
  State<_PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends State<_PurchaseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _product;
  late final TextEditingController _price;
  late final TextEditingController _currency;
  late final TextEditingController _note;
  late int _memberId;
  late int _brandId;
  late int _sizeId;
  late DateTime _purchasedOn;

  @override
  void initState() {
    super.initState();
    final purchase = widget.purchase;
    _product = TextEditingController(text: purchase?.productName ?? '');
    _price = TextEditingController(text: purchase?.price?.toString() ?? '');
    _currency = TextEditingController(text: purchase?.currencyCode ?? 'USD');
    _note = TextEditingController(text: widget.note);
    _memberId = purchase?.familyMemberId ?? widget.members.first.id;
    _brandId = widget.initialBrandId;
    _sizeId = purchase?.sizeId ??
        widget.sizes
            .where((size) => size.brandId == widget.initialBrandId)
            .firstOrNull
            ?.id ??
        widget.sizes.first.id;
    _purchasedOn = purchase == null
        ? DateTime.now()
        : DateTime.parse(purchase.purchasedOn);
  }

  @override
  void dispose() {
    _product.dispose();
    _price.dispose();
    _currency.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _purchasedOn,
      firstDate: DateTime(1900),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (selected != null) setState(() => _purchasedOn = selected);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final parsedPrice = double.tryParse(_price.text.trim());
    if (parsedPrice == null || !parsedPrice.isFinite || parsedPrice < 0) return;
    final month = _purchasedOn.month.toString().padLeft(2, '0');
    final day = _purchasedOn.day.toString().padLeft(2, '0');
    Navigator.of(context).pop(
      _PurchaseDraft(
        familyMemberId: _memberId,
        sizeId: _sizeId,
        productName: _product.text.trim(),
        purchasedOn: '${_purchasedOn.year}-$month-$day',
        price: parsedPrice,
        currencyCode: _currency.text.trim().toUpperCase(),
        note: _note.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          widget.purchase == null ? 'Add purchase' : 'Edit purchase',
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 420,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _product,
                    autofocus: true,
                    maxLength: 200,
                    decoration: const InputDecoration(labelText: 'Product'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a product name.'
                        : null,
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: _memberId,
                    decoration:
                        const InputDecoration(labelText: 'Family member'),
                    items: [
                      for (final member in widget.members)
                        DropdownMenuItem(
                          value: member.id,
                          child: Text(member.name),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _memberId = value);
                    },
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: _brandId,
                    decoration: const InputDecoration(labelText: 'Brand'),
                    items: [
                      for (final brand in widget.brands)
                        if (widget.sizes
                            .any((size) => size.brandId == brand.id))
                          DropdownMenuItem(
                            value: brand.id,
                            child: Text(brand.name),
                          ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      final firstSize = widget.sizes
                          .where((size) => size.brandId == value)
                          .firstOrNull;
                      if (firstSize == null) return;
                      setState(() {
                        _brandId = value;
                        _sizeId = firstSize.id;
                      });
                    },
                  ),
                  DropdownButtonFormField<int>(
                    key: ValueKey(_brandId),
                    initialValue: _sizeId,
                    decoration: const InputDecoration(labelText: 'Size'),
                    items: [
                      for (final size in widget.sizes)
                        if (size.brandId == _brandId)
                          DropdownMenuItem(
                            value: size.id,
                            child: Text(
                              '${size.label} · ${size.category} · ${size.sizeSystem}',
                            ),
                          ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _sizeId = value);
                    },
                  ),
                  TextFormField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Price'),
                    validator: (value) {
                      final parsed = double.tryParse(value?.trim() ?? '');
                      return parsed == null ||
                              !parsed.isFinite ||
                              parsed < 0 ||
                              parsed >= 10000000000
                          ? 'Enter a non-negative price.'
                          : null;
                    },
                  ),
                  TextFormField(
                    controller: _currency,
                    maxLength: 3,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Currency code',
                      hintText: 'USD',
                    ),
                    validator: (value) =>
                        RegExp(r'^[A-Za-z]{3}$').hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Enter a three-letter currency code.',
                  ),
                  const SizedBox(height: 8),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date purchased',
                    ),
                    child: InkWell(
                      onTap: _pickDate,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_purchasedOn.year}-${_purchasedOn.month.toString().padLeft(2, '0')}-${_purchasedOn.day.toString().padLeft(2, '0')}',
                            ),
                          ),
                          const Icon(Icons.calendar_month_rounded),
                        ],
                      ),
                    ),
                  ),
                  TextFormField(
                    controller: _note,
                    maxLength: 10000,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  if (widget.additionalNoteCount > 0)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${widget.additionalNoteCount} other attached '
                        '${widget.additionalNoteCount == 1 ? 'note is' : 'notes are'} preserved.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(
                widget.purchase == null ? 'Save purchase' : 'Save changes'),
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
