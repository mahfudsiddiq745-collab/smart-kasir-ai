import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Menjalankan [onPressed] saat F8 ditekan, hanya jika halaman atau
/// dialog tempat widget ini berada sedang paling depan.
class F8Shortcut extends StatefulWidget {
  const F8Shortcut({super.key, required this.onPressed, required this.child});

  final VoidCallback onPressed;
  final Widget child;

  @override
  State<F8Shortcut> createState() => _F8ShortcutState();
}

class _F8ShortcutState extends State<F8Shortcut> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handle);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handle);
    super.dispose();
  }

  bool _handle(KeyEvent event) {
    // Tombol yang ditahan (KeyRepeatEvent) diabaikan.
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.f8) {
      return false;
    }
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    widget.onPressed();
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
