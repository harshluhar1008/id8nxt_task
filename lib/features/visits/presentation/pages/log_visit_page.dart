import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/providers/location_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';
import 'package:id8nxt_task/features/visits/presentation/cubit/log_visit_cubit.dart';

/// Screen 2: log one visit.
class LogVisitPage extends StatefulWidget {
  const LogVisitPage({super.key});

  @override
  State<LogVisitPage> createState() => _LogVisitPageState();
}

class _LogVisitPageState extends State<LogVisitPage> {
  final _formKey = GlobalKey<FormState>();
  final _shopController = TextEditingController();
  final _noteController = TextEditingController();

  /// When the agent was at the shop. Starts at now; can be changed, but not
  /// to a time in the future.
  DateTime _visitedAt = _toMinute(DateTime.now());

  static DateTime _toMinute(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _visitedAt,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now,
      helpText: 'Visit date',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_visitedAt),
      helpText: 'Visit time',
    );
    if (time == null || !mounted) return;
    var picked = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (picked.isAfter(DateTime.now())) {
      picked = _toMinute(DateTime.now());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A visit can’t be in the future.')),
      );
    }
    setState(() => _visitedAt = picked);
  }

  VisitOutcome? _outcome;
  String? _photoPath;
  bool _picking = false;
  bool _saved = false;

  final _scroll = ScrollController();

  GeoPoint? _location;
  bool _locating = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    // Read the position as soon as the form opens: the agent is at the shop.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _readLocation();
    });
  }

  Future<void> _readLocation() async {
    final gps = context.read<LocationProvider?>();
    if (gps == null) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final point = await gps.current();
      if (mounted) setState(() => _location = point);
    } catch (e) {
      if (mounted) {
        setState(
          () => _locationError = e is LocationException
              ? e.message
              : 'Could not get location',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  void dispose() {
    _shopController.dispose();
    _noteController.dispose();
    _scroll.dispose();
    // Form left without saving: the copied photo belongs to no visit.
    if (!_saved) _deletePhoto(_photoPath);
    super.dispose();
  }

  void _deletePhoto(String? path) {
    if (path == null) return;
    File(path).delete().ignore();
  }

  Future<void> _pickPhoto(PhotoProvider photos, PhotoSource source) async {
    setState(() => _picking = true);
    try {
      final path = await photos.pick(source);
      if (!mounted) {
        _deletePhoto(path);
        return;
      }
      if (path != null) {
        _deletePhoto(_photoPath); // replacing the earlier one
        setState(() => _photoPath = path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == PhotoSource.camera
                ? 'Could not open the camera. Check the camera permission.'
                : 'Could not open the gallery. Check the photos permission.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removePhoto() {
    _deletePhoto(_photoPath);
    setState(() => _photoPath = null);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      // The required fields are at the top; the agent may have scrolled
      // down to Save. Bring the error messages into view.
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      return;
    }
    context.read<LogVisitCubit>().submit(
      shopName: _shopController.text,
      outcome: _outcome!,
      note: _noteController.text,
      photoPath: _photoPath,
      location: _location,
      visitedAt: _visitedAt,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LogVisitCubit, LogVisitState>(
      listener: (context, state) {
        if (state.status == LogVisitStatus.success) {
          _saved = true;
          Navigator.of(context).pop(_visitedAt);
        } else if (state.status == LogVisitStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.error ?? 'Could not save')),
          );
        }
      },
      builder: (context, state) {
        final submitting = state.status == LogVisitStatus.submitting;
        final photos = context.read<PhotoProvider?>();
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Add Visit'),
            // Same as Cancel: nothing is saved.
            leading: BackButton(
              key: const Key('back-button'),
              onPressed: submitting ? null : () => Navigator.of(context).pop(),
            ),
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                const _Label('Shop name', required: true),
                TextFormField(
                  key: const Key('shop-field'),
                  controller: _shopController,
                  enabled: !submitting,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Patel Kirana Store',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter the shop name'
                      : null,
                ),
                const _Label('Outcome', required: true),
                DropdownButtonFormField<VisitOutcome>(
                  key: const Key('outcome-field'),
                  initialValue: _outcome,
                  hint: const Text('Select option'),
                  icon: const Icon(Icons.keyboard_arrow_down),
                  items: [
                    for (final o in VisitOutcome.values)
                      DropdownMenuItem(value: o, child: Text(o.label)),
                  ],
                  onChanged: submitting
                      ? null
                      : (o) => setState(() => _outcome = o),
                  validator: (o) => o == null ? 'Choose an outcome' : null,
                ),
                const _Label('Date/Time', required: true),
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Color(0xFFCED4DC)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: InkWell(
                    key: const Key('datetime-field'),
                    borderRadius: BorderRadius.circular(6),
                    onTap: submitting ? null : _pickDateTime,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.edit_calendar_outlined, size: 18),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              formatDateTime(_visitedAt),
                              key: const Key('datetime-text'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (photos != null) ...[
                  _Label('Photo (${_photoPath == null ? 0 : 1}/1)'),
                  if (_photoPath != null)
                    _PhotoPreview(
                      path: _photoPath!,
                      onRemove: submitting ? null : _removePhoto,
                    ),
                  if (_photoPath != null) const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _PhotoButton(
                          key: const Key('camera-button'),
                          icon: Icons.photo_camera_outlined,
                          label: _photoPath == null ? 'Camera' : 'Retake',
                          onPressed: submitting || _picking
                              ? null
                              : () => _pickPhoto(photos, PhotoSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PhotoButton(
                          key: const Key('gallery-button'),
                          icon: Icons.photo_library_outlined,
                          label: 'Gallery',
                          onPressed: submitting || _picking
                              ? null
                              : () => _pickPhoto(photos, PhotoSource.gallery),
                        ),
                      ),
                    ],
                  ),
                ],
                if (context.read<LocationProvider?>() != null) ...[
                  const _Label('Location'),
                  _LocationRow(
                    location: _location,
                    locating: _locating,
                    error: _locationError,
                    onRefresh: submitting || _locating ? null : _readLocation,
                  ),
                ],
                const _Label('Notes'),
                TextFormField(
                  key: const Key('note-field'),
                  controller: _noteController,
                  enabled: !submitting,
                  minLines: 4,
                  maxLines: 6,
                ),
                const SizedBox(height: 6),
                Text(
                  'e.g. order details, stock levels, next follow-up',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('save-button'),
                  onPressed: submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  key: const Key('cancel-button'),
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB8BEC6),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: const Text('Cancel', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(height: 12),
                Text(
                  "Saved on this phone first. If it can't be sent, "
                  'tap Sync later.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Amber uppercase field label, with a * when the field is required.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text.rich(
        TextSpan(
          text: text.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.accent,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          children: [
            if (required)
              const TextSpan(
                text: '*',
                style: TextStyle(color: Colors.black87),
              ),
          ],
        ),
      ),
    );
  }
}

class _PhotoButton extends StatelessWidget {
  const _PhotoButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF4A9BEA),
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}

/// The chosen shop-front photo, with a button to remove it.
class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.path, required this.onRemove});

  final String path;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(
            File(path),
            key: const Key('photo-preview'),
            height: 180,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              height: 180,
              color: const Color(0xFFE9ECF0),
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined, size: 40),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: IconButton.filled(
            key: const Key('remove-photo'),
            tooltip: 'Remove photo',
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 18),
            style: IconButton.styleFrom(backgroundColor: Colors.black54),
          ),
        ),
      ],
    );
  }
}

/// "📍 21.170240, 72.831062  ⟳", or "Getting location…", or the error.
class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.location,
    required this.locating,
    required this.error,
    required this.onRefresh,
  });

  final GeoPoint? location;
  final bool locating;
  final String? error;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final Widget text;
    if (locating) {
      text = const Text('Getting location…', key: Key('location-text'));
    } else if (location != null) {
      text = Text(
        location!.label,
        key: const Key('location-text'),
        style: const TextStyle(fontWeight: FontWeight.w500),
      );
    } else {
      text = Text(
        error ?? 'No location yet',
        key: const Key('location-text'),
        style: const TextStyle(color: AppTheme.failedColor, fontSize: 13),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFCED4DC)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(
            location != null ? Icons.location_on : Icons.location_off_outlined,
            color: location != null ? AppTheme.primary : AppTheme.muted,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: text),
          locating
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  key: const Key('refresh-location'),
                  tooltip: 'Get location again',
                  onPressed: onRefresh,
                  icon: const Icon(Icons.my_location),
                ),
        ],
      ),
    );
  }
}
