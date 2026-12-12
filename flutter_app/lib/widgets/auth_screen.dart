import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/image_utils.dart';

class AuthScreen extends StatelessWidget {
  final AppState appState;

  const AuthScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 860;

    return Scaffold(
      backgroundColor: NetzoneColors.bgLight,
      body: isWide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _BrandHeroPanel(isWide: true, appState: appState),
                ),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: _SignInCard(appState: appState),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              children: [
                _BrandHeroPanel(isWide: false, appState: appState),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: _SignInCard(appState: appState),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BrandHeroPanel extends StatelessWidget {
  final bool isWide;
  final AppState appState;

  const _BrandHeroPanel({required this.isWide, required this.appState});

  @override
  Widget build(BuildContext context) {
    final highlights = const [
      (
        icon: Icons.receipt_long_rounded,
        title: 'Normal Invoices & PDF Export',
        sub: 'Multi-item billing, advance payments & print-ready PDFs',
      ),
      (
        icon: Icons.calculate_rounded,
        title: 'Material Cost Calculator',
        sub: 'Mesh, aluminium frames, labour & profit per job',
      ),
      (
        icon: Icons.account_balance_wallet_rounded,
        title: 'Payments & Monthly P&L',
        sub: 'Track balances due, expenses & month-end PDF reports',
      ),
      (
        icon: Icons.cloud_done_rounded,
        title: 'Real-Time Cloud Sync',
        sub: 'Synced live with your Netzone Firebase database',
      ),
    ];

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NetzoneColors.navyPrimary,
            NetzoneColors.navyDeep,
          ],
        ),
      ),
      child: SafeArea(
        bottom: isWide,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 40 : 20,
            vertical: isWide ? 40 : 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment:
                isWide ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Row(
                children: [
                  buildBrandImageWidget(
                    appState.rawSettings?.logoWhiteUrl,
                    fallbackAsset: defaultWhiteLogoAssetPath,
                    height: isWide ? 52 : 42,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Netzone Business Manager',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Billing & Invoice Management System',
                          style: TextStyle(
                            color: NetzoneColors.textMutedDark,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isWide) ...[
                const SizedBox(height: 36),
                const Text(
                  'Complete billing, costing & profit control in your pocket.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 24),
                for (final item in highlights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            item.icon,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                item.sub,
                                style: const TextStyle(
                                  color: NetzoneColors.textMutedDark,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SignInCard extends StatelessWidget {
  final AppState appState;

  const _SignInCard({required this.appState});

  @override
  Widget build(BuildContext context) {
    final err = appState.firebaseInitError ?? appState.authError;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: NetzoneColors.blueLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: NetzoneColors.navyPrimary,
                size: 24,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Sign in to Netzone',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Sign in with the authorized Netzone business Google account to access invoices, customers, payments, and monthly reports.',
              style: TextStyle(
                fontSize: 12.5,
                color: NetzoneColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            if (!appState.isOnline) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      color: Color(0xFFB45309),
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No internet connection detected. Connect to Wi-Fi or mobile data to sign in.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (err != null && err.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: NetzoneColors.statusError,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        err,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF991B1B),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: appState.authBusy ? null : appState.signInWithGoogle,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: NetzoneColors.borderSubtle, width: 1.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: appState.authBusy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: NetzoneColors.navyPrimary,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CustomPaint(painter: _GoogleLogoPainter()),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Continue with Google',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: NetzoneColors.textMain,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: NetzoneColors.textSecondary,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Restricted to authorized Netzone owner account only.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.44;
    final stroke = size.width * 0.2;

    void arc(Color color, double startDeg, double sweepDeg) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startDeg * 3.14159265 / 180,
        sweepDeg * 3.14159265 / 180,
        false,
        paint,
      );
    }

    arc(const Color(0xFFEA4335), -145, 95); // Red top
    arc(const Color(0xFFFBBC05), 140, 75); // Yellow left
    arc(const Color(0xFF34A853), 40, 100); // Green bottom
    arc(const Color(0xFF4285F4), -40, 80); // Blue right

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width * 0.92, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
