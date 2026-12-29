import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../models/family_member.dart';
import '../theme/familygrid_theme.dart';

class MemberMeasurementsScreen extends StatefulWidget {
  const MemberMeasurementsScreen({
    required this.familyId,
    required this.memberId,
    super.key,
  });

  final int familyId;
  final int memberId;

  @override
  State<MemberMeasurementsScreen> createState() =>
      _MemberMeasurementsScreenState();
}

class _MemberMeasurementsScreenState extends State<MemberMeasurementsScreen> {
  final FamilyApi _api = FamilyApi();
  late Future<MemberMeasurementsData> _data;
  List<MeasurementSummary>? _measurements;
  bool _isSaving = false;
  int? _deletingMeasurementId;

  @override
  void initState() {
    super.initState();
    _data = _loadData();
  }

  Future<MemberMeasurementsData> _loadData() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before opening family measurements.');
    }
    try {
      final memberFuture =
          _api.getMember(widget.familyId, widget.memberId, token);
      final measurementsFuture =
          _api.getMeasurements(widget.familyId, widget.memberId, token);
      return MemberMeasurementsData(
        member: await memberFuture,
        measurements: _sortNewestFirst(await measurementsFuture),
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  List<MeasurementSummary> _sortNewestFirst(
    List<MeasurementSummary> measurements,
  ) {
    final sorted = [...measurements];
    sorted.sort((left, right) {
      final byDate = DateTime.parse(right.measuredAt)
          .compareTo(DateTime.parse(left.measuredAt));
      return byDate != 0 ? byDate : right.id.compareTo(left.id);
    });
    return sorted;
  }

  void _reload() {
    setState(() {
      _measurements = null;
      _data = _loadData();
    });
  }

  Future<void> _addMeasurement() async {
    final draft = await showDialog<MeasurementDraft>(
      context: context,
      builder: (context) => const _MeasurementDialog(),
    );
    if (draft == null || !mounted) return;
    await _saveMeasurement(draft);
  }

  Future<void> _editMeasurement(MeasurementSummary measurement) async {
    final draft = await showDialog<MeasurementDraft>(
      context: context,
      builder: (context) => _MeasurementDialog(measurement: measurement),
    );
    if (draft == null || !mounted) return;
    await _saveMeasurement(draft, measurement: measurement);
  }

  Future<void> _saveMeasurement(
    MeasurementDraft draft, {
    MeasurementSummary? measurement,
  }) async {
    final token = authController.token;
    if (token == null) return;
    setState(() => _isSaving = true);
    try {
      final saved = measurement == null
          ? await _api.addMeasurement(
              widget.familyId,
              widget.memberId,
              token,
              measurementType: draft.measurementType,
              value: draft.value,
              unit: draft.unit,
              measuredAt: draft.measuredAt,
            )
          : await _api.updateMeasurement(
              widget.familyId,
              widget.memberId,
              measurement.id,
              token,
              measurementType: draft.measurementType,
              value: draft.value,
              unit: draft.unit,
              measuredAt: draft.measuredAt,
            );
      final current = _measurements ?? (await _data).measurements;
      if (!mounted) return;
      setState(() {
        _measurements = _sortNewestFirst([
          for (final item in current)
            if (item.id != saved.id) item,
          saved,
        ]);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            measurement == null ? 'Measurement added.' : 'Measurement updated.',
          ),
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
                fallback: 'Could not save this measurement. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteMeasurement(MeasurementSummary measurement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete measurement?'),
        content: Text(
          'Delete ${measurement.measurementType} (${measurement.value} ${measurement.unit})?',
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
    setState(() => _deletingMeasurementId = measurement.id);
    try {
      await _api.deleteMeasurement(
        widget.familyId,
        widget.memberId,
        measurement.id,
        token,
      );
      if (!mounted) return;
      final current = _measurements ?? (await _data).measurements;
      if (!mounted) return;
      setState(() {
        _measurements = current
            .where((item) => item.id != measurement.id)
            .toList(growable: false);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Measurement deleted.')),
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
                fallback: 'Could not delete this measurement. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deletingMeasurementId = null);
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
        leading: IconButton(
          tooltip: 'Back to family members',
          onPressed: () => context.go('/family/${widget.familyId}/members'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Measurements'),
        actions: [
          IconButton(
            tooltip: 'Refresh measurements',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<MemberMeasurementsData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _MeasurementsError(
                message: userFacingError(snapshot.error!),
                onRetry: _reload,
              );
            }
            final data = snapshot.data!;
            final measurements = _measurements ?? data.measurements;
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
                          _MeasurementsHeading(member: data.member),
                          const SizedBox(height: 18),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${measurements.length} ${measurements.length == 1 ? 'measurement' : 'measurements'}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ),
                                      FilledButton.icon(
                                        onPressed: _isSaving ||
                                                _deletingMeasurementId != null
                                            ? null
                                            : _addMeasurement,
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('Add'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  if (measurements.isEmpty)
                                    Text(
                                      'No measurements saved yet. Add the first one for ${data.member.name}.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    )
                                  else
                                    ...List.generate(
                                      measurements.length,
                                      (index) => Padding(
                                        padding: EdgeInsets.only(
                                          bottom:
                                              index == measurements.length - 1
                                                  ? 0
                                                  : 10,
                                        ),
                                        child: _MeasurementTile(
                                          measurement: measurements[index],
                                          isBusy: _isSaving ||
                                              _deletingMeasurementId != null,
                                          isDeleting: _deletingMeasurementId ==
                                              measurements[index].id,
                                          onEdit: () => _editMeasurement(
                                            measurements[index],
                                          ),
                                          onDelete: () => _deleteMeasurement(
                                            measurements[index],
                                          ),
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

class MemberMeasurementsData {
  const MemberMeasurementsData({
    required this.member,
    required this.measurements,
  });

  final FamilyMember member;
  final List<MeasurementSummary> measurements;
}

class MeasurementDraft {
  const MeasurementDraft({
    required this.measurementType,
    required this.value,
    required this.unit,
    required this.measuredAt,
  });

  final String measurementType;
  final double value;
  final String unit;
  final DateTime measuredAt;
}

class _MeasurementsHeading extends StatelessWidget {
  const _MeasurementsHeading({required this.member});

  final FamilyMember member;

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
                  'FAMILY MEASUREMENTS',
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
                  'Measurements for ${member.relationship.toLowerCase()}.',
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
              Icons.straighten_rounded,
              color: FamilygridColors.deepNavy,
              size: 29,
            ),
          ),
        ],
      ),
    );
  }
}

class _MeasurementTile extends StatelessWidget {
  const _MeasurementTile({
    required this.measurement,
    required this.isBusy,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });

  final MeasurementSummary measurement;
  final bool isBusy;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _dateLabel(String timestamp) {
    final date = DateTime.parse(timestamp).toLocal();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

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
          Row(
            children: [
              Expanded(
                child: Text(
                  measurement.measurementType,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              Text(
                '${measurement.value} ${measurement.unit}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: FamilygridColors.teal,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Measured ${_dateLabel(measurement.measuredAt)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (measurement.note != null && measurement.note!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(measurement.note!,
                style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 9),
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
                icon: isDeleting
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline_rounded),
                label: Text(isDeleting ? 'Deleting…' : 'Delete'),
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

class _MeasurementsError extends StatelessWidget {
  const _MeasurementsError({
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
                    'We couldn’t load measurements.',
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

class _MeasurementDialog extends StatefulWidget {
  const _MeasurementDialog({this.measurement});

  final MeasurementSummary? measurement;

  @override
  State<_MeasurementDialog> createState() => _MeasurementDialogState();
}

class _MeasurementDialogState extends State<_MeasurementDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _type;
  late final TextEditingController _value;
  late final TextEditingController _unit;
  late DateTime _measuredAt;
  String? _valueError;

  @override
  void initState() {
    super.initState();
    final measurement = widget.measurement;
    _type = TextEditingController(text: measurement?.measurementType ?? '');
    _value = TextEditingController(
      text: measurement == null ? '' : measurement.value.toString(),
    );
    _unit = TextEditingController(text: measurement?.unit ?? '');
    _measuredAt = measurement == null
        ? DateTime.now()
        : DateTime.parse(measurement.measuredAt).toLocal();
  }

  @override
  void dispose() {
    _type.dispose();
    _value.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _measuredAt,
      firstDate: DateTime(1900),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (selected != null) {
      setState(() => _measuredAt = selected);
    }
  }

  String _dateLabel() {
    final month = _measuredAt.month.toString().padLeft(2, '0');
    final day = _measuredAt.day.toString().padLeft(2, '0');
    return '${_measuredAt.year}-$month-$day';
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final value = double.tryParse(_value.text.trim());
    if (value == null || !value.isFinite || value <= 0 || value >= 1000000000) {
      setState(() => _valueError = 'Enter a value greater than zero.');
      return;
    }
    Navigator.of(context).pop(
      MeasurementDraft(
        measurementType: _type.text.trim(),
        value: value,
        unit: _unit.text.trim(),
        measuredAt: _measuredAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          widget.measurement == null ? 'Add a measurement' : 'Edit measurement',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _type,
                  autofocus: true,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Measurement',
                    hintText: 'For example, height',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a measurement type.'
                      : null,
                ),
                TextFormField(
                  controller: _value,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Value',
                    errorText: _valueError,
                  ),
                  onChanged: (_) {
                    if (_valueError != null) {
                      setState(() => _valueError = null);
                    }
                  },
                  validator: (value) {
                    final parsed = double.tryParse(value?.trim() ?? '');
                    return parsed == null || !parsed.isFinite || parsed <= 0
                        ? 'Enter a value greater than zero.'
                        : null;
                  },
                ),
                TextFormField(
                  controller: _unit,
                  maxLength: 24,
                  textCapitalization: TextCapitalization.none,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    hintText: 'cm, kg, in…',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a unit.'
                      : null,
                ),
                const SizedBox(height: 8),
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date measured'),
                  child: InkWell(
                    onTap: _pickDate,
                    child: Row(
                      children: [
                        Expanded(child: Text(_dateLabel())),
                        const Icon(Icons.calendar_month_rounded),
                      ],
                    ),
                  ),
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
            child: Text(
              widget.measurement == null ? 'Save measurement' : 'Save changes',
            ),
          ),
        ],
      );
}
