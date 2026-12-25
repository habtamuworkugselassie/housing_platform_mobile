import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/models/sponsored_organization_model.dart';
import '../../../core/providers/sponsorship_provider.dart';
import '../../../core/theme/theme.dart';
import '../../marketplace/screens/root_screen.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/logo_draw.dart';
import '../../../core/widgets/sized_image.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _dismissing = false;
  Timer? _autoTimer;
  static const _autoDismissDuration = Duration(seconds: 5);
  @override
  void initState() {
    super.initState();
    _autoTimer = Timer(_autoDismissDuration, _dismiss);
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  void _dismiss() {
    if (_dismissing) return;
    _dismissing = true;
    _autoTimer?.cancel();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RootScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sponsors = ref.watch(splashSponsorsProvider).valueOrNull ?? const <SponsoredOrganizationModel>[];
    final media = MediaQuery.of(context);
    // The logo takes about a quarter of the screen; the sponsors have the rest.
    final logoHeight = (media.size.height * 0.24).clamp(130.0, 200.0);

    return Scaffold(
      backgroundColor: AppTheme.brandDeep,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.brandDeep, AppTheme.brandDeep, AppTheme.brandPanel],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              Center(child: BrandLogoDraw(height: logoHeight)),
              const SizedBox(height: 20),
              Expanded(child: sponsors.isEmpty ? const SizedBox.shrink() : _sponsors(sponsors)),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                child: GoldButton(
                  label: 'Enter',
                  expand: true,
                  onPressed: _dismissing ? null : _dismiss,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The top sponsors' logos, each drawn in after the company's logo and after the one before it.
  Widget _sponsors(List<SponsoredOrganizationModel> sponsors) {
    final big = sponsors.length == 1;
    final side = big ? 132.0 : 76.0;
    return Center(
      child: SingleChildScrollView(
        key: const Key('splash-sponsors'),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 16,
          children: [
            for (var i = 0; i < sponsors.length; i++)
              _sponsor(sponsors[i], side, BrandLogoDraw.duration + Duration(milliseconds: 140 * i)),
          ],
        ),
      ),
    );
  }

  Widget _sponsor(SponsoredOrganizationModel org, double side, Duration after) {
    final logo = mediaUrl(org.logoUrl);
    return SizedBox(
      width: side + 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DrawnIn(
            after: after,
            child: Container(
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: logo != null && logo.isNotEmpty
                  ? netImage(
                      logo,
                      width: side,
                      height: side,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => _initial(org.name, side),
                    )
                  : _initial(org.name, side),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            org.name,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _initial(String name, double side) {
    return Text(
      name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?',
      style: TextStyle(color: Colors.white, fontSize: side * 0.4, fontWeight: FontWeight.bold),
    );
  }
}
