import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Five stars; tappable when [onTap] is given.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 18, this.onTap});
  final int rating;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onTap == null ? null : () => onTap!(i),
            child: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: AppColors.primary),
          ),
      ],
    );
  }
}
