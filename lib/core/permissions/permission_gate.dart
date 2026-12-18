import 'package:material_ui/material_ui.dart';

import 'package:id8nxt_task/core/permissions/permission_service.dart';
import 'package:id8nxt_task/core/theme/app_theme.dart';

/// Shows [child] only once camera and location are both allowed. Until
/// then it explains why they're needed and asks for them.
///
/// It checks again whenever the app comes back to the front, so allowing
/// them in Settings and returning opens the app straight away.
class PermissionGate extends StatefulWidget {
  const PermissionGate({super.key, required this.service, required this.child});

  final PermissionService service;
  final Widget child;

  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate>
    with WidgetsBindingObserver {
  Map<AppPermission, PermissionResult>? _status;
  bool _asking = false;
  bool _askedOnce = false;

  bool get _allGranted =>
      _status != null &&
      _status!.values.every((r) => r == PermissionResult.granted);

  bool get _needsSettings =>
      _status?.values.contains(PermissionResult.permanentlyDenied) ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from Settings (or from a system dialog): look again.
    if (state == AppLifecycleState.resumed && !_allGranted && !_asking) {
      _check();
    }
  }

  Future<void> _start() async {
    await _check();
    // First launch: ask right away, no extra tap needed.
    if (!_allGranted && !_needsSettings && !_askedOnce) await _request();
  }

  Future<void> _check() async {
    final status = await widget.service.check();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _request() async {
    setState(() => _asking = true);
    try {
      final status = await widget.service.request();
      if (mounted) setState(() => _status = status);
    } finally {
      _askedOnce = true;
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_allGranted) return widget.child;
    if (_status == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      key: const Key('permission-screen'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(
                Icons.verified_user_outlined,
                size: 64,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 16),
              const Text(
                'Allow camera and location',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Field Visits needs both to log a visit.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted),
              ),
              const SizedBox(height: 24),
              _PermissionRow(
                icon: Icons.photo_camera_outlined,
                title: 'Camera',
                reason: 'To take a photo of the shop front.',
                result: _status![AppPermission.camera]!,
              ),
              const SizedBox(height: 12),
              _PermissionRow(
                icon: Icons.location_on_outlined,
                title: 'Location',
                reason: 'To record where each visit was logged.',
                result: _status![AppPermission.location]!,
              ),
              const Spacer(),
              if (_needsSettings) ...[
                const Text(
                  'A permission was turned off. Open Settings, allow it under '
                  'Permissions, then come back.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.muted),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton(
                key: const Key('permission-button'),
                onPressed: _asking
                    ? null
                    : _needsSettings
                    ? widget.service.openSettings
                    : _request,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(_needsSettings ? 'Open Settings' : 'Allow'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.reason,
    required this.result,
  });

  final IconData icon;
  final String title;
  final String reason;
  final PermissionResult result;

  @override
  Widget build(BuildContext context) {
    final granted = result == PermissionResult.granted;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFCED4DC)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  reason,
                  style: const TextStyle(fontSize: 13, color: AppTheme.muted),
                ),
              ],
            ),
          ),
          Icon(
            granted ? Icons.check_circle : Icons.cancel_outlined,
            key: Key('$title-${granted ? 'allowed' : 'missing'}'),
            color: granted ? AppTheme.syncedColor : AppTheme.failedColor,
          ),
        ],
      ),
    );
  }
}
