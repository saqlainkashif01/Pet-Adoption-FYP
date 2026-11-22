import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_back_button.dart';
import 'package:petadoption/custom_widgets/custom_button.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:provider/provider.dart';
import '../services/navigation_service.dart';
import '../viewModel/authentication_view_model.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _step = 1; // 1 = Request Code, 2 = Enter Code & New Password

  late TextEditingController _emailController;
  late TextEditingController _codeController;
  late TextEditingController _newPasswordController;
  late TextEditingController _confirmPasswordController;

  bool _showNewPassword = false;
  bool _showConfirmPassword = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _codeController = TextEditingController();
    _newPasswordController = TextEditingController();
    _confirmPasswordController = TextEditingController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final vm = context.read<AuthenticationViewModel>();
        vm.clearForgotPasswordStatus();
        vm.setBusy(false);
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitSendCode(AuthenticationViewModel viewModel) async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      viewModel.setForgotPasswordStatus("Please enter your email", isSuccess: false);
      return;
    }
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
      viewModel.setForgotPasswordStatus("Please enter a valid email address", isSuccess: false);
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await viewModel.sendResetCode(email);
    if (ok && mounted) {
      setState(() {
        _step = 2;
      });
    }
  }

  Future<void> _submitUpdatePassword(AuthenticationViewModel viewModel) async {
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (email.isEmpty) {
      viewModel.setForgotPasswordStatus("Please enter your email", isSuccess: false);
      return;
    }
    if (code.isEmpty) {
      viewModel.setForgotPasswordStatus("Please enter the 6-digit reset code", isSuccess: false);
      return;
    }
    if (newPassword.isEmpty) {
      viewModel.setForgotPasswordStatus("Please enter a new password", isSuccess: false);
      return;
    }
    final passwordRegex = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&^#()_+\-=\[\]{};:\x22\x27\\|,.<>\/?]).{8,}$');
    if (!passwordRegex.hasMatch(newPassword)) {
      viewModel.setForgotPasswordStatus("Use 8+ characters with upper & lowercase letters, a number, and a symbol", isSuccess: false);
      return;
    }
    if (newPassword != confirmPassword) {
      viewModel.setForgotPasswordStatus("Passwords do not match", isSuccess: false);
      return;
    }

    FocusScope.of(context).unfocus();
    await viewModel.updatePassword(
      email: email,
      code: code,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AuthenticationViewModel>();

    return Scaffold(
      key: _scaffoldKey,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.85),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: AppBackButton(
              fallbackRoute: Routes.login,
              color: const Color(0xFF3D1C06),
              onPressed: () {
                if (_step == 2) {
                  setState(() {
                    _step = 1;
                    viewModel.clearForgotPasswordStatus();
                  });
                } else {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    viewModel.gotoLogin();
                  }
                }
              },
            ),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/bg.png',
            fit: BoxFit.cover,
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 130),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(255, 255, 247, 240),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 12,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 80, 20, 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_step == 1) ...[
                              _buildStep1Form(viewModel),
                              const SizedBox(height: 12),
                              _buildStep1Button(viewModel),
                              _buildSwitchToStep2Option(viewModel),
                            ] else ...[
                              _buildStep2Form(viewModel),
                              const SizedBox(height: 12),
                              _buildStep2Button(viewModel),
                              _buildResendCodeOption(viewModel),
                            ],
                            const SizedBox(height: 6),
                            _buildBackToLogin(viewModel),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 0,
                        child: _buildCharacterImage(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterImage() {
    return Image.asset(
      'assets/images/login.png',
      height: 150,
      fit: BoxFit.contain,
    );
  }

  Widget _buildStatusPill(AuthenticationViewModel viewModel) {
    if (viewModel.forgotPasswordStatus == null ||
        viewModel.forgotPasswordStatus!.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: viewModel.isForgotPasswordSuccess
            ? const Color(0xFFE8F5E9)
            : const Color(0xFFFFECEB),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: viewModel.isForgotPasswordSuccess
              ? const Color(0xFFA5D6A7)
              : const Color(0xFFFFCDD2),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            viewModel.isForgotPasswordSuccess
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            color: viewModel.isForgotPasswordSuccess
                ? const Color(0xFF2E7D32)
                : const Color(0xFFD32F2F),
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              viewModel.forgotPasswordStatus!,
              style: TextStyle(
                color: viewModel.isForgotPasswordSuccess
                    ? const Color(0xFF1B5E20)
                    : const Color(0xFFC62828),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 1: REQUEST RESET CODE
  // ==========================================

  Widget _buildStep1Form(AuthenticationViewModel viewModel) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          const Text(
            "Forgot Password",
            style: TextStyle(
              color: Color(0xFF3D1C06),
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            "Enter your email to receive a password reset code",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          _buildStatusPill(viewModel),
          DefaultTextInput(
            controller: _emailController,
            hintText: "Email",
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitSendCode(viewModel),
            icon: Icons.email_outlined,
            borderRadius: BorderRadius.circular(30),
            borderColor: const Color(0xFFEADBCE),
            focusedBorderColor: const Color(0xFF5D1F00),
            onChanged: (_) {
              if (viewModel.forgotPasswordStatus != null) {
                viewModel.clearForgotPasswordStatus();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Button(AuthenticationViewModel viewModel) {
    return SizedBox(
      width: double.infinity,
      child: CustomButton(
        text: "Send Reset Code",
        isLoading: viewModel.busy,
        backgroundcolor: const Color(0xFF5D1F00),
        fontcolor: Colors.white,
        borderRadius: BorderRadius.circular(50),
        height: 50,
        onTap: () => _submitSendCode(viewModel),
      ),
    );
  }

  Widget _buildSwitchToStep2Option(AuthenticationViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: TextButton(
        onPressed: () {
          setState(() {
            _step = 2;
            viewModel.clearForgotPasswordStatus();
          });
        },
        child: const Text(
          "Already have a code? Enter Code",
          style: TextStyle(
            color: Color(0xFF942807),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 2: ENTER CODE & NEW PASSWORD
  // ==========================================

  Widget _buildStep2Form(AuthenticationViewModel viewModel) {
    return Column(
      children: [
        const Text(
          "Reset Password",
          style: TextStyle(
            color: Color(0xFF3D1C06),
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _emailController.text.trim().isNotEmpty
              ? "Enter the code sent to ${_emailController.text.trim()}"
              : "Enter the reset code sent to your email",
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),
        _buildStatusPill(viewModel),
        DefaultTextInput(
          controller: _emailController,
          hintText: "Email",
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          icon: Icons.email_outlined,
          borderRadius: BorderRadius.circular(30),
          borderColor: const Color(0xFFEADBCE),
          focusedBorderColor: const Color(0xFF5D1F00),
          onChanged: (_) {
            if (viewModel.forgotPasswordStatus != null) {
              viewModel.clearForgotPasswordStatus();
            }
          },
        ),
        const SizedBox(height: 12),
        DefaultTextInput(
          controller: _codeController,
          hintText: "6-Digit Reset Code",
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          icon: Icons.pin_outlined,
          borderRadius: BorderRadius.circular(30),
          borderColor: const Color(0xFFEADBCE),
          focusedBorderColor: const Color(0xFF5D1F00),
          onChanged: (_) {
            if (viewModel.forgotPasswordStatus != null) {
              viewModel.clearForgotPasswordStatus();
            }
          },
        ),
        const SizedBox(height: 12),
        DefaultTextInput(
          controller: _newPasswordController,
          hintText: "New Password",
          textInputAction: TextInputAction.next,
          icon: Icons.lock_outline,
          isPassword: true,
          showPassword: _showNewPassword,
          secureText: !_showNewPassword,
          suffixicon: true,
          onEyePressed: () {
            setState(() {
              _showNewPassword = !_showNewPassword;
            });
          },
          borderRadius: BorderRadius.circular(30),
          borderColor: const Color(0xFFEADBCE),
          focusedBorderColor: const Color(0xFF5D1F00),
          onChanged: (_) {
            if (viewModel.forgotPasswordStatus != null) {
              viewModel.clearForgotPasswordStatus();
            }
          },
        ),
        const SizedBox(height: 12),
        DefaultTextInput(
          controller: _confirmPasswordController,
          hintText: "Confirm Password",
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submitUpdatePassword(viewModel),
          icon: Icons.lock_reset,
          isPassword: true,
          showPassword: _showConfirmPassword,
          secureText: !_showConfirmPassword,
          suffixicon: true,
          onEyePressed: () {
            setState(() {
              _showConfirmPassword = !_showConfirmPassword;
            });
          },
          borderRadius: BorderRadius.circular(30),
          borderColor: const Color(0xFFEADBCE),
          focusedBorderColor: const Color(0xFF5D1F00),
          onChanged: (_) {
            if (viewModel.forgotPasswordStatus != null) {
              viewModel.clearForgotPasswordStatus();
            }
          },
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            "Use 8+ characters with upper & lowercase letters, a number, and a symbol",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: 11.5,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Button(AuthenticationViewModel viewModel) {
    return SizedBox(
      width: double.infinity,
      child: CustomButton(
        text: "Update Password",
        isLoading: viewModel.busy,
        backgroundcolor: const Color(0xFF5D1F00),
        fontcolor: Colors.white,
        borderRadius: BorderRadius.circular(50),
        height: 50,
        onTap: () => _submitUpdatePassword(viewModel),
      ),
    );
  }

  Widget _buildResendCodeOption(AuthenticationViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: TextButton(
        onPressed: () {
          setState(() {
            _step = 1;
            viewModel.clearForgotPasswordStatus();
          });
        },
        child: const Text(
          "Change Email or Resend Code",
          style: TextStyle(
            color: Color(0xFF942807),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SHARED FOOTER
  // ==========================================

  Widget _buildBackToLogin(AuthenticationViewModel viewModel) {
    return TextButton(
      onPressed: () {
        viewModel.gotoLogin();
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Text(
            "Remember your password?",
            style: TextStyle(
              color: Colors.black45,
              fontSize: 13,
            ),
          ),
          Text(
            "  Log in",
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color.fromARGB(255, 194, 55, 13),
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}
