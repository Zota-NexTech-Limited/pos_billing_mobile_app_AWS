import 'package:flutter/material.dart';
import 'package:pos_billing/helper/colors.dart';

class InitialsAvatar extends StatelessWidget {
  final String initials;
  final double size;
  final bool isActive;

  const InitialsAvatar({
    super.key,
    required this.initials,
    this.size = 44,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isActive
            ? const LinearGradient(
                colors: [
                  AppColors.primaryGradientStart,
                  AppColors.primaryGradientCenter,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isActive ? null : AppColors.disabled,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.textOnPrimary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}
