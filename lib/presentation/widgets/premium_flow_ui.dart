import 'package:flutter/material.dart';
import 'package:quran_app/core/theme/app_colors.dart';

const Color kPremiumFlowGreen = AppColors.goldPrimary;
const Color kPremiumFlowGold = AppColors.softGold;

BoxDecoration premiumCardDecoration({
  Color color = AppColors.bgSurface,
  Color? borderColor,
  Color? shadowColor,
  double radius = 22,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? AppColors.goldFaint),
    boxShadow: [
      BoxShadow(
        color: shadowColor ?? Colors.black.withValues(alpha: 0.045),
        blurRadius: 22,
        offset: const Offset(0, 10),
        spreadRadius: -10,
      ),
    ],
  );
}

class PremiumFlowHeader extends StatelessWidget {
  const PremiumFlowHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = Icons.volunteer_activism_outlined,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: premiumCardDecoration(
        color: AppColors.bgSubtle,
        borderColor: kPremiumFlowGreen.withValues(alpha: 0.08),
        shadowColor: kPremiumFlowGreen.withValues(alpha: 0.08),
        radius: 26,
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.76),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: kPremiumFlowGreen, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PremiumSectionTitle extends StatelessWidget {
  const PremiumSectionTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
            color: context.textPrimary,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: context.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
