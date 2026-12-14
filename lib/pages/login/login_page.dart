import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../widgets/account/branding_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_error_box.dart';
import '../../widgets/app_text_field.dart';
import 'password_reset_dialog.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final EcoDietApi _api = EcoDietApi();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Remplis tous les champs');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _api.login(email: email, password: password);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.isSuccess) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      setState(() => _errorMessage = result.error);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: _form(),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: isDesktop(context)
          ? Row(children: [
              const Expanded(flex: 5, child: BrandingPanel()),
              Expanded(flex: 4, child: form),
            ])
          : form,
    );
  }

  Widget _form() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._heading(),
        const SizedBox(height: AppSpacing.xl),
        if (_errorMessage case final error?) ...[
          AppErrorBox(error),
          const SizedBox(height: AppSpacing.l),
        ],
        AppTextField(
          controller: _emailController,
          label: 'E-mail',
          hint: 'ton@email.com',
          keyboardType: TextInputType.emailAddress,
          autofillHints: null,
        ),
        const SizedBox(height: AppSpacing.l),
        AppTextField(
          controller: _passwordController,
          label: 'Mot de passe',
          hint: 'Ton mot de passe',
          obscureText: _obscurePassword,
          autofillHints: null,
          trailing: Tooltip(
            message: _obscurePassword
                ? 'Afficher le mot de passe'
                : 'Masquer le mot de passe',
            child: AppButton.quiet(
              label: _obscurePassword ? 'Afficher' : 'Masquer',
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        if (_api.canResetPassword)
          Align(
            alignment: Alignment.centerRight,
            child: AppButton.quiet(
              label: 'Mot de passe oublié\u00a0?',
              onPressed: () => showPasswordResetDialog(
                context,
                initialEmail: _emailController.text.trim(),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.l),
        AppButton.primary(
            label: _isLoading ? 'Connexion…' : 'Se connecter',
            onPressed: _isLoading ? null : _login),
        const SizedBox(height: AppSpacing.l),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Pas encore de compte\u00a0?', style: AppTextStyles.body),
            AppButton.quiet(
                label: 'Créer un compte',
                onPressed: () =>
                    Navigator.pushNamed(context, '/create_account')),
          ],
        ),
      ],
    );
  }

  /// Sur ordinateur, le logo est déjà dans le panneau vert.
  List<Widget> _heading() {
    if (isDesktop(context)) {
      return [
        Semantics(
          header: true,
          child: Text('Connexion', style: AppTextStyles.pageTitle),
        ),
        Text('Bienvenue sur EcoDiet', style: AppTextStyles.detail),
      ];
    }
    return [
      Image.asset('assets/logo/EcoDiet-Logo.png',
          height: 200, semanticLabel: 'Logo EcoDiet'),
      const SizedBox(height: AppSpacing.l),
      Semantics(
        header: true,
        child: Text('Connecte-toi à ton compte',
            textAlign: TextAlign.center, style: AppTextStyles.sectionTitle),
      ),
    ];
  }
}
