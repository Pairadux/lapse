import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:material_ui/material_ui.dart';

/// How far a study session has come: a bright bar for the cards that are
/// finished, and a dim one behind it for those rated at least once.
class SessionProgressBar extends StatelessWidget {
  final int total;
  final int seen;
  final int finished;

  const SessionProgressBar({
    super.key,
    required this.total,
    required this.seen,
    required this.finished,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: Spacing.xs,
      width: double.infinity,
      color: AppColors.surfaceElevated,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(opacity: 0.35, child: _buildBar(seen)),
          _buildBar(finished),
        ],
      ),
    );
  }

  Widget _buildBar(int count) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: total == 0 ? 0 : (count / total).clamp(0.0, 1.0),
    child: const GradientBox(
      gradient: LinearGradient(
        colors: [AppColors.primary, AppColors.secondary],
      ),
    ),
  );
}
