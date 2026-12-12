import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/responsive.dart';
import 'create_account/account_step.dart';
import 'create_account/choice_steps.dart';
import 'create_account/create_account_controller.dart';
import 'create_account/onboarding_layout.dart';
import 'create_account/profile_step.dart';
import 'create_account/taste_step.dart';

/// Inscription en six étapes : compte, profil, objectif, régime, allergies et
/// goûts.
class CreateAccountPage extends StatefulWidget {
  const CreateAccountPage({super.key, this.controller});

  /// Injectable pour les tests ; sinon créé et libéré par la page.
  final CreateAccountController? controller;

  @override
  State<CreateAccountPage> createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends State<CreateAccountPage> {
  late final CreateAccountController _c =
      widget.controller ?? CreateAccountController();
  final _pageController = PageController();

  /// Garde l'étape affichée quand la page passe de la version téléphone à la
  /// version ordinateur, ou l'inverse.
  final _stepsKey = GlobalKey();

  /// Nombre de changements d'étape demandés, pour reconnaître le dernier.
  int _moves = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _c.removeListener(_onChanged);
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _goToStep(int step) async {
    final move = ++_moves;
    _c.goToStep(step);
    await _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
    // L'animation vise une position calculée au départ : si la largeur a
    // changé en route, elle s'arrête sur une autre étape.
    if (mounted && move == _moves) _pageController.jumpToPage(step);
  }

  void _openLogin() => Navigator.pushReplacementNamed(context, '/login');

  void _back() => _c.step == 0 ? _openLogin() : _goToStep(_c.step - 1);

  Future<void> _checkAccount() async {
    final problem = await _c.checkAccount();
    // Réponse lente : la personne a pu avancer avec un autre pseudo.
    if (!mounted || _c.step != 0) return;
    if (problem != null) {
      _showError(problem);
    } else {
      _goToStep(1);
    }
  }

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 10)),
      builder: (context, child) => Theme(
        data: ThemeData.light().copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.green,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) _c.setBirthDate(picked);
  }

  Future<void> _register() async {
    final result = await _c.register();
    if (result == null || !mounted) return;
    final (:error, :needsEmailConfirmation) = result;
    if (error != null) {
      _showError(error);
      return;
    }
    if (needsEmailConfirmation) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Compte créé ! Confirme ton adresse avec le lien '
            'reçu par e-mail, puis connecte-toi.'),
        duration: Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
      ));
    }
    _openLogin();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: isDesktop(context) ? _buildDesktop() : _buildMobile(),
    );
  }

  /// Ordinateur : panneau vert à gauche, formulaire à droite.
  Widget _buildDesktop() {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: OnboardingBrandingPanel(
            currentStep: _c.step,
            onLogoTap: _openLogin,
          ),
        ),
        Expanded(
          flex: 4,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  OnboardingDesktopHeader(currentStep: _c.step, onBack: _back),
                  Expanded(child: _buildSteps()),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobile() {
    return SafeArea(
      child: Column(
        children: [
          OnboardingMobileHeader(
            currentStep: _c.step,
            onBack: _back,
            onLogoTap: _openLogin,
          ),
          Expanded(child: _buildSteps()),
        ],
      ),
    );
  }

  /// Les six étapes ; on n'en change que par les boutons.
  Widget _buildSteps() {
    return PageView(
      key: _stepsKey,
      controller: _pageController,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        AccountStep(
          firstNameField: _c.firstNameField,
          lastNameField: _c.lastNameField,
          emailField: _c.emailField,
          pseudoField: _c.pseudoField,
          passwordField: _c.passwordField,
          confirmField: _c.confirmField,
          pseudoError: _c.pseudoError,
          isCheckingPseudo: _c.isCheckingPseudo,
          isPseudoAvailable: _c.isPseudoAvailable,
          obscurePassword: _c.obscurePassword,
          obscureConfirm: _c.obscureConfirm,
          onTogglePassword: _c.togglePassword,
          onToggleConfirm: _c.toggleConfirm,
          onContinue: _checkAccount,
          onLogin: _openLogin,
        ),
        ProfileStep(
          gender: _c.gender,
          birthDate: _c.birthDate,
          heightField: _c.heightField,
          weightField: _c.weightField,
          targetWeightField: _c.targetWeightField,
          onGender: _c.setGender,
          onPickBirthDate: _pickBirthDate,
          onContinue: () => _goToStep(2),
        ),
        GoalStep(
          selected: _c.goal,
          onSelect: _c.setGoal,
          onContinue: () => _goToStep(3),
        ),
        DietStep(
          selected: _c.diet,
          onSelect: _c.setDiet,
          onContinue: () => _goToStep(4),
        ),
        AllergyStep(
          selected: _c.allergies,
          onToggle: _c.toggleAllergy,
          onContinue: () => _goToStep(CreateAccountController.tasteStep),
        ),
        TasteStep(
          deck: _c.swipeDeck,
          votes: _c.swipeVotes,
          error: _c.swipeError,
          generation: _c.swipeGeneration,
          onRetry: _c.retrySwipeDeck,
          onSwiped: _c.finishSwipe,
          onRestart: _c.restartSwipe,
          onRegister: _c.isSending ? null : _register,
        ),
      ],
    );
  }
}
