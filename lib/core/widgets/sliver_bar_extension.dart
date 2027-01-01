import 'dart:math';

import 'package:flutter/widgets.dart';

/// [child] at the top of a list, looking like part of the top bar: it has the
/// bar's [color] and scrolls away with the list.
///
/// An iPhone's list can be pulled down past its start, which would open a gap
/// between the two. This fills it, whatever its height.
class SliverBarExtension extends StatelessWidget {
  final Color color;
  final Widget child;

  const SliverBarExtension({
    super.key,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      // How far the list is pulled down: the first sliver's overlap is negative
      // then.
      final gap = max(0.0, -constraints.overlap);
      return SliverToBoxAdapter(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -gap,
              left: 0,
              right: 0,
              bottom: 0,
              child: ColoredBox(color: color),
            ),
            child,
          ],
        ),
      );
    },
  );
}
