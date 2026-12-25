import 'package:flutter/material.dart';

import '../core/constants.dart';

/// Live battle lime vs magenta tug-of-war progress bar.
class TugOfWarBar extends StatelessWidget {
  const TugOfWarBar({
    super.key,
    required this.myReps,
    required this.oppReps,
    required this.myLabel,
    required this.oppLabel,
  });

  final int myReps;
  final int oppReps;
  final String myLabel;
  final String oppLabel;

  @override
  Widget build(BuildContext context) {
    final int total = myReps + oppReps;
    final double ratio = total == 0 ? 0.5 : (myReps / total).clamp(0.08, 0.92);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                '$myLabel  $myReps',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.lime,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
            Flexible(
              child: Text(
                '$oppReps  $oppLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.magenta,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 16,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: (ratio * 1000).round(),
                  child: Container(color: AppColors.lime),
                ),
                Expanded(
                  flex: ((1 - ratio) * 1000).round(),
                  child: Container(color: AppColors.magenta),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
