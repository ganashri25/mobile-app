import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';

class MemberBrandSizesScreen extends StatefulWidget {
  const MemberBrandSizesScreen({
    required this.familyId,
    required this.memberId,
    super.key,
  });

  final int familyId;
  final int memberId;

  @override
  State<MemberBrandSizesScreen> createState() => _MemberBrandSizesScreenState();
}

class _MemberBrandSizesScreenState extends State<MemberBrandSizesScreen> {
  final FamilyApi _api = FamilyApi();
  late Future<MemberBrandSizesData> _data;
  List<BrandSummary>? _brands;
  List<MemberBrandSizeSummary>? _sizes;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _data = _loadData();
  }

  Future<MemberBrandSizesData> _loadData() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening family brand sizes.');
    }
    try {
      final memberFuture =
          _api.getMember(widget.familyId, widget.memberId, token);
      final brandsFuture = _api.getBrands(token);
      final sizesFuture =
          _api.getMemberBrandSizes(widget.familyId, widget.memberId, token);
      return MemberBrandSizesData(
        member: await memberFuture,
        brands: await brandsFuture,
        sizes: _sortSizes(await sizesFuture),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  List<MemberBrandSizeSummary> _sortSizes(
    List<MemberBrandSizeSummary> sizes,
  ) {
    final sorted = [...sizes];
    sorted.sort((left, right) {
      final brand = left.brandName.toLowerCase().compareTo(
            right.brandName.toLowerCase(),
          );
      if (brand != 0) return brand;
      final category = left.category.compareTo(right.category);
      if (category != 0) return category;
      return left.sizeSystem.compareTo(right.sizeSystem);
    });
    return sorted;
  }

  void _reload() {
    setState(() {
      _brands = null;
      _sizes = null;
      _data = _loadData();
    });
  }

  Future<void> _addBrand(List<BrandSummary> brands) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _BrandNameDialog(),
    );
    if (name == null || !mounted) return;
    final existing = brands.where(
      (brand) => brand.name.toLowerCase() == name.toLowerCase(),
    );
    if (existing.isNotEmpty) {
      await _addSize([...brands], defaultBrandId: existing.first.id);
      return;
    }
    final token = authController.token;
    if (token == null) return;
    setState(() => _isBusy = true);
    try {
      final created = await _api.createBrand(token, name);
      final updatedBrands = [...brands, created];
      if (!mounted) return;
      setState(() => _brands = updatedBrands);
      await _addSize(updatedBrands, defaultBrandId: created.id);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(
            error,
            fallback: 'Could not add this brand. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _addSize(
    List<BrandSummary> brands, {
    int? defaultBrandId,
  }) async {
    if (brands.isEmpty) {
      _showMessage('Add a brand before saving a size.');
      return;
    }
    final draft = await showDialog<MemberBrandSizeDraft>(
      context: context,
      builder: (context) => _MemberBrandSizeDialog(
        brands: brands,
        defaultBrandId: defaultBrandId ?? brands.first.id,
      ),
    );
    if (draft == null || !mounted) return;
    await _saveSize(draft);
  }

  Future<void> _editSize(
    MemberBrandSizeSummary size,
    List<BrandSummary> brands,
  ) async {
    final draft = await showDialog<MemberBrandSizeDraft>(
      context: context,
      builder: (context) => _MemberBrandSizeDialog(
        brands: brands,
        defaultBrandId: size.brandId,
        size: size,
      ),
    );
    if (draft == null || !mounted) return;
    await _saveSize(draft, size: size);
  }

  Future<void> _saveSize(
    MemberBrandSizeDraft draft, {
    MemberBrandSizeSummary? size,
  }) async {
    final token = authController.token;
    if (token == null) return;
    setState(() => _isBusy = true);
    try {
      final saved = size == null
          ? await _api.addMemberBrandSize(
              widget.familyId,
              widget.memberId,
              token,
              brandId: draft.brandId,
              category: draft.category,
              sizeSystem: draft.sizeSystem,
              label: draft.label,
            )
          : await _api.updateMemberBrandSize(
              widget.familyId,
              widget.memberId,
              size.id,
              token,
              brandId: draft.brandId,
              category: draft.category,
              sizeSystem: draft.sizeSystem,
              label: draft.label,
            );
      final current = _sizes ?? (await _data).sizes;
      if (!mounted) return;
      setState(() {
        _sizes = _sortSizes([
          for (final item in current)
            if (item.id != saved.id) item,
          saved,
        ]);
      });
      _showMessage(size == null ? 'Brand size saved.' : 'Brand size updated.');
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(
            error,
            fallback: 'Could not save this brand size. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteSize(MemberBrandSizeSummary size) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete brand size?'),
        content: Text(
          'Delete ${size.brandName} ${size.label} (${size.category}) for this family member?',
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
    setState(() => _isBusy = true);
    try {
      await _api.deleteMemberBrandSize(
        widget.familyId,
        widget.memberId,
        size.id,
        token,
      );
      final current = _sizes ?? (await _data).sizes;
      if (!mounted) return;
      setState(() {
        _sizes =
            current.where((item) => item.id != size.id).toList(growable: false);
      });
      _showMessage('Brand size deleted.');
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(
            error,
            fallback: 'Could not delete this brand size. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to family members',
          onPressed: () => context.go('/family/${widget.familyId}/members'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Brand sizes'),
        actions: [
          IconButton(
            tooltip: 'Refresh brand sizes',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<MemberBrandSizesData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _BrandSizesError(
                message: userFacingError(snapshot.error!),
                onRetry: _reload,
              );
            }
            final data = snapshot.data!;
            final brands = _brands ?? data.brands;
            final sizes = _sizes ?? data.sizes;
            return LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth > 700 ? 32.0 : 20.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    18,
                    horizontalPadding,
                    32,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _BrandSizesHeading(member: data.member),
                          const SizedBox(height: 18),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '${sizes.length} ${sizes.length == 1 ? 'saved size' : 'saved sizes'}',
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: _isBusy
                                            ? null
                                            : () => _addBrand(brands),
                                        icon: const Icon(
                                            Icons.add_business_rounded),
                                        label: const Text('Add brand'),
                                      ),
                                      FilledButton.icon(
                                        onPressed: _isBusy || brands.isEmpty
                                            ? null
                                            : () => _addSize(brands),
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('Add size'),
                                      ),
                                    ],
                                  ),
                                  if (brands.isEmpty) ...[
                                    const SizedBox(height: 10),
                                    const Text(
                                      'Add a brand before saving a member size.',
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  if (sizes.isEmpty)
                                    Text(
                                      'No brand sizes saved yet for ${data.member.name}.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    )
                                  else
                                    ...List.generate(
                                      sizes.length,
                                      (index) => Padding(
                                        padding: EdgeInsets.only(
                                          bottom: index == sizes.length - 1
                                              ? 0
                                              : 10,
                                        ),
                                        child: _BrandSizeTile(
                                          size: sizes[index],
                                          isBusy: _isBusy,
                                          onEdit: () =>
                                              _editSize(sizes[index], brands),
                                          onDelete: () =>
                                              _deleteSize(sizes[index]),
                                        ),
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
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class MemberBrandSizesData {
  const MemberBrandSizesData({
    required this.member,
    required this.brands,
    required this.sizes,
  });

  final FamilyMember member;
  final List<BrandSummary> brands;
  final List<MemberBrandSizeSummary> sizes;
}

class MemberBrandSizeDraft {
  const MemberBrandSizeDraft({
    required this.brandId,
    required this.category,
    required this.sizeSystem,
    required this.label,
  });

  final int brandId;
  final String category;
  final String sizeSystem;
  final String label;
}

class _BrandSizesHeading extends StatelessWidget {
  const _BrandSizesHeading({required this.member});

  final FamilyMember member;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: FamilygridColors.cream,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FamilygridColors.teal.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SAVED BRAND SIZES',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: FamilygridColors.teal,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                ),
                const SizedBox(height: 7),
                Text(
                  member.name,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 5),
                Text(
                  'Keep ${member.name}’s fit handy across brands.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: FamilygridColors.mint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.checkroom_rounded,
              color: FamilygridColors.deepNavy,
              size: 29,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandSizeTile extends StatelessWidget {
  const _BrandSizeTile({
    required this.size,
    required this.isBusy,
    required this.onEdit,
    required this.onDelete,
  });

  final MemberBrandSizeSummary size;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FamilygridColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: FamilygridColors.deepNavy.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            size.brandName,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: FamilygridColors.teal,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
          ),
          const SizedBox(height: 5),
          Text(
            size.label,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 3),
          Text(
            '${size.category} · ${size.sizeSystem}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: isBusy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                onPressed: isBusy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Delete'),
                style: TextButton.styleFrom(
                  foregroundColor: FamilygridColors.coral,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BrandSizesError extends StatelessWidget {
  const _BrandSizesError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: FamilygridColors.coral,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'We couldn’t load brand sizes.',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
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
}

class _BrandNameDialog extends StatefulWidget {
  const _BrandNameDialog();

  @override
  State<_BrandNameDialog> createState() => _BrandNameDialogState();
}

class _BrandNameDialogState extends State<_BrandNameDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add a brand'),
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _name,
            autofocus: true,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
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
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(_name.text.trim());
            },
            child: const Text('Continue'),
          ),
        ],
      );
}

class _MemberBrandSizeDialog extends StatefulWidget {
  const _MemberBrandSizeDialog({
    required this.brands,
    required this.defaultBrandId,
    this.size,
  });

  final List<BrandSummary> brands;
  final int defaultBrandId;
  final MemberBrandSizeSummary? size;

  @override
  State<_MemberBrandSizeDialog> createState() => _MemberBrandSizeDialogState();
}

class _MemberBrandSizeDialogState extends State<_MemberBrandSizeDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _category;
  late final TextEditingController _sizeSystem;
  late final TextEditingController _label;
  late int _brandId;

  @override
  void initState() {
    super.initState();
    final size = widget.size;
    _brandId = size?.brandId ?? widget.defaultBrandId;
    _category = TextEditingController(text: size?.category ?? 'clothing');
    _sizeSystem = TextEditingController(text: size?.sizeSystem ?? 'standard');
    _label = TextEditingController(text: size?.label ?? '');
  }

  @override
  void dispose() {
    _category.dispose();
    _sizeSystem.dispose();
    _label.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      MemberBrandSizeDraft(
        brandId: _brandId,
        category: _category.text.trim(),
        sizeSystem: _sizeSystem.text.trim(),
        label: _label.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title:
            Text(widget.size == null ? 'Add a brand size' : 'Edit brand size'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _brandId,
                  decoration: const InputDecoration(labelText: 'Brand'),
                  items: [
                    for (final brand in widget.brands)
                      DropdownMenuItem(
                        value: brand.id,
                        child: Text(brand.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _brandId = value);
                  },
                ),
                TextFormField(
                  controller: _category,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'clothing',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a category.'
                      : null,
                ),
                TextFormField(
                  controller: _sizeSystem,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Size system',
                    hintText: 'standard',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a size system.'
                      : null,
                ),
                TextFormField(
                  controller: _label,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Size label',
                    hintText: '4T or 110 cm',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a size label.'
                      : null,
                ),
              ],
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
            child: Text(widget.size == null ? 'Save size' : 'Save changes'),
          ),
        ],
      );
}
