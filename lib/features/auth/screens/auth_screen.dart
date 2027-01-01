import '../../../core/widgets/legal_links.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/data/country_codes.dart';
import '../../../core/models/auth_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../widgets/country_code_phone_input.dart';
import '../widgets/google_sign_in_button.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/company_choice.dart';
import 'onboarding_role_screen.dart';
import '../../marketplace/screens/root_screen.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/providers/root_tab_provider.dart';

/// Unified auth screen with Login and Register tabs (aligned with frontend).
/// Supports Buyer and other roles; country code + phone validation.
class AuthScreen extends ConsumerStatefulWidget {
  /// Shown inside the main screen (after logging out), with the bottom bar: no back button, and
  /// signing in returns to the tab instead of leaving a page.
  final bool embedded;

  const AuthScreen({Key? key, this.embedded = false}) : super(key: key);

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  // Login
  bool _loginWithEmail = true;
  String _loginCountryCode = defaultCountryCode;
  final _loginPhoneController = TextEditingController();
  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  bool _resetSending = false;
  String? _resetSentTo; // the address the reset link went to
  // Register
  final _regFirstNameController = TextEditingController();
  final _regLastNameController = TextEditingController();
  final _regEmailController = TextEditingController();
  String _regCountryCode = defaultCountryCode;
  final _regPhoneController = TextEditingController();
  final _regPasswordController = TextEditingController();
  // As on the website: no role until one is chosen, and a company role picks its company.
  String _regRole = '';
  String _regOrgMode = 'existing';
  String? _regOrganizationId;
  bool _obscurePassword = true;
  bool _obscureLoginPassword = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // The header title reads the tab index, so rebuild when the tab changes.
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginPhoneController.dispose();
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _regFirstNameController.dispose();
    _regLastNameController.dispose();
    _regEmailController.dispose();
    _regPhoneController.dispose();
    _regPasswordController.dispose();
    super.dispose();
  }

  /// After a Google/Apple sign-in: a brand-new account picks its workspace role first, then enters.
  Future<void> _afterSignIn(AuthResponse auth) async {
    if (auth.newUser) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const OnboardingRoleScreen()),
      );
    }
    if (mounted) _enterApp();
  }

  /// After signing in or registering: back to where the reader was, not to a fresh home screen.
  void _enterApp() {
    if (widget.embedded) {
      ref.read(rootLoginProvider.notifier).state = false;
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop(true);
    } else {
      nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const RootScreen()), (route) => false);
    }
  }

  Future<void> _submitLogin() async {
    final username = _loginWithEmail
        ? _loginEmailController.text.trim()
        : _loginCountryCode +
            _loginPhoneController.text.trim().replaceAll(RegExp(r'\s'), '');
    if (username.isEmpty) {
      ref.read(authProvider.notifier).clearError();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter email or phone number'),
            backgroundColor: AppTheme.error),
      );
      return;
    }
    final password = _loginPasswordController.text;
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Password is required'),
            backgroundColor: AppTheme.error),
      );
      return;
    }
    final success =
        await ref.read(authProvider.notifier).login(username, password);
    if (success && mounted) {
      _enterApp();
    }
  }

  /// Emails a reset link to the address typed above, as on the website: no separate page to fill in.
  Future<void> _sendResetLink() async {
    final email = _loginWithEmail ? _loginEmailController.text.trim() : '';
    final messenger = ScaffoldMessenger.of(context);
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      setState(() {
        _loginWithEmail = true;
        _resetSentTo = null;
      });
      messenger.showSnackBar(const SnackBar(
          content: Text('Type your email address above, then tap Forgot Password? again.'),
          backgroundColor: AppTheme.error));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(
          tr('Send a password reset link to {{email}}? Check that this is your email address.')
              .replaceAll('{{email}}', email),
          key: const Key('reset-confirm'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              key: const Key('reset-confirm-send'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _resetSending = true;
      _resetSentTo = null;
    });
    try {
      await ref.read(authServiceProvider).forgotPassword(email);
      if (mounted) setState(() => _resetSentTo = email);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.error));
    } finally {
      if (mounted) setState(() => _resetSending = false);
    }
  }

  Future<void> _submitRegister() async {
    final email = _regEmailController.text.trim();
    final phoneRaw =
        _regPhoneController.text.trim().replaceAll(RegExp(r'\s'), '');
    final phoneNumber = phoneRaw.isEmpty ? null : (_regCountryCode + phoneRaw);
    final request = RegistrationRequest(
      firstName: _regFirstNameController.text.trim(),
      lastName: _regLastNameController.text.trim(),
      email: email,
      password: _regPasswordController.text,
      phoneNumber: phoneNumber,
      role: _regRole,
      organizationId: companyRoles.contains(_regRole) && _regOrgMode == 'existing' ? _regOrganizationId : null,
    );
    if (request.firstName.isEmpty || request.lastName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('First and last name are required'),
            backgroundColor: AppTheme.error),
      );
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Valid email is required'),
            backgroundColor: AppTheme.error),
      );
      return;
    }
    // The server's rule (RegistrationRequest): checked here so the reason is shown before sending.
    final passwordProblem = request.password.length < 8
        ? 'Password must be at least 8 characters'
        : !RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)').hasMatch(request.password)
            ? 'Password must contain at least one uppercase letter, one lowercase letter, and one number'
            : null;
    if (passwordProblem != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(passwordProblem), backgroundColor: AppTheme.error),
      );
      return;
    }
    if (_regRole.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select your role'), backgroundColor: AppTheme.error),
      );
      return;
    }
    if (companyRoles.contains(_regRole) && _regOrgMode == 'existing' && request.organizationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose your company.'), backgroundColor: AppTheme.error),
      );
      return;
    }
    final success = await ref.read(authProvider.notifier).register(request);
    if (success && mounted) {
      // A new company is registered on the website, as from onboarding and the rest of the app.
      if (companyRoles.contains(_regRole) && _regOrgMode == 'new') {
        await launchUrl(Uri.parse(LegalPages.webPage('/register-company')), mode: LaunchMode.externalApplication);
      }
      if (mounted) _enterApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!), backgroundColor: AppTheme.error),
        );
        ref.read(authProvider.notifier).clearError();
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.violet50,
      appBar: AppBar(
        leading: widget.embedded ? null : const CustomBackButton(),
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The website's headings: its login page, and its register page.
                EyebrowPill(_tabController.index == 0 ? 'Welcome back' : 'Join the platform'),
                const SizedBox(height: 12),
                Text(
                  _tabController.index == 0 ? 'Login' : 'Create your account',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                if (_tabController.index == 1) ...[
                  const SizedBox(height: 6),
                  const Text('Select your role to get started', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                ],
                const SizedBox(height: 16),
                _buildTabSwitch(),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildLoginTab(authState.isLoading),
                _buildRegisterTab(authState.isLoading),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Login / Register as a pill segmented control, like the web form toggle.
  Widget _buildTabSwitch() {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) => _SegmentedPill(
        labels: const ['Login', 'Register'],
        selected: _tabController.index,
        onChanged: (i) => _tabController.animateTo(i),
      ),
    );
  }

  Widget _buildLoginTab(bool loading) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: _FormCard(
        children: [
          GoogleSignInButton(enabled: !loading, onSignedIn: _afterSignIn),
          _SegmentedPill(
            labels: const ['Email', 'Phone number'],
            selected: _loginWithEmail ? 0 : 1,
            onChanged: (i) => setState(() => _loginWithEmail = i == 0),
          ),
          const SizedBox(height: 20),
          if (_loginWithEmail)
            TextFormField(
              controller: _loginEmailController,
              decoration: InputDecoration(
                labelText: trn('Email address'),
                prefixIcon:
                    Icon(LucideIcons.mail, color: AppTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Phone number',
                    style:
                        TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                const SizedBox(height: 6),
                CountryCodePhoneInput(
                  countryCode: _loginCountryCode,
                  onCountryCodeChanged: (v) =>
                      setState(() => _loginCountryCode = v),
                  phoneController: _loginPhoneController,
                  placeholder: 'Phone number',
                ),
              ],
            ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _loginPasswordController,
            obscureText: _obscureLoginPassword,
            decoration: InputDecoration(
              labelText: trn('Password'),
              prefixIcon:
                  const Icon(LucideIcons.lock, color: AppTheme.textSecondary),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                    _obscureLoginPassword
                        ? LucideIcons.eyeOff
                        : LucideIcons.eye,
                    color: AppTheme.textSecondary),
                onPressed: () => setState(
                    () => _obscureLoginPassword = !_obscureLoginPassword),
              ),
            ),
            autofillHints: const [AutofillHints.password],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: loading ? null : _submitLogin,
            child: loading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Login'),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('forgot-password'),
            onPressed: _resetSending ? null : _sendResetLink,
            child: Text(_resetSending ? 'Sending…' : 'Forgot Password?'),
          ),
          if (_resetSentTo != null)
            Text(
              tr('Check your email inbox. If {{email}} has an account, a password reset link is on its way. Look in the spam folder too.')
                  .replaceAll('{{email}}', _resetSentTo!),
              key: const Key('reset-sent'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF047857), height: 1.4),
            ),
          TextButton(
            key: const Key('go-register'),
            onPressed: () => _tabController.animateTo(1),
            child: Text('${tr("Don't have an account?")} ${tr('Register')}'),
          ),
          const SizedBox(height: 8),
          const LegalAgreementNote(),
        ],
      ),
    );
  }

  Widget _buildRegisterTab(bool loading) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: _FormCard(
        children: [
          GoogleSignInButton(enabled: !loading, onSignedIn: _afterSignIn),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _regFirstNameController,
                  decoration: InputDecoration(
                      labelText: trn('First Name'), border: OutlineInputBorder()),
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _regLastNameController,
                  decoration: InputDecoration(
                      labelText: trn('Last Name'), border: OutlineInputBorder()),
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _regEmailController,
            decoration: InputDecoration(
              labelText: trn('Email'),
              prefixIcon: Icon(LucideIcons.mail, color: AppTheme.textSecondary),
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Phone Number (optional)',
                  style:
                      TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const SizedBox(height: 6),
              CountryCodePhoneInput(
                countryCode: _regCountryCode,
                onCountryCodeChanged: (v) =>
                    setState(() => _regCountryCode = v),
                phoneController: _regPhoneController,
                placeholder: 'Phone number',
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final digits = v.replaceAll(RegExp(r'\D'), '');
                  if (digits.length < 6) return 'Enter a valid phone number';
                  return null;
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _regPasswordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: trn('Password (min 8 chars, 1 uppercase, 1 number)'),
              prefixIcon:
                  const Icon(LucideIcons.lock, color: AppTheme.textSecondary),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                    _obscurePassword ? LucideIcons.eyeOff : LucideIcons.eye,
                    color: AppTheme.textSecondary),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Required';
              if (v.length < 8) return 'Minimum 8 characters';
              return null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            key: const Key('register-role'),
            initialValue: _regRole.isEmpty ? null : _regRole,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: trn('Select your role'),
              prefixIcon: Icon(LucideIcons.user, color: AppTheme.textSecondary),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'BUYER', child: Text('Buyer - Looking for properties')),
              DropdownMenuItem(value: 'REALTOR', child: Text('Realtor - Real estate agent')),
              DropdownMenuItem(value: 'BANKER', child: Text('Banker - Loan provider')),
              DropdownMenuItem(value: 'SUPPLIER', child: Text('Supplier - Construction materials')),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _regRole = v;
                  _regOrganizationId = null;
                });
              }
            },
          ),
          if (companyRoles.contains(_regRole)) ...[
            const SizedBox(height: 12),
            CompanyChoice(
              role: _regRole,
              mode: _regOrgMode,
              organizationId: _regOrganizationId,
              enabled: !loading,
              onChanged: (mode, id) => setState(() {
                _regOrgMode = mode;
                _regOrganizationId = id;
              }),
            ),
          ],
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: loading ? null : _submitRegister,
            child: loading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Register'),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('go-login'),
            onPressed: () => _tabController.animateTo(0),
            child: const Text('Already have an account? Login'),
          ),
          const SizedBox(height: 8),
          const LegalAgreementNote(),
        ],
      ),
    );
  }
}

/// White floating card the auth forms sit in (web: the rounded-3xl card on the violet canvas).
class _FormCard extends StatelessWidget {
  final List<Widget> children;
  const _FormCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// Pill segmented control: grey track, white raised segment for the selection.
class _SegmentedPill extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const _SegmentedPill({required this.labels, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected == i ? AppTheme.surfaceColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: selected == i ? AppTheme.cardShadow : null,
                  ),
                  child: Center(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: selected == i ? AppTheme.textPrimary : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
