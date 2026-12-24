import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';

/// 20261224 - A rounded box that holds one part of the screen.
class Panel extends StatelessWidget {
  const Panel(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: panelColor,
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// 20261224 - A small bold title inside a panel.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

/// 20261224 - An icon button for tight rows. Without an action it is disabled.
class SmallButton extends StatelessWidget {
  const SmallButton(this.icon, this.tip, this.onPressed, {super.key});
  final IconData icon;
  final String tip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    icon: Icon(icon, size: 16),
  );
}
