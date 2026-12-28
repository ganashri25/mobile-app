import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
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
  late Future<FamilyScreenData> _familyData;
  bool _isAddingMember = false;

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
      final members = _api.getMembers(widget.familyId, token);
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
      _familyData = _loadFamilyData();
    });
  }

  Future<void> _addMember() async {
    final draft = await showDialog<FamilyMemberDraft>(
      context: context,
      builder: (context) => const _AddMemberDialog(),
    );
    if (draft == null || !mounted) return;

    final token = authController.token;
    if (token == null) return;
    setState(() => _isAddingMember = true);
    try {
      await _api.addMember(
        widget.familyId,
        token,
        name: draft.name,
        relationship: draft.relationship,
      );
      if (!mounted) return;
      _reload();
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
          SnackBar(content: Text('Could not add family member: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingMember = false);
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
                Text('Could not securely clear the saved session: $error')),
      );
    }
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
        title: const Text('Family space'),
        actions: [
          IconButton(
            tooltip: 'Refresh family members',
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth > 700 ? 32.0 : 20.0;
            return FutureBuilder<FamilyScreenData>(
              future: _familyData,
              builder: (context, snapshot) {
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
                              message: snapshot.error.toString(),
                              onRetry: _reload,
                            )
                          else if ((snapshot.data!.members).isEmpty)
                            const _StatusCard(
                              icon: Icons.people_alt_rounded,
                              iconColor: FamilygridColors.teal,
                              title: 'Your space is ready for its people.',
                              message: 'There aren’t any members here yet.',
                            )
                          else
                            _MembersPanel(members: snapshot.data!.members),
                          if (snapshot.hasData) ...[
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _isAddingMember ? null : _addMember,
                              icon: _isAddingMember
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
                                _isAddingMember
                                    ? 'Adding member…'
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
                        fontWeight: FontWeight.w900,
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

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relationship = TextEditingController();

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
        title: const Text('Add a family member'),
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
            child: const Text('Add member'),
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
  const _MembersPanel({required this.members});

  final List<FamilyMember> members;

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
                    fontWeight: FontWeight.w900,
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
                child: _MemberTile(member: member, index: index),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.index});

  final FamilyMember member;
  final int index;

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
              style: const TextStyle(fontWeight: FontWeight.w900),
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
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  member.relationship,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: FamilygridColors.teal,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.check_circle_rounded,
            color: FamilygridColors.teal,
            semanticLabel: 'In your family circle',
          ),
        ],
      ),
    );
  }
}
