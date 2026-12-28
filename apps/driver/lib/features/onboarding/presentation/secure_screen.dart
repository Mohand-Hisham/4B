import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Blocks screenshots, recordings and the preview in recent apps while [child]
/// is open. `MainActivity` does the work.
class SecureScreen extends StatefulWidget {
  const SecureScreen({required this.child, super.key});

  final Widget child;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  static const _channel = MethodChannel('fourb/secure_screen');

  /// Pages lie on top of each other, so the last one to close ends it.
  static var _open = 0;

  @override
  void initState() {
    super.initState();
    if (++_open == 1) unawaited(_set(true));
  }

  @override
  void dispose() {
    if (--_open == 0) unawaited(_set(false));
    super.dispose();
  }

  static Future<void> _set(bool secure) async {
    try {
      await _channel.invokeMethod<void>('set', secure);
    } on MissingPluginException {
      // Only Android has this.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
