import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:onedistrict/core/services/update_service.dart';
import 'package:onedistrict/features/update/screens/force_update_screen.dart';

/// Checks for app updates on startup and every time the app returns to the
/// foreground. Whenever a newer version is available on the store, a blocking
/// update screen is shown as an overlay ON TOP of the whole app. The app
/// (including the auth session and navigator) stays mounted underneath, so the
/// user is never logged out - they just can't use the app until they update.
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  const ForceUpdateGate({super.key, required this.child});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate>
    with WidgetsBindingObserver {
  bool _forceBlocked = false;
  UpdateInfo? _blockedInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
    }
  }

  Future<void> _check() async {
    // The web can't force a store update the way the installed app does -
    // web users always get the latest deployed version on reload.
    if (kIsWeb) return;
    final result = await UpdateService.checkForUpdate();
    if (!mounted) return;

    if (result.status == UpdateStatus.force) {
      if (!_forceBlocked) {
        setState(() {
          _forceBlocked = true;
          _blockedInfo = result.info;
        });
      }
      return;
    }

    if (_forceBlocked) {
      setState(() {
        _forceBlocked = false;
        _blockedInfo = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_forceBlocked && _blockedInfo != null)
          ForceUpdateScreen(info: _blockedInfo!),
      ],
    );
  }
}
