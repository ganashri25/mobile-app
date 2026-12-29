import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';
import 'family_dashboard_screen.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({required this.familyId, super.key});

  final int familyId;

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final FamilyApi _api = FamilyApi();
  final TextEditingController _searchController = TextEditingController();
  late Future<FamilyScreenData> _familyData;
  List<FamilyMember>? _members;
  String _activeSearchQuery = '';
  bool _isMutatingMember = false;

  @override
  void initState() {
    super.initState();
    _familyData = _loadFamilyData();
  }

  Future<FamilyScreenData> _loadFamilyData() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening a family space.');
    }
    try {
      final family = _api.getFamily(widget.familyId, token);
      final members = _api.getMembers(
        widget.familyId,
        token,
        query: _activeSearchQuery.isEmpty ? null : _activeSearchQuery,
      );
      return FamilyScreenData(
        family: await family,
        members: await members,
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  void _reload() {
    setState(() {
      _members = null;
      _familyData = _loadFamilyData();
    });
  }

  void _searchMembers() {
    setState(() {
      _activeSearchQuery = _searchController.text.trim();
      _members = null;
      _familyData = _loadFamilyData();
    });
  }

  void _clearMemberSearch() {
    _searchController.clear();
    setState(() {
      _activeSearchQuery = '';
      _members = null;
      _familyData = _loadFamilyData();
    });
  }

  Future<void> _addMember() async {
    final draft = await showDialog<FamilyMemberDraft>(
      context: context,
      builder: (context) => const _MemberDialog(),
    );
    if (draft == null || !mounted) return;

    final token = authController.token;
    if (token == null) return;
    setState(() => _isMutatingMember = true);
    try {
      final member = await _api.addMember(
        widget.familyId,
        token,
        name: draft.name,
        relationship: draft.relationship,
      );
      if (!mounted) return;
      final currentMembers = _members ?? (await _familyData).members;
      if (!mounted) return;
      setState(() => _members = [...currentMembers, member]);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Family member added.')),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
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
                fallback: 'Could not add this family member. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingMember = false);
    }
  }

  Future<void> _viewMember(FamilyMember member) async {
    final token = authController.token;
    if (token == null) return;
    try {
      final details = await _api.getMember(
        widget.familyId,
        member.id,
        token,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(details.name),
          content: Text('Relationship: ${details.relationship}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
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
                fallback: 'Could not load this family member. Please try again.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _editMember(FamilyMember member) async {
    final draft = await showDialog<FamilyMemberDraft>(
      context: context,
      builder: (context) => _MemberDialog(member: member),
    );
    if (draft == null || !mounted) return;
    final token = authController.token;
    if (token == null) return;
    setState(() => _isMutatingMember = true);
    try {
      final updated = await _api.updateMember(
        widget.familyId,
        member.id,
        token,
        name: draft.name,
        relationship: draft.relationship,
      );
      final currentMembers = _members ?? (await _familyData).members;
      if (!mounted) return;
      setState(() {
        _members = currentMembers
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Family member updated.')),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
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
                fallback: 'Could not update this family member. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingMember = false);
    }
  }

  Future<void> _deleteMember(FamilyMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete family member?'),
        content: Text(
          'Delete ${member.name}? Their measurements and purchases will also be removed.',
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
    final previousMembers = _members ?? (await _familyData).members;
    if (!mounted) return;
    setState(() {
      _isMutatingMember = true;
      _members = previousMembers
          .where((item) => item.id != member.id)
          .toList(growable: false);
    });
    try {
      await _api.deleteMember(widget.familyId, member.id, token);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Family member deleted.')),
      );
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _members = previousMembers);
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _members = previousMembers);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingError(
                error,
                fallback: 'Could not delete this family member. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutatingMember = false);
    }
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
            content:
                Text(
                  userFacingError(
                    error,
                    fallback: 'Could not clear the saved session. Please try again.',
                  ),
                )),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to dashboard',
          onPressed: () => context.go('/family/${widget.familyId}'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Family space'),
        actions: [
          IconButton(
            tooltip: 'Search family space',
            onPressed: () => context.go('/family/${widget.familyId}/search'),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Refresh family members',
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth > 700 ? 32.0 : 20.0;
            return FutureBuilder<FamilyScreenData>(
              future: _familyData,
              builder: (context, snapshot) {
                final members = snapshot.data == null
                    ? null
                    : _members ?? snapshot.data!.members;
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
                          _FamilyHeading(
                            familyName: snapshot.data?.family.name ??
                                'Your family space',
                          ),
                          const SizedBox(height: 20),
                          FamilyFeatureNavigation(
                            familyId: widget.familyId,
                            active: FamilyFeature.members.path,
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 200,
                                      maxWidth: 420,
                                    ),
                                    child: TextField(
                                      controller: _searchController,
                                      textInputAction: TextInputAction.search,
                                      onSubmitted: (_) => _searchMembers(),
                                      decoration: InputDecoration(
                                        labelText: 'Search members',
                                        hintText: 'Name or relationship...',
                                        prefixIcon:
                                            const Icon(Icons.search_rounded),
                                        suffixIcon: _searchController
                                                    .text.isEmpty &&
                                                _activeSearchQuery.isEmpty
                                            ? null
                                            : IconButton(
                                                tooltip: 'Clear member search',
                                                onPressed: _clearMemberSearch,
                                                icon: const Icon(
                                                    Icons.close_rounded),
                                              ),
                                      ),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    onPressed: _searchMembers,
                                    icon: const Icon(Icons.search_rounded),
                                    label: const Text('Search'),
                                  ),
                                  if (_activeSearchQuery.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: _clearMemberSearch,
                                      icon: const Icon(
                                          Icons.filter_alt_off_rounded),
                                      label: const Text('Clear'),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (snapshot.connectionState ==
                              ConnectionState.waiting)
                            const _StatusCard(
                              icon: Icons.hourglass_top_rounded,
                              iconColor: FamilygridColors.teal,
                              title: 'Bringing your family space together…',
                              message: 'Your people will be right here.',
                            )
                          else if (snapshot.hasError)
                            _ErrorCard(
                              message: userFacingError(snapshot.error!),
                              onRetry: _reload,
                            )
                          else if (members!.isEmpty)
                            _StatusCard(
                              icon: _activeSearchQuery.isEmpty
                                  ? Icons.people_alt_rounded
                                  : Icons.search_off_rounded,
                              iconColor: FamilygridColors.teal,
                              title: _activeSearchQuery.isEmpty
                                  ? 'Your space is ready for its people.'
                                  : 'No matching members found.',
                              message: _activeSearchQuery.isEmpty
                                  ? 'There aren’t any members here yet.'
                                  : 'Try another search term or clear the filter.',
                            )
                          else
                            _MembersPanel(
                              members: members,
                              onView: _isMutatingMember ? null : _viewMember,
                              onMeasurements: _isMutatingMember
                                  ? null
                                  : (member) => context.go(
                                        '/family/${widget.familyId}/members/${member.id}/measurements',
                                      ),
                              onBrandSizes: _isMutatingMember
                                  ? null
                                  : (member) => context.go(
                                        '/family/${widget.familyId}/members/${member.id}/sizes',
                                      ),
                              onNotes: _isMutatingMember
                                  ? null
                                  : (member) => context.go(
                                        '/family/${widget.familyId}/members/${member.id}/notes',
                                      ),
                              onEdit: _isMutatingMember
                                  ? null
                                  : (member) {
                                      if (member.membershipRole != 'owner') {
                                        _editMember(member);
                                      }
                                    },
                              onDelete: _isMutatingMember
                                  ? null
                                  : (member) {
                                      if (member.membershipRole != 'owner') {
                                        _deleteMember(member);
                                      }
                                    },
                            ),
                          if (snapshot.hasData) ...[
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _isMutatingMember ? null : _addMember,
                              icon: _isMutatingMember
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person_add_alt_1_rounded,
                                    ),
                              label: Text(
                                _isMutatingMember
                                    ? 'Saving member…'
                                    : 'Add a family member',
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: FamilygridColors.coral,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Good things grow when you’re together.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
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

class _FamilyHeading extends StatelessWidget {
  const _FamilyHeading({required this.familyName});

  final String familyName;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  familyName,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 5),
                Text(
                  'The people who make your place home.',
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
              Icons.people_alt_rounded,
              color: FamilygridColors.deepNavy,
              size: 29,
            ),
          ),
        ],
      ),
    );
  }
}

class FamilyScreenData {
  const FamilyScreenData({required this.family, required this.members});

  final FamilySummary family;
  final List<FamilyMember> members;
}

class FamilyMemberDraft {
  const FamilyMemberDraft({required this.name, required this.relationship});

  final String name;
  final String relationship;
}

class _MemberDialog extends StatefulWidget {
  const _MemberDialog({this.member});

  final FamilyMember? member;
  @override
  State<_MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<_MemberDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _relationship;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.member?.name ?? '');
    _relationship =
        TextEditingController(text: widget.member?.relationship ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      FamilyMemberDraft(
        name: _name.text.trim(),
        relationship: _relationship.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.member == null
            ? 'Add a family member'
            : 'Edit family member'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                maxLength: 120,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a name.'
                    : null,
              ),
              TextFormField(
                controller: _relationship,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Relationship'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a relationship.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(widget.member == null ? 'Add member' : 'Save changes'),
          ),
        ],
      );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusIcon(icon: icon, color: iconColor),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  Text(message, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: FamilygridColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: FamilygridColors.coral, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _StatusIcon(
                  icon: Icons.error_outline_rounded,
                  color: FamilygridColors.coral,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'We couldn’t load your family yet.',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        message,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Check that the Familygrid API and PostgreSQL are running, then try again.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const iconForeground = FamilygridColors.deepNavy;
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        icon,
        color: iconForeground,
      ),
    );
  }
}

class _MembersPanel extends StatelessWidget {
  const _MembersPanel({
    required this.members,
    required this.onView,
    required this.onMeasurements,
    required this.onBrandSizes,
    required this.onNotes,
    required this.onEdit,
    required this.onDelete,
  });

  final List<FamilyMember> members;
  final ValueChanged<FamilyMember>? onView;
  final ValueChanged<FamilyMember>? onMeasurements;
  final ValueChanged<FamilyMember>? onBrandSizes;
  final ValueChanged<FamilyMember>? onNotes;
  final ValueChanged<FamilyMember>? onEdit;
  final ValueChanged<FamilyMember>? onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YOUR PEOPLE',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: FamilygridColors.teal,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
            ),
            const SizedBox(height: 7),
            Text(
              '${members.length} ${members.length == 1 ? 'member' : 'members'}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 15),
            ...List.generate(members.length, (index) {
              final member = members[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == members.length - 1 ? 0 : 10,
                ),
                child: _MemberTile(
                  member: member,
                  index: index,
                  onView: onView == null ? null : () => onView!(member),
                  onMeasurements: onMeasurements == null
                      ? null
                      : () => onMeasurements!(member),
                  onBrandSizes:
                      onBrandSizes == null ? null : () => onBrandSizes!(member),
                  onNotes: onNotes == null ? null : () => onNotes!(member),
                  onEdit: onEdit == null ? null : () => onEdit!(member),
                  onDelete: onDelete == null ? null : () => onDelete!(member),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.index,
    required this.onView,
    required this.onMeasurements,
    required this.onBrandSizes,
    required this.onNotes,
    required this.onEdit,
    required this.onDelete,
  });

  final FamilyMember member;
  final int index;
  final VoidCallback? onView;
  final VoidCallback? onMeasurements;
  final VoidCallback? onBrandSizes;
  final VoidCallback? onNotes;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final avatarColor =
        index.isEven ? FamilygridColors.coral : FamilygridColors.mint;
    final initial = member.name.trim().isEmpty
        ? '?'
        : member.name.trim().substring(0, 1).toUpperCase();

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: FamilygridColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: FamilygridColors.deepNavy.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: avatarColor,
            foregroundColor: FamilygridColors.deepNavy,
            child: Text(
              initial,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  member.relationship,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: FamilygridColors.teal,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Member actions',
            enabled: onView != null ||
                onMeasurements != null ||
                onBrandSizes != null ||
                onNotes != null ||
                onEdit != null ||
                onDelete != null,
            onSelected: (action) {
              switch (action) {
                case 'view':
                  onView?.call();
                  break;
                case 'measurements':
                  onMeasurements?.call();
                  break;
                case 'brand-sizes':
                  onBrandSizes?.call();
                  break;
                case 'notes':
                  onNotes?.call();
                  break;
                case 'edit':
                  onEdit?.call();
                  break;
                case 'delete':
                  onDelete?.call();
                  break;
              }
            },
            itemBuilder: (context) => [
              if (onView != null)
                const PopupMenuItem(value: 'view', child: Text('View')),
              if (onMeasurements != null)
                const PopupMenuItem(
                  value: 'measurements',
                  child: Text('Measurements'),
                ),
              if (onBrandSizes != null)
                const PopupMenuItem(
                  value: 'brand-sizes',
                  child: Text('Brand sizes'),
                ),
              if (onNotes != null)
                const PopupMenuItem(
                  value: 'notes',
                  child: Text('Notes'),
                ),
              if (member.membershipRole != 'owner' && onEdit != null)
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (member.membershipRole != 'owner' && onDelete != null)
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
            icon: const Icon(
              Icons.more_vert_rounded,
              semanticLabel: 'Member actions',
            ),
          ),
        ],
      ),
    );
  }
}
