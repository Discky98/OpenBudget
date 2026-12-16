import 'package:flutter/material.dart';
import 'style.dart';

class BudgetSkeleton extends StatefulWidget {
  const BudgetSkeleton({super.key});
  @override
  State<BudgetSkeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<BudgetSkeleton>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: .45,
    upperBound: 1,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.stop();
      pulse.value = 1;
    } else if (!pulse.isAnimating) {
      pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  Widget bar(
    double width,
    double height, [
    Color color = const Color(0xffdeddeb),
  ]) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
  );
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading budget',
    liveRegion: true,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            Velvet(
              header: true,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: FadeTransition(
                    opacity: pulse,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(112, 16, Colors.white38),
                        const SizedBox(height: 36),
                        bar(185, 36, Colors.white54),
                        const SizedBox(height: 26),
                        bar(double.infinity, 55, Colors.white24),
                        const SizedBox(height: 20),
                        bar(double.infinity, 48, gold),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            FadeTransition(
              opacity: pulse,
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    bar(132, 18),
                    const SizedBox(height: 28),
                    for (int i = 0; i < 6; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 26),
                        child: Row(
                          children: [
                            bar(42, 42),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  bar(i.isEven ? 110 : 80, 14),
                                  const SizedBox(height: 8),
                                  bar(64, 10),
                                ],
                              ),
                            ),
                            bar(72, 16),
                          ],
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
}
