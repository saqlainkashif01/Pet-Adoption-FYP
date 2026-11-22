import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/custom_button.dart';
import 'package:provider/provider.dart';
import '../viewModel/authentication_view_model.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late TextEditingController _emailController;
  late TextEditingController _passwordController;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AuthenticationViewModel>().setBusy(false);
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AuthenticationViewModel>();

    return Scaffold(
      key: _scaffoldKey,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background image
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
                      // Login form container
                      Container(
                        margin: const EdgeInsets.only(top: 130),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(255, 255, 247, 240),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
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
                            _buildLoginForm(viewModel),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                _buildForgotPasswordText(viewModel),
                              ],
                            ),
                            _buildLoginButton(viewModel),
                            _buildSignup(viewModel),
                          ],
                        ),
                      ),

                      // Character image stacked above box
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

  Widget _buildLoginForm(AuthenticationViewModel viewModel) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          const Text(
            "Welcome Back",
            style: TextStyle(
              color: Color(0xFF3D1C06),
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            "Log in to continue your pet journey",
            style: TextStyle(
              color: Colors.black54,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          if (viewModel.loginSuccessMessage != null && viewModel.loginSuccessMessage!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFA5D6A7), width: 1.2),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Color(0xFF2E7D32),
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      viewModel.loginSuccessMessage!,
                      style: const TextStyle(
                        color: Color(0xFF1B5E20),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (viewModel.loginError != null && viewModel.loginError!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFECEB),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFFFCDD2), width: 1.2),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFD32F2F),
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      viewModel.loginError!,
                      style: const TextStyle(
                        color: Color(0xFFC62828),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
              if (viewModel.loginError != null) viewModel.clearLoginError();
              if (viewModel.loginSuccessMessage != null) viewModel.clearLoginSuccessMessage();
            },
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter your email';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          DefaultTextInput(
            controller: _passwordController,
            hintText: "Password",
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitLogin(viewModel),
            icon: Icons.lock_outline,
            isPassword: true,
            showPassword: viewModel.showPassword,
            secureText: viewModel.showPassword,
            suffixicon: true,
            borderRadius: BorderRadius.circular(30),
            borderColor: const Color(0xFFEADBCE),
            focusedBorderColor: const Color(0xFF5D1F00),
            onChanged: (_) {
              if (viewModel.loginError != null) viewModel.clearLoginError();
              if (viewModel.loginSuccessMessage != null) viewModel.clearLoginSuccessMessage();
            },
            onEyePressed: () {
              viewModel.setShowPassword();
            },
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter your password';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoginButton(AuthenticationViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 12),
      child: SizedBox(
        width: double.infinity,
        child: CustomButton(
          text: "Log in",
          isLoading: viewModel.busy,
          backgroundcolor: const Color(0xFF5D1F00),
          fontcolor: Colors.white,
          height: 50,
          onTap: () => _submitLogin(viewModel),
        ),
      ),
    );
  }

  void _submitLogin(AuthenticationViewModel viewModel) {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _formKey.currentState?.validate();
      return;
    }

    if (_formKey.currentState?.validate() ?? false) {
      FocusScope.of(context).unfocus();
      viewModel.Login(email, password);
    }
  }

  Widget _buildForgotPasswordText(AuthenticationViewModel viewModel) {
    return TextButton(
      onPressed: () {
        viewModel.gotoForgotPassword();
      },
      child: const Text(
        "Forgot password?",
        style: TextStyle(
          color: Colors.black54,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildSignup(AuthenticationViewModel viewModel) {
    return TextButton(
      onPressed: () {
        viewModel.gotoSignup();
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Text(
            "Don't have an account?",
            style: TextStyle(
              color: Colors.black45,
              fontSize: 13,
            ),
          ),
          Text(
            "  Signup",
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color.fromARGB(255, 194, 55, 13),
              fontSize: 13.5,
            ),
          )
        ],
      ),
    );
  }
}
