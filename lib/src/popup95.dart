import 'package:flutter/widgets.dart';

import 'globals.dart';
import 'scaffold95.dart';
import 'utils.dart';

/// Opens a popup, usually a [Popup95], without dimming the screen behind it.
///
/// With [barrierDismissible], clicking outside the popup or pressing Esc
/// closes it.
Future<T?> showPopup95<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, __) => builder(context),
  );
}

/// A Windows 95 popup window: a title bar, any content and a row of buttons.
/// It is as tall as it needs to be, and long content scrolls.
class Popup95 extends StatelessWidget {
  const Popup95({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.onClose,
    this.maxWidth = 420,
  });

  final String title;
  final Widget content;

  /// The buttons along the bottom.
  final List<Widget> actions;

  /// Called by the X button. There is no X button if this is null.
  final VoidCallback? onClose;

  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        // Stays above the on-screen keyboard.
        padding: MediaQuery.of(context).viewInsets + const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: DefaultTextStyle(
              style: Flutter95.textStyle,
              child: Elevation95(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WindowHeader95(
                      title: title,
                      forceCloseButton: false,
                      onClosePressed:
                          onClose == null ? null : (_) => onClose!(),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: content,
                      ),
                    ),
                    if (actions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: actions,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
