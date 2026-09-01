import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';

/// A centered one-liner with tappable "Terms & Conditions" and "Privacy Policy"
/// links (informational only — no checkbox). Used on the login screen.
class LegalConsentText extends StatefulWidget {
  const LegalConsentText({
    super.key,
    this.prefix = 'By continuing, you agree to our ',
  });

  final String prefix;

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => context.push(RouteNames.terms);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push(RouteNames.privacyPolicy);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.textTertiary,
          height: 1.5,
        );
    final link = base?.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
    );

    return Text.rich(
      TextSpan(
        text: widget.prefix,
        style: base,
        children: [
          TextSpan(text: 'Terms & Conditions', style: link, recognizer: _termsTap),
          TextSpan(text: ' and ', style: base),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacyTap),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// Checkbox + tappable "Terms & Conditions" / "Privacy Policy" links.
/// Gates the Sign Up button on the registration screen.
class TermsPrivacyCheckbox extends StatefulWidget {
  const TermsPrivacyCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<TermsPrivacyCheckbox> createState() => _TermsPrivacyCheckboxState();
}

class _TermsPrivacyCheckboxState extends State<TermsPrivacyCheckbox> {
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => context.push(RouteNames.terms);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push(RouteNames.privacyPolicy);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
          height: 1.45,
        );
    final link = base?.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
    );

    return _CheckboxRow(
      value: widget.value,
      onChanged: widget.onChanged,
      text: Text.rich(
        TextSpan(
          text: 'I agree to the ',
          style: base,
          children: [
            TextSpan(
                text: 'Terms & Conditions', style: link, recognizer: _termsTap),
            TextSpan(text: ' and ', style: base),
            TextSpan(
                text: 'Privacy Policy', style: link, recognizer: _privacyTap),
            const TextSpan(text: '.'),
          ],
        ),
      ),
    );
  }
}

/// Checkbox + tappable "Refund & Cancellation Policy" link.
/// Gates the Pay button for paid courses.
class RefundPolicyCheckbox extends StatefulWidget {
  const RefundPolicyCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<RefundPolicyCheckbox> createState() => _RefundPolicyCheckboxState();
}

class _RefundPolicyCheckboxState extends State<RefundPolicyCheckbox> {
  late final TapGestureRecognizer _tap;

  @override
  void initState() {
    super.initState();
    _tap = TapGestureRecognizer()
      ..onTap = () => context.push(RouteNames.refundPolicy);
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
          height: 1.45,
        );
    final link = base?.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
    );

    return _CheckboxRow(
      value: widget.value,
      onChanged: widget.onChanged,
      text: Text.rich(
        TextSpan(
          text: 'I have read and understood the ',
          style: base,
          children: [
            TextSpan(
                text: 'Refund & Cancellation Policy',
                style: link,
                recognizer: _tap),
            const TextSpan(text: '.'),
          ],
        ),
      ),
    );
  }
}

class _CheckboxRow extends StatelessWidget {
  const _CheckboxRow({
    required this.value,
    required this.onChanged,
    required this.text,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            activeColor: AppColors.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: text,
          ),
        ),
      ],
    );
  }
}
