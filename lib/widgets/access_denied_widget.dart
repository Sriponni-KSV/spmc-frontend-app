import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

class AccessDeniedWidget extends StatelessWidget {
  final String message;
  final VoidCallback? onBack;

  const AccessDeniedWidget({
    Key? key,
    this.message = "Access Denied – You do not have permission to perform this action.",
    this.onBack,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 600;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 20.0 : 32.0,
          vertical: 24.0,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.all(isMobile ? 16 : 20),
                  decoration: BoxDecoration(
                    color: AppTheme.alertBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_person_outlined,
                    size: isMobile ? 48 : 64,
                    color: AppTheme.alertTextColor,
                  ),
                ),
                SizedBox(height: isMobile ? 18 : 24),
                Text(
                  "Access Restricted",
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: AppTheme.lightTheme.textTheme.displayLarge?.copyWith(
                    fontSize: isMobile ? 20 : 24,
                    color: AppTheme.alertTextColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: AppTheme.lightTheme.textTheme.bodyMedium?.copyWith(
                    fontSize: isMobile ? 13.5 : 14,
                    height: 1.5,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
                SizedBox(height: isMobile ? 24 : 32),
                if (onBack != null)
                  ElevatedButton.icon(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text("Go Back"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
