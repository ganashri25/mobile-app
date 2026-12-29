import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';

class MemberNotesScreen extends StatefulWidget {
  const MemberNotesScreen({
    required this.familyId,
    required this.memberId,
    super.key,
  });

  final int familyId;
  final int memberId;

  @override
  State<MemberNotesScreen> createState() => _MemberNotesScreenState();
}

class _MemberNotesScreenState extends State<MemberNotesScreen> {
  final FamilyApi _api = FamilyApi();
  late Future<MemberNotesData> _data;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _data = _loadData();
  }

  Future<MemberNotesData> _loadData() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening family member notes.');
    }
    try {
      final memberFuture =
          _api.getMember(widget.familyId, widget.memberId, token);
      final notesFuture =
          _api.getMemberNotes(widget.familyId, widget.memberId, token);
      return MemberNotesData(
        member: await memberFuture,
        notes: _sortNewestFirst(await notesFuture),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  List<NoteSummary> _sortNewestFirst(List<NoteSummary> notes) {
    final sorted = [...notes];
    sorted.sort((left, right) {
      final leftDate = DateTime.tryParse(left.updatedAt) ??
          DateTime.tryParse(left.createdAt);
      final rightDate = DateTime.tryParse(right.updatedAt) ??
          DateTime.tryParse(right.createdAt);
      if (leftDate != null && rightDate != null) {
        final byDate = rightDate.compareTo(leftDate);
        if (byDate != 0) return byDate;
      }
      return right.id.compareTo(left.id);
    });
    return sorted;
  }

  void _reload() {
    setState(() {
      _data = _loadData();
    });
  }

  Future<void> _addNote(FamilyMember member) async {
    final body = await showDialog<String>(
      context: context,
      builder: (context) => _NoteEditorDialog(memberName: member.name),
    );
    if (body == null || !mounted) return;
    final token = authController.token;
    if (token == null) return;

    setState(() => _isBusy = true);
    try {
      await _api.addMemberNote(
        widget.familyId,
        widget.memberId,
        token,
        body,
      );
      if (!mounted) return;
      _reload();
      _showMessage('Note added.');
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not add this note. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _viewNote(FamilyMember member, NoteSummary note) async {
    final token = authController.token;
    if (token == null) return;

    setState(() => _isBusy = true);
    NoteSummary freshNote;
    try {
      freshNote = await _api.getNote(widget.familyId, note.id, token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
      if (mounted) setState(() => _isBusy = false);
      return;
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not load this note. Please try again.'),
        );
      }
      if (mounted) setState(() => _isBusy = false);
      return;
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    if (!mounted) return;
    final action = await showDialog<_ViewNoteAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Note for ${member.name}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SelectableText(
                  freshNote.body,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                if (freshNote.updatedAt.isNotEmpty ||
                    freshNote.createdAt.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    _formatTimestampLabel(freshNote),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_ViewNoteAction.delete),
            style: TextButton.styleFrom(
              foregroundColor: FamilygridColors.coral,
            ),
            child: const Text('Delete'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_ViewNoteAction.edit),
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_ViewNoteAction.close),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    switch (action) {
      case _ViewNoteAction.edit:
        await _editNote(member, freshNote);
        break;
      case _ViewNoteAction.delete:
        await _deleteNote(freshNote);
        break;
      case _ViewNoteAction.close:
      case null:
        break;
    }
  }

  Future<void> _editNote(FamilyMember member, NoteSummary note) async {
    final body = await showDialog<String>(
      context: context,
      builder: (context) => _NoteEditorDialog(
        memberName: member.name,
        existingBody: note.body,
      ),
    );
    if (body == null || !mounted) return;
    final token = authController.token;
    if (token == null) return;

    setState(() => _isBusy = true);
    try {
      await _api.updateNote(
        widget.familyId,
        note.id,
        token,
        body,
      );
      if (!mounted) return;
      _reload();
      _showMessage('Note updated.');
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not update this note. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteNote(NoteSummary note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete note?'),
        content: const Text(
          'This will permanently remove this note from the database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: FamilygridColors.coral,
              foregroundColor: FamilygridColors.deepNavy,
            ),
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
      await _api.deleteNote(widget.familyId, note.id, token);
      if (!mounted) return;
      _reload();
      _showMessage('Note deleted.');
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not delete this note. Please try again.'),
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
        title: const Text('Notes'),
        actions: [
          IconButton(
            tooltip: 'Refresh notes',
            onPressed: _isBusy ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<MemberNotesData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _NotesError(
                message: userFacingError(snapshot.error!),
                onRetry: _reload,
              );
            }
            final data = snapshot.data!;
            final notes = data.notes;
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
                          _NotesHeading(member: data.member),
                          const SizedBox(height: 18),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}',
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FilledButton.icon(
                                      onPressed: _isBusy
                                          ? null
                                          : () => _addNote(data.member),
                                      icon: _isBusy
                                          ? const SizedBox.square(
                                              dimension: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.note_add_rounded),
                                      label: const Text('Add note'),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  if (notes.isEmpty)
                                    Text(
                                      'No notes saved yet for ${data.member.name}.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    )
                                  else
                                    ...List.generate(
                                      notes.length,
                                      (index) => Padding(
                                        padding: EdgeInsets.only(
                                          bottom: index == notes.length - 1
                                              ? 0
                                              : 10,
                                        ),
                                        child: _NoteTile(
                                          note: notes[index],
                                          isBusy: _isBusy,
                                          onView: () => _viewNote(
                                            data.member,
                                            notes[index],
                                          ),
                                          onEdit: () => _editNote(
                                            data.member,
                                            notes[index],
                                          ),
                                          onDelete: () =>
                                              _deleteNote(notes[index]),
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

enum _ViewNoteAction { close, edit, delete }

class MemberNotesData {
  const MemberNotesData({
    required this.member,
    required this.notes,
  });

  final FamilyMember member;
  final List<NoteSummary> notes;
}

class _NotesHeading extends StatelessWidget {
  const _NotesHeading({required this.member});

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
                  'MEMBER NOTES',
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
                  'Keep helpful notes for ${member.name} saved securely.',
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
              Icons.sticky_note_2_rounded,
              color: FamilygridColors.deepNavy,
              size: 29,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.isBusy,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  final NoteSummary note;
  final bool isBusy;
  final VoidCallback onView;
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
            note.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          if (note.updatedAt.isNotEmpty || note.createdAt.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _formatTimestampLabel(note),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: isBusy ? null : onView,
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('View'),
              ),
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

class _NotesError extends StatelessWidget {
  const _NotesError({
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
                    'We couldn’t load notes.',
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

class _NoteEditorDialog extends StatefulWidget {
  const _NoteEditorDialog({
    required this.memberName,
    this.existingBody,
  });

  final String memberName;
  final String? existingBody;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _body;

  @override
  void initState() {
    super.initState();
    _body = TextEditingController(text: widget.existingBody ?? '');
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_body.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingBody != null;
    return AlertDialog(
      title: Text(
        isEditing
            ? 'Edit note for ${widget.memberName}'
            : 'Add note for ${widget.memberName}',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: TextFormField(
            controller: _body,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            maxLength: 10000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note',
              hintText: 'Write a note to remember...',
              alignLabelWithHint: true,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter a note.';
              }
              return null;
            },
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
          child: Text(isEditing ? 'Save changes' : 'Save note'),
        ),
      ],
    );
  }
}

String _formatTimestampLabel(NoteSummary note) {
  final isUpdated = note.updatedAt.isNotEmpty &&
      note.createdAt.isNotEmpty &&
      note.updatedAt != note.createdAt;
  final raw = note.updatedAt.isNotEmpty ? note.updatedAt : note.createdAt;
  final parsed = DateTime.tryParse(raw)?.toLocal();
  if (parsed == null) return raw;
  final date =
      '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  final time =
      '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  return isUpdated ? 'Updated $date $time' : 'Created $date $time';
}
