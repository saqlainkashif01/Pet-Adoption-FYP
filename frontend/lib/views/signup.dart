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
final GlobalKey<FormFieldState> shelterKey = GlobalKey<FormFieldState>();
final GlobalKey<FormFieldState> regNumberKey = GlobalKey<FormFieldState>();
final GlobalKey<FormFieldState> nameKey = GlobalKey<FormFieldState>();
final GlobalKey<FormFieldState> emailKey = GlobalKey<FormFieldState>();
final GlobalKey<FormFieldState> phoneKey = GlobalKey<FormFieldState>();
final GlobalKey<FormFieldState> passwordKey = GlobalKey<FormFieldState>();
final TextEditingController emailController = TextEditingController();
final TextEditingController passwordController = TextEditingController();
final TextEditingController nameController = TextEditingController();
final TextEditingController numberController = TextEditingController();
final TextEditingController shelterNameController = TextEditingController();
final TextEditingController regNumberController = TextEditingController();

class SignupPage extends StatelessWidget {
  SignupPage({super.key});
  final scaffoldKey = GlobalKey<ScaffoldState>();

  final List<String> roles = ["Adopter", "Donor"];

  void _clearForm([SignupViewModel? viewModel]) {
    nameController.clear();
    emailController.clear();
    numberController.clear();
    passwordController.clear();
    shelterNameController.clear();
    regNumberController.clear();
    formKey.currentState?.reset();
    viewModel?.resetAutoValidate();
    viewModel?.clearSignupError();
  }

  @override
  Widget build(BuildContext context) {
    SignupViewModel viewModel = context.watch<SignupViewModel>();

    return StatefulWrapper(
      onDispose: () {
        viewModel.resetAutoValidate();
        viewModel.clearSignupError();
      },
      onInit: () {
        viewModel.resetAutoValidate();
        viewModel.clearSignupError();
      },
      child: Scaffold(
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
              child: const AppBackButton(
                fallbackRoute: Routes.login,
                color: Color(0xFF3D1C06),
              ),
            ),
          ),
          centerTitle: true,
          title: const Text(
            'Create account',
            style: TextStyle(
              color: Color(0xFF3D1C06),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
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
                                _buildLoginForm(context, viewModel),
                                const SizedBox(height: 10),
                                if (!viewModel.isNgo) ...[
                                  const Text(
                                    "Select Your Role",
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
                                ],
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

  Widget _buildAccountTypeToggle(BuildContext context, SignupViewModel viewModel) {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 14),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 246, 235, 225),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => viewModel.setIsNgo(false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: !viewModel.isNgo ? const Color(0xFF942807) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: !viewModel.isNgo
                      ? const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          )
                        ]
                      : [],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.person,
                      size: 16,
                      color: !viewModel.isNgo ? Colors.white : Colors.black87,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Individual User',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: !viewModel.isNgo ? Colors.white : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => viewModel.setIsNgo(true),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: viewModel.isNgo ? const Color(0xFF942807) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: viewModel.isNgo
                      ? const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          )
                        ]
                      : [],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.apartment_rounded,
                      size: 16,
                      color: viewModel.isNgo ? Colors.white : Colors.black87,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Animal Shelter / NGO',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: viewModel.isNgo ? Colors.white : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCertificateUploader(BuildContext context, SignupViewModel viewModel) {
    final bool hasDoc = viewModel.certificateBytes != null || viewModel.certificatePath != null;

    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasDoc ? Colors.green.shade600 : Colors.orange.shade300,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: hasDoc ? Colors.green.shade700 : const Color(0xFF942807),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "Registration Certificate Photo",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              if (hasDoc)
                IconButton(
                  tooltip: 'Remove photo',
                  icon: const Icon(Icons.close, size: 18, color: Colors.red),
                  onPressed: () => viewModel.clearCertificate(),
                ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            "Upload government NGO/shelter certification for Admin verification.",
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          if (viewModel.certificateBytes != null)
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  viewModel.certificateBytes!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            )
          else
            Center(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF942807),
                  side: const BorderSide(color: Color(0xFF942807)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                icon: const Icon(Icons.camera_alt_outlined, size: 20),
                label: const Text(
                  "Tap to capture live photo via camera",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: () => viewModel.pickCertificate(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoginForm(BuildContext context, SignupViewModel viewModel) {
    return Form(
      key: formKey,
      autovalidateMode: viewModel.autoValidateMode,
      child: Column(
        children: [
          const Text(
            "SIGNUP",
            style: TextStyle(
                color: Color(0xFF3D1C06),
                fontSize: 28,
                fontWeight: FontWeight.w800),
          ),
          _buildAccountTypeToggle(context, viewModel),
          if (viewModel.signupError != null && viewModel.signupError!.isNotEmpty) ...[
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
                      viewModel.signupError!,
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
          if (viewModel.isNgo) ...[
            Focus(
              onFocusChange: (hasFocus) {
                if (!hasFocus && shelterNameController.text.isNotEmpty) {
                  shelterKey.currentState?.validate();
                }
              },
              child: DefaultTextInput(
                fieldKey: shelterKey,
                controller: shelterNameController,
                hintText: "Shelter Name",
                icon: Icons.pets,
                borderRadius: BorderRadius.circular(30),
                borderColor: const Color(0xFFEADBCE),
                focusedBorderColor: const Color(0xFF5D1F00),
                autovalidateMode: viewModel.autoValidateMode,
                onChanged: (_) {
                  if (viewModel.signupError != null) viewModel.clearSignupError();
                },
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter Shelter Name Please';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 10),
            Focus(
              onFocusChange: (hasFocus) {
                if (!hasFocus && regNumberController.text.isNotEmpty) {
                  regNumberKey.currentState?.validate();
                }
              },
              child: DefaultTextInput(
                fieldKey: regNumberKey,
                controller: regNumberController,
                hintText: "Registration Number",
                icon: Icons.badge_outlined,
                borderRadius: BorderRadius.circular(30),
                borderColor: const Color(0xFFEADBCE),
                focusedBorderColor: const Color(0xFF5D1F00),
                autovalidateMode: viewModel.autoValidateMode,
                onChanged: (_) {
                  if (viewModel.signupError != null) viewModel.clearSignupError();
                },
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter Registration Number Please';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          Focus(
            onFocusChange: (hasFocus) {
              if (!hasFocus && nameController.text.isNotEmpty) {
                nameKey.currentState?.validate();
              }
            },
            child: DefaultTextInput(
              fieldKey: nameKey,
              controller: nameController,
              hintText: viewModel.isNgo ? "Representative Name" : "Name",
              icon: Icons.person,
              borderRadius: BorderRadius.circular(30),
              borderColor: const Color(0xFFEADBCE),
              focusedBorderColor: const Color(0xFF5D1F00),
              autovalidateMode: viewModel.autoValidateMode,
              onChanged: (_) {
                if (viewModel.signupError != null) viewModel.clearSignupError();
              },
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
          ),
          const SizedBox(height: 10),
          Focus(
            onFocusChange: (hasFocus) {
              if (!hasFocus && emailController.text.isNotEmpty) {
                emailKey.currentState?.validate();
              }
            },
            child: DefaultTextInput(
              fieldKey: emailKey,
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              hintText: "Email",
              icon: Icons.email_outlined,
              borderRadius: BorderRadius.circular(30),
              borderColor: const Color(0xFFEADBCE),
              focusedBorderColor: const Color(0xFF5D1F00),
              autovalidateMode: viewModel.autoValidateMode,
              onChanged: (_) {
                if (viewModel.signupError != null) viewModel.clearSignupError();
              },
              validator: (value) => viewModel.validateEmail(value),
            ),
          ),
          const SizedBox(height: 10),
          Focus(
            onFocusChange: (hasFocus) {
              if (!hasFocus && numberController.text.isNotEmpty) {
                phoneKey.currentState?.validate();
              }
            },
            child: DefaultTextInput(
              fieldKey: phoneKey,
              controller: numberController,
              hintText: "PhoneNumber",
              icon: Icons.phone,
              borderRadius: BorderRadius.circular(30),
              borderColor: const Color(0xFFEADBCE),
              focusedBorderColor: const Color(0xFF5D1F00),
              autovalidateMode: viewModel.autoValidateMode,
              onChanged: (_) {
                if (viewModel.signupError != null) viewModel.clearSignupError();
              },
              validator: (value) => viewModel.validatePhone(value),
            ),
          ),
          const SizedBox(height: 10),
          Focus(
            onFocusChange: (hasFocus) {
              if (!hasFocus && passwordController.text.isNotEmpty) {
                passwordKey.currentState?.validate();
              }
            },
            child: DefaultTextInput(
              fieldKey: passwordKey,
              controller: passwordController,
              hintText: "Password",
              icon: Icons.lock_outline,
              isPassword: true,
              showPassword: viewModel.showPassword,
              secureText: viewModel.showPassword,
              suffixicon: true,
              borderRadius: BorderRadius.circular(30),
              borderColor: const Color(0xFFEADBCE),
              focusedBorderColor: const Color(0xFF5D1F00),
              autovalidateMode: viewModel.autoValidateMode,
              onChanged: (_) {
                if (viewModel.signupError != null) viewModel.clearSignupError();
              },
              onEyePressed: () {
                viewModel.setShowPassword();
              },
              validator: (value) => viewModel.validatePassword(value),
            ),
          ),
          if (viewModel.isNgo) ...[
            const SizedBox(height: 10),
            _buildCertificateUploader(context, viewModel),
          ],
        ],
      ),
    );
  }

  // 🚀 Multi-Step Routing logic with NGO registration support
  Widget _buildLoginButton(BuildContext context, SignupViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: CustomButton(
        text: viewModel.isNgo
            ? "Register Shelter"
            : (viewModel.role == "Adopter" ? "Next" : "Sign Up"),
        isLoading: viewModel.isBusy,
        backgroundcolor: const Color(0xFF5D1F00),
        fontcolor: Colors.white,
        height: 50,
        onTap: () async {
          viewModel.setAutoValidateMode(AutovalidateMode.onUserInteraction);
          if (formKey.currentState!.validate()) {
            if (viewModel.isNgo) {
              if (viewModel.certificateBytes == null && viewModel.certificatePath == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please upload the shelter registration certificate photo'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              bool success = await viewModel.Signup(
                emailController.text.trim(),
                passwordController.text,
                numberController.text.trim(),
                nameController.text.trim(),
                orgName: shelterNameController.text.trim(),
                registrationNumber: regNumberController.text.trim(),
              );
              if (success) {
                _clearForm(viewModel);
              }
            } else if (viewModel.role == "Donor") {
              bool success = await viewModel.Signup(
                emailController.text.trim(),
                passwordController.text,
                numberController.text.trim(),
                nameController.text.trim(),
              );
              if (success) {
                _clearForm(viewModel);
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

                _clearForm(viewModel); // Clear inputs for privacy & security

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
        _clearForm(viewModel);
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
    final imagePaths = {
      'Donor': 'assets/images/donor.png',
      'Adopter': 'assets/images/adopter.png',
    };
    final subtitles = {
      'Adopter': 'Adopt a matched companion',
      'Donor': 'Rehome & list pets',
    };
    const espresso = Color(0xFF3D1C06);
    const darkAmber = Color(0xFFE65100);
    const cardBorder = Color(0xFFEADBCE);

    return Row(
      children: roles.map((role) {
        final isSelected = role == selectedRole;
        final subtitle = subtitles[role] ?? '';

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              left: role == roles.first ? 0 : 6,
              right: role == roles.last ? 0 : 6,
            ),
            child: InkWell(
              onTap: () => onRoleSelected(role),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFFFF8F2) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? darkAmber : cardBorder,
                    width: isSelected ? 2 : 1.2,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: darkAmber.withValues(alpha: 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [
                          const BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            imagePaths[role] ?? '',
                            height: 48,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            role,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? espresso : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? const Color(0xFF795548)
                                  : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: darkAmber,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
