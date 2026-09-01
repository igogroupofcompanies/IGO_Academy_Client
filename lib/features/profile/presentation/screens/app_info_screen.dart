import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../legal/legal_documents.dart';
import '../providers/app_info_provider.dart';

/// Settings → App Information.
///
/// Shows the app identity, the live installed version / build number
/// (via `package_info_plus`), a short about + feature list, links to the
/// legal documents, support contact, and copyright / organisation info.
class AppInfoScreen extends ConsumerWidget {
  const AppInfoScreen({super.key});

  static const List<_Feature> _features = [
    _Feature(Icons.menu_book_rounded,
        'Structured video & PDF courses in agriculture and agribusiness'),
    _Feature(Icons.timeline_rounded, 'Lesson progress tracking'),
    _Feature(Icons.quiz_rounded, 'Quizzes and assessments'),
    _Feature(Icons.workspace_premium_rounded,
        'Certificates on course completion'),
    _Feature(Icons.search_rounded, 'Course search with voice input'),
    _Feature(Icons.local_offer_rounded, 'Secure in-app payments with offers'),
    _Feature(Icons.notifications_active_rounded,
        'Course updates and announcements'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final infoAsync = ref.watch(packageInfoProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('App Information'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(RouteNames.home),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            // ---- Identity + version ----
            _IdentityHeader(infoAsync: infoAsync),
            const SizedBox(height: 20),

            // ---- About ----
            _InfoCard(
              icon: Icons.info_outline_rounded,
              title: 'About IGO Academy',
              child: Text(
                'IGO Academy, a unit of IGO Group, is a learning platform for '
                'practical training in agriculture, agribusiness and allied '
                'fields — hydroponics, aquaculture, microgreens, entrepreneurship '
                'and more. Learn through structured courses, track your progress, '
                'take assessments and earn certificates.',
                style: _bodyStyle(context),
              ),
            ),
            const SizedBox(height: 12),

            // ---- Features ----
            _InfoCard(
              icon: Icons.auto_awesome_rounded,
              title: 'App Features',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in _features) ...[
                    _FeatureRow(feature: f),
                    if (f != _features.last) const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---- Legal ----
            _InfoCard(
              icon: Icons.gavel_rounded,
              title: 'Legal',
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _LinkRow(
                    icon: Icons.description_outlined,
                    label: 'Terms & Conditions',
                    onTap: () => context.push(RouteNames.terms),
                  ),
                  const Divider(height: 1, indent: 52),
                  _LinkRow(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Privacy Policy',
                    onTap: () => context.push(RouteNames.privacyPolicy),
                  ),
                  const Divider(height: 1, indent: 52),
                  _LinkRow(
                    icon: Icons.receipt_long_outlined,
                    label: 'Refund & Cancellation',
                    onTap: () => context.push(RouteNames.refundPolicy),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---- Contact / Support ----
            _InfoCard(
              icon: Icons.support_agent_rounded,
              title: 'Contact & Support',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ContactRow(Icons.mail_outline_rounded,
                      'Support', LegalContact.supportEmail),
                  const SizedBox(height: 10),
                  _ContactRow(Icons.shield_outlined, 'Grievance Officer',
                      '${LegalContact.grievanceOfficer} · ${LegalContact.grievanceEmail}'),
                  const SizedBox(height: 10),
                  _ContactRow(Icons.call_outlined, 'Phone', LegalContact.phone),
                  const SizedBox(height: 10),
                  _ContactRow(Icons.location_on_outlined, 'Address',
                      LegalContact.address),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(RouteNames.grievance),
                      icon: const Icon(Icons.headset_mic_outlined, size: 18),
                      label: const Text('Grievance & Contact page'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---- Developer / Organisation ----
            _InfoCard(
              icon: Icons.apartment_rounded,
              title: 'Organisation',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Developed & operated by', style: _labelStyle(context)),
                  const SizedBox(height: 2),
                  Text('IGO Group', style: _bodyStyle(context)?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      )),
                  const SizedBox(height: 8),
                  Text(LegalContact.tagline,
                      style: _bodyStyle(context)?.copyWith(
                        fontStyle: FontStyle.italic,
                      )),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ---- Copyright ----
            Center(
              child: Text(
                '© ${DateTime.now().year} IGO Group. All rights reserved.',
                style: _labelStyle(context),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle? _bodyStyle(BuildContext c) => Theme.of(c)
      .textTheme
      .bodyMedium
      ?.copyWith(color: AppColors.textSecondary, height: 1.5);

  static TextStyle? _labelStyle(BuildContext c) => Theme.of(c)
      .textTheme
      .bodySmall
      ?.copyWith(color: AppColors.textTertiary);
}

// ---------------------------------------------------------------------------

class _Feature {
  const _Feature(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _IdentityHeader extends StatelessWidget {
  const _IdentityHeader({required this.infoAsync});

  final AsyncValue<dynamic> infoAsync;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/logo/IGO Academy.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.school_rounded,
                    color: AppColors.primary, size: 34)),
          ),
          const SizedBox(height: 14),
          const Text('IGO Academy',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 2),
          Text('A unit of IGO Group',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
          const SizedBox(height: 12),
          infoAsync.when(
            loading: () => const SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            ),
            error: (_, __) => Text('Version unavailable',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.5)),
            data: (info) => Column(
              children: [
                _pill('Version ${info.version}'),
                const SizedBox(height: 6),
                _pill('Build ${info.buildNumber}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600)),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final IconData icon;
  final String title;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 10),
                Text(title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        )),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.feature});
  final _Feature feature;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(feature.icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(feature.label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  )),
        ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 20, color: AppColors.primary),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right_rounded,
          color: AppColors.textTertiary),
      onTap: onTap,
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textTertiary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textTertiary,
                      )),
              const SizedBox(height: 1),
              Text(value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textPrimary,
                        height: 1.4,
                      )),
            ],
          ),
        ),
      ],
    );
  }
}
