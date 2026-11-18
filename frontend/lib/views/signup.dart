import '../services/navigation_service.dart';
import '../custom_widgets/app_back_button.dart';
import 'questionnaire/questionnaire_screen.dart';
// ignore_for_file: must_be_immutable

import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/custom_widgets/custom_button.dart';
import 'package:petadoption/viewModel/signup_view_model.dart';
import 'package:provider/provider.dart';

final formKey = GlobalKey<FormState>();
final TextEditingController emailController = TextEditingController();
final TextEditingController passwordController = TextEditingController();
final TextEditingController nameController = TextEditingController();
final TextEditingController numberController = TextEditingController();

class SignupPage extends StatelessWidget {
  SignupPage({super.key});
  final scaffoldKey = GlobalKey<ScaffoldState>();

  final List<String> roles = ["Adopter", "Donor"];

  void _clearForm() {
    nameController.clear();
    emailController.clear();
    numberController.clear();
    passwordController.clear();
  }

  @override
  Widget build(BuildContext context) {
    SignupViewModel viewModel = context.watch<SignupViewModel>();

    return StatefulWrapper(
      onDispose: () {},
      onInit: () {},
      child: Scaffold(
        appBar: AppBar(
            leading: const AppBackButton(fallbackRoute: Routes.login),
            title: const Text('Create account')),
        key: scaffoldKey,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Background image
            Image.asset(
              'assets/images/bg.png',
              fit: BoxFit.cover,
              height: 90,
              width: 90,
            ),
            // Signup form content with SafeArea
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(0),
                child: Column(
                  children: [
                    // Character image at top
                    Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 110),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color.fromARGB(255, 255, 247, 240),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black12,
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            child: Column(
                              children: [
                                _buildLoginForm(viewModel),
                                const SizedBox(height: 10),
                                const Text(
                                  "What You Are Select The Role?",
                                  style: TextStyle(
                                      color: Colors.black54, fontSize: 13),
                                ),
                                const SizedBox(height: 5),
                                buildRoleSelector(
                                  context: context,
                                  roles: roles,
                                  selectedRole: viewModel.role,
                                  onRoleSelected: (role) {
                                    viewModel.setRole(role);
                                  },
                                ),
                                const SizedBox(height: 20),
                                _buildLoginButton(context, viewModel),
                                _buildLogin(viewModel),
                              ],
                            ),
                          ),
                        ),
                        _buildCharacterImage(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterImage() {
    return Center(
      child: Image.asset(
        'assets/images/signup.png',
        height: 120,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildLoginForm(SignupViewModel viewModel) {
    return Form(
      key: formKey,
      child: Column(
        children: [
          const Text(
            "SIGNUP",
            style: TextStyle(
                color: Color.fromARGB(255, 146, 61, 5),
                fontSize: 30,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          DefaultTextInput(
            controller: nameController,
            hintText: "Name",
            icon: Icons.person,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter Your Name Please';
              }
              if (value.trim().length < 3) {
                return 'Name must be at least 3 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          DefaultTextInput(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            hintText: "Email",
            icon: Icons.email_outlined,
            validator: (value) => viewModel.validateEmail(value),
          ),
          const SizedBox(height: 10),
          DefaultTextInput(
            controller: numberController,
            hintText: "PhoneNumber",
            icon: Icons.phone,
            validator: (value) => viewModel.validatePhone(value),
          ),
          const SizedBox(height: 10),
          DefaultTextInput(
            controller: passwordController,
            hintText: "Password",
            icon: Icons.lock_outline,
            isPassword: true,
            showPassword: viewModel.showPassword,
            secureText: viewModel.showPassword,
            suffixicon: true,
            onEyePressed: () {
              viewModel.setShowPassword();
            },
            validator: (value) => viewModel.validatePassword(value),
          ),
        ],
      ),
    );
  }

  // 🚀 FIXED: Multi-Step Routing logic applied here!
  Widget _buildLoginButton(BuildContext context, SignupViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: CustomButton(
        text: viewModel.role == "Adopter" ? "Next" : "Sign Up",
        isLoading: viewModel.isBusy,
        backgroundcolor: const Color.fromARGB(255, 148, 40, 7),
        fontcolor: Colors.white,
        height: 48,
        onTap: () async {
          if (formKey.currentState!.validate()) {
            if (viewModel.role == "Donor") {
              bool success = await viewModel.Signup(
                emailController.text.trim(),
                passwordController.text,
                numberController.text.trim(),
                nameController.text.trim(),
              );
              if (success) {
                _clearForm();
              }
            } else {
              // 1. Run the Pre-Check Validation FIRST
              bool isSuccess = await viewModel.registerBaseUserOnly(
                email: emailController.text.trim(),
                password: passwordController.text,
                phoneNumber: numberController.text.trim(),
                name: nameController.text.trim(),
              );

              // 2. Only move to Questionnaire if Email & Phone are NOT taken
              if (isSuccess && context.mounted) {
                final email = emailController.text.trim();
                final password = passwordController.text;
                final phone = numberController.text.trim();
                final name = nameController.text.trim();

                _clearForm(); // Clear inputs for privacy & security

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => QuestionnaireScreen(
                      email: email,
                      password: password,
                      phoneNumber: phone,
                      name: name,
                      location: "Default Location",
                    ),
                  ),
                );
              }
            }
          }
        },
      ),
    );
  }

  Widget _buildLogin(SignupViewModel viewModel) {
    return TextButton(
      onPressed: () {
        _clearForm();
        viewModel.gotoLogin();
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: const [
          Text(
            "Already Have An Account ?",
            style: TextStyle(color: Colors.black54),
          ),
          Text(
            "  Login",
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color.fromARGB(255, 148, 40, 7),
            ),
          )
        ],
      ),
    );
  }

  Widget buildRoleSelector({
    required BuildContext context,
    required List<String> roles,
    required String selectedRole,
    required Function(String) onRoleSelected,
  }) {
    final screenSize = MediaQuery.of(context).size;
    final imagePaths = {
      'Donor': 'assets/images/donor.png',
      'Adopter': 'assets/images/adopter.png',
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: roles.map((role) {
        final isSelected = role == selectedRole;

        return InkWell(
          onTap: () => onRoleSelected(role),
          child: Container(
            width: 100,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.orange.shade100
                  : const Color.fromARGB(255, 255, 247, 240),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? Colors.orange : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  imagePaths[role] ?? '',
                  height: screenSize.height * 0.08,
                  width: screenSize.width * 0.15,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 8),
                Text(
                  role,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.orange.shade900 : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
