import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/viewModel/admin_view_models/user_admin_view_model.dart';
import 'package:provider/provider.dart';

class UserEditModal extends StatefulWidget {
  final User user;
  const UserEditModal({super.key, required this.user});

  @override
  State<UserEditModal> createState() => _UserEditModalState();
}

class _UserEditModalState extends State<UserEditModal> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  late TextEditingController emailController;
  late TextEditingController numberController;
  late bool _isLessTrusted;

  @override
  void initState() {
    super.initState();

    final viewModel = context.read<UserAdminViewModel>();

    emailController = TextEditingController(text: widget.user.email);
    numberController = TextEditingController(text: widget.user.phoneNumber);
    _isLessTrusted = widget.user.isLessTrusted;

    viewModel.role = widget.user.role ?? "N/A";
  }

  @override
  void dispose() {
    emailController.dispose();
    numberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<UserAdminViewModel>();

    return Scaffold(
      key: scaffoldKey,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/bg.png',
            fit: BoxFit.cover,
          ),
          SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  spacing: 5,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCharacterImage(viewModel),
                    Container(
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
                      child: Column(
                        children: [
                          if (_isLessTrusted) ...[
                            Container(
                              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color(0xFFB91C1C)
                                        .withValues(alpha: 0.35)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const AdminStatusBadge(
                                        label: 'Less Trusted',
                                        icon: Icons.gpp_bad_rounded,
                                        foregroundColor: Color(0xFFB91C1C),
                                        backgroundColor: Colors.white,
                                      ),
                                      const Spacer(),
                                      if (viewModel.isAdmin())
                                        TextButton.icon(
                                          onPressed: () async {
                                            final ok = await viewModel
                                                .restoreTrustedStatus(
                                                    widget.user);
                                            if (ok && mounted) {
                                              setState(() =>
                                                  _isLessTrusted = false);
                                            }
                                          },
                                          icon: const Icon(
                                            Icons.verified_user_outlined,
                                            size: 16,
                                            color: Color(0xFF1B7F3A),
                                          ),
                                          label: const Text(
                                            'Restore Trusted',
                                            style: TextStyle(
                                              color: Color(0xFF1B7F3A),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (widget.user.trustFlagReason != null &&
                                      widget.user.trustFlagReason!
                                          .trim()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      widget.user.trustFlagReason!,
                                      style: const TextStyle(
                                        color: Color(0xFF7F1D1D),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          _buildUpdateUser(viewModel),
                          const SizedBox(height: 10),
                          const SizedBox(height: 20),
                          InkWell(
                            onTap: () {
                              if (formKey.currentState!.validate()) {
                                viewModel.updateUser(emailController.text,
                                    numberController.text, widget.user);
                              }
                            },
                            child: _buildUpdateUserButton(),
                          ),
                        ],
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

  Widget _buildUpdateUser(UserAdminViewModel viewModel) {
    return Form(
      key: formKey,
      child: Column(
        spacing: 5,
        children: [
          const SizedBox(height: 15),
          DefaultTextInput(
            controller: emailController,
            hintText: "Email",
            icon: Icons.email_rounded,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Email Please';
              }
              return null;
            },
          ),
          DefaultTextInput(
            controller: numberController,
            hintText: "Phone Number",
            icon: Icons.mobile_friendly,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Number Please';
              }
              return null;
            },
          ),
          buildRoleSelector(
            roles: viewModel.roles,
            selectedRole: viewModel.role,
            onRoleSelected: (role) {
              viewModel.setRole(role);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterImage(UserAdminViewModel viewModel) {
    final user = widget.user;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(0, 5, 0, 5),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: const Color.fromARGB(255, 255, 247, 240),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: viewModel.path != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image(
                    image: localImageProvider(viewModel.path!),
                    height: 130,
                    width: 130,
                    fit: BoxFit.cover,
                  ),
                )
              : user.profileImage != null && user.profileImage!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AppNetworkImage(
                        imageUrl: user.profileImage!,
                        height: 130,
                        width: 130,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => const SizedBox(
                          height: 130,
                          width: 130,
                          child: Center(
                            child: CupertinoActivityIndicator(
                              radius: 14,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                        ),
                        errorWidget: (context, url, error) => Image.asset(
                          'assets/images/noprofile.png',
                          height: 120,
                          fit: BoxFit.contain,
                        ),
                      ),
                    )
                  : Image.asset(
                      'assets/images/noprofile.png',
                      height: 120,
                      fit: BoxFit.contain,
                    ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color:
                    viewModel.path != null ? Colors.brown : Colors.deepOrange,
                borderRadius: BorderRadius.circular(30),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: GestureDetector(
                onTap: () async {
                  await viewModel.savePetImagePath();
                },
                child: Text(
                  viewModel.path != null || user.profileImage != null
                      ? "Change Image"
                      : "Add Image",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (viewModel.path != null)
              GestureDetector(
                onTap: () {
                  viewModel.removeImagePath();
                },
                child: const Icon(
                  Icons.delete,
                  color: Colors.deepOrange,
                ),
              )
          ],
        ),
      ],
    );
  }

  Widget buildRoleSelector({
    required List<String> roles,
    required String selectedRole,
    required Function(String) onRoleSelected,
  }) {
    final imagePaths = {
      'Donor': 'assets/images/donor.png',
      'Adopter': 'assets/images/adopter.png',
      'Admin': 'assets/images/admin.png',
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
                  height: 80,
                  width: 60,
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

  Widget _buildUpdateUserButton() {
    return Container(
      padding: const EdgeInsets.fromLTRB(60, 10, 60, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        color: Colors.deepOrange,
      ),
      child: const Text(
        "Update User",
        style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
      ),
    );
  }
}
