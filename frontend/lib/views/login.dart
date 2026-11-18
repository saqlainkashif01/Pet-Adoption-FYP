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
          Text(
            "LOGIN",
            style: TextStyle(
              color: Colors.brown.shade700,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 5),
          DefaultTextInput(
            controller: _emailController,
            hintText: "Email",
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            icon: Icons.email_outlined,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter your email';
              }
              final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
              if (!emailRegex.hasMatch(value.trim())) {
                return 'Please enter a valid email address';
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
            onEyePressed: () {
              viewModel.setShowPassword();
            },
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter your password';
              }
              if (value.length < 8) {
                return 'Password must be at least 8 characters long';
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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: CustomButton(
        text: "Log in",
        isLoading: viewModel.busy,
        backgroundcolor: const Color.fromARGB(255, 148, 40, 7),
        fontcolor: Colors.white,
        height: 48,
        onTap: () => _submitLogin(viewModel),
      ),
    );
  }

  void _submitLogin(AuthenticationViewModel viewModel) {
    if (_formKey.currentState?.validate() ?? false) {
      FocusScope.of(context).unfocus();
      viewModel.Login(_emailController.text.trim(), _passwordController.text);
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
