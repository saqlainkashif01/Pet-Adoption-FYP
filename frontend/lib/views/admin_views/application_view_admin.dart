import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/viewModel/application_view_model.dart';
import 'package:provider/provider.dart';

class ApplicationAdmin extends StatelessWidget {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController searchController = TextEditingController();

  final Color darkBrown = const Color(0xFF4E342E);
  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color whiteColor = Colors.white;

  ApplicationAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ApplicationViewModel>();

    final selectedStatusChip =
        switch (viewModel.verificationStatusFilter?.toLowerCase()) {
      'pending' => 'Pending',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => 'All',
    };

    return StatefulWrapper(
      onInit: () => viewModel.getApplications(),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: AdminTheme.bgCream,
        body: Column(
          children: [
            AdminHeader(
              title: 'Application Management',
              onBack: () => Navigator.pop(context),
              onRefresh: viewModel.getApplications,
            ),
            Row(
              children: [
                Expanded(
                  child: AdminSearchBar(
                    controller: searchController,
                    onChanged: viewModel.setSearchQuery,
                    onClear: () => viewModel.setSearchQuery(''),
                    hintText: 'Search by user email...',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 16, top: 4),
                  child: Material(
                    color: AdminTheme.espressoDark,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      onTap: () => _showFilter(context, viewModel),
                      borderRadius: BorderRadius.circular(24),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.filter_list,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            AdminFilterChips(
              options: const ['All', 'Pending', 'Approved', 'Rejected'],
              selected: selectedStatusChip,
              onSelected: (val) => viewModel.setVerificationStatusFilter(
                val == 'All' ? null : val.toLowerCase(),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: viewModel.loadError != null
                    ? Center(child: Text(viewModel.loadError!))
                    : viewModel.filteredApplications == null
                        ? _buildLoading()
                        : viewModel.filteredApplications!.isEmpty
                            ? _buildEmpty()
                            : _buildList(viewModel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(ApplicationViewModel viewModel) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: viewModel.filteredApplications!.length,
      itemBuilder: (context, index) {
        final app = viewModel.filteredApplications![index];
        final user = app.user;

        return AdminCard(
          onTap: () {
            _showApplicationDetails(context, app, viewModel);
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Image.network(
                  user?.profileImage ?? "",
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.asset(
                    "assets/images/noprofile.png",
                    width: 50,
                    height: 50,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.email ?? "No Email",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AdminTheme.textPrimary,
                        fontSize: 14,
                      ),
                      softWrap: true,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        AdminStatusBadge(
                          label: user?.role ?? "Unknown",
                        ),
                        _buildStatusChip(app.verificationStatus ?? "",
                            app: app),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Profession: ${app.profession ?? "N/A"}",
                      style: const TextStyle(
                          fontSize: 12, color: AdminTheme.textPrimary),
                    ),
                    Text(
                      "Phone: ${user?.phoneNumber ?? ''}",
                      style: const TextStyle(
                          fontSize: 12, color: AdminTheme.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusChip(String status, {ApplicationModel? app}) {
    final lowerStatus = status.toLowerCase().trim();
    final user = app?.user;
    final isApplicantVerified =
        (user?.role ?? '').toLowerCase() == 'ngo' ||
        user?.isNgo == true ||
        ['verified', 'approved', 'valid', 'done'].contains((user?.verificationStatus ?? '').toLowerCase());

    String displayLabel = status;
    IconData icon;
    Color color;

    if (lowerStatus == "approved") {
      displayLabel = "Approved";
      icon = Icons.check_circle;
      color = Colors.green;
    } else if (lowerStatus == "rejected") {
      displayLabel = "Rejected";
      icon = Icons.cancel;
      color = Colors.red;
    } else if (lowerStatus.contains("pending")) {
      icon = Icons.hourglass_empty;
      color = Colors.orange;
      if (isApplicantVerified) {
        displayLabel = "Pending Donor Approval";
      } else if (lowerStatus.contains("identity") || lowerStatus.contains("verification")) {
        displayLabel = "Pending Identity Verification";
      } else {
        displayLabel = "Pending Donor Approval";
      }
    } else {
      icon = Icons.hourglass_empty;
      color = Colors.orange;
    }

    return AdminStatusBadge(
      label: displayLabel,
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: 0.12),
      icon: icon,
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Text("No adoption applications found. Adopters submit these from their meetup's application section.",textAlign:TextAlign.center,
          style:
              TextStyle(color: darkBrown.withValues(alpha: 0.7), fontSize: 14)),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CupertinoActivityIndicator(
        radius: 16,
        color: Color(0xFF3E2723),
      ),
    );
  }

  void _showFilter(BuildContext context, ApplicationViewModel viewModel) {
    final statuses = [
      {"label": "All", "icon": Icons.all_inclusive, "color": Colors.blueGrey},
      {"label": "Approved", "icon": Icons.check_circle, "color": Colors.green},
      {"label": "Rejected", "icon": Icons.cancel, "color": Colors.red},
      {
        "label": "Pending",
        "icon": Icons.hourglass_empty,
        "color": Colors.orange
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, -3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Apply Filters",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: statuses.map((status) {
                  final isSelected = viewModel.verificationStatusFilter ==
                      (status["label"] == "All"
                          ? null
                          : (status["label"] as String).toLowerCase());

                  return ChoiceChip(
                    avatar: Icon(
                      status["icon"] as IconData,
                      size: 18,
                      color:
                          isSelected ? Colors.white : status["color"] as Color,
                    ),
                    label: Text(
                      status["label"] as String,
                      style: TextStyle(
                        fontSize: 13,
                        color: isSelected
                            ? Colors.white
                            : status["color"] as Color,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: status["color"] as Color,
                    backgroundColor: Colors.grey.shade200,
                    onSelected: (_) {
                      viewModel.setVerificationStatusFilter(
                        status["label"] == "All"
                            ? null
                            : (status["label"] as String).toLowerCase(),
                      );
                      Navigator.pop(context);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showApplicationDetails(BuildContext context, ApplicationModel app,
      ApplicationViewModel viewModel) {
    final user = app.user;
    final isNgo =
        (user?.role ?? '').toLowerCase() == 'ngo' || user?.isNgo == true;
    final hasMeetup = app.meetupId != null && app.meetupId!.isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFAF7F2),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  // Drag handle
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  // Header
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF5D1F00),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.assignment_outlined,
                                  color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              "Application Review",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF5D1F00),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close,
                              color: Color(0xFF5D1F00)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Color(0xFFD7CCC8)),

                  // Scrollable Content
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      children: [
                        // 1. Applicant Info Card
                        _buildSectionHeader(
                            Icons.person_outline, "Applicant Info"),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFD7CCC8)),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              )
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(24),
                                    child: Image.network(
                                      user?.profileImage ?? "",
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Image.asset(
                                        "assets/images/noprofile.png",
                                        width: 48,
                                        height: 48,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user?.name?.isNotEmpty == true
                                              ? user!.name!
                                              : (user?.orgName ?? "Applicant"),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF3D1B00),
                                          ),
                                        ),
                                        Text(
                                          user?.email ?? "No email",
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Role badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: isNgo
                                          ? const Color(0xFFE8F5E9)
                                          : const Color(0xFFEFEBE9),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isNgo
                                            ? const Color(0xFF81C784)
                                            : const Color(0xFFBCAAA4),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isNgo
                                              ? Icons.verified_user
                                              : Icons.person,
                                          size: 14,
                                          color: isNgo
                                              ? const Color(0xFF2E7D32)
                                              : const Color(0xFF4E342E),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isNgo ? "Verified NGO" : "Adopter",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: isNgo
                                                ? const Color(0xFF2E7D32)
                                                : const Color(0xFF4E342E),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              _buildInfoRow(
                                  "Phone",
                                  user?.phoneNumber?.isNotEmpty == true
                                      ? user!.phoneNumber!
                                      : "Not provided"),
                              if (user?.orgName?.isNotEmpty == true) ...[
                                const SizedBox(height: 6),
                                _buildInfoRow("Organization", user!.orgName!),
                              ],
                              if (user?.registrationNumber?.isNotEmpty ==
                                  true) ...[
                                const SizedBox(height: 6),
                                _buildInfoRow("Registration #",
                                    user!.registrationNumber!),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 2. Verification Status Section
                        _buildSectionHeader(
                            Icons.security_outlined, "Verification Status"),
                        const SizedBox(height: 8),
                        if (isNgo)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFF81C784)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.verified,
                                    color: Color(0xFF2E7D32), size: 24),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "Verified NGO / Shelter",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Color(0xFF2E7D32),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        "Registered shelter organization. Personal CNIC upload is not required for verified shelters.",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF1B5E20),
                                        ),
                                      ),
                                      if (user?.verificationDocUrl != null &&
                                          user!.verificationDocUrl!
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          "Verification Document on File",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green.shade900,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          FutureBuilder<ApiStatus>(
                            future: locator<IAPIService>()
                                .getUserVerificationByUserId(
                                    UserVerification(userId: app.userId ?? "")),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CupertinoActivityIndicator(
                                      radius: 12,
                                      color: Color(0xFF3E2723),
                                    ),
                                  ),
                                );
                              }

                              final res = snapshot.data;
                              UserVerification? uv;
                              if (res != null &&
                                  res.errorCode == "PA0004" &&
                                  res.data != null &&
                                  res.data is Map) {
                                try {
                                  uv = UserVerification.fromJson(
                                      res.data as Map<String, dynamic>);
                                } catch (_) {}
                              }

                              if (uv == null ||
                                  (uv.cnicPic == null &&
                                      uv.cnicNumber == null &&
                                      uv.verificationStatus == null)) {
                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF8E1),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                        color: const Color(0xFFFFD54F)),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.badge_outlined,
                                          color: Color(0xFFF57F17), size: 24),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "CNIC Not Provided",
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFFE65100),
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              "Applicant has not uploaded CNIC identity documents yet.",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF5D4037),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              final isApproved = (uv.verificationStatus ?? '')
                                      .toLowerCase() ==
                                  'approved';
                              final isRejected = (uv.verificationStatus ?? '')
                                      .toLowerCase() ==
                                  'rejected';
                              final statusColor = isApproved
                                  ? const Color(0xFF2E7D32)
                                  : (isRejected
                                      ? const Color(0xFFC62828)
                                      : const Color(0xFFEF6C00));
                              final statusBg = isApproved
                                  ? const Color(0xFFE8F5E9)
                                  : (isRejected
                                      ? const Color(0xFFFFEBEE)
                                      : const Color(0xFFFFF3E0));

                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: const Color(0xFFD7CCC8)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.badge,
                                                color: Color(0xFF4E342E),
                                                size: 20),
                                            const SizedBox(width: 8),
                                            Text(
                                              uv.cnicNumber?.isNotEmpty == true
                                                  ? "CNIC: ${uv.cnicNumber}"
                                                  : "CNIC Verification",
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFF3D1B00),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: statusBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            uv.verificationStatus ?? "Pending",
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              color: statusColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (uv.address?.isNotEmpty == true) ...[
                                      const SizedBox(height: 8),
                                      _buildInfoRow("Address", uv.address!),
                                    ],
                                    if (uv.cnicPic != null ||
                                        uv.cnicBackPic != null) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          if (uv.cnicPic != null)
                                            Expanded(
                                              child: _buildCnicThumbnail(
                                                  "CNIC Front", uv.cnicPic!),
                                            ),
                                          if (uv.cnicPic != null &&
                                              uv.cnicBackPic != null)
                                            const SizedBox(width: 8),
                                          if (uv.cnicBackPic != null)
                                            Expanded(
                                              child: _buildCnicThumbnail(
                                                  "CNIC Back", uv.cnicBackPic!),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: 20),

                        // 3. Application Answers Section
                        _buildSectionHeader(
                            Icons.quiz_outlined, "Application Answers"),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFD7CCC8)),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              )
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.pets,
                                          color: Color(0xFF5D1F00), size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        app.petName?.isNotEmpty == true
                                            ? app.petName!
                                            : "Pet Adoption",
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Color(0xFF3D1B00),
                                        ),
                                      ),
                                    ],
                                  ),
                                  _buildStatusChip(
                                      app.verificationStatus ?? "Pending",
                                      app: app),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              _buildInfoRow(
                                  "Profession / Occupation",
                                  app.profession?.isNotEmpty == true
                                      ? app.profession!
                                      : "Not specified"),
                              const SizedBox(height: 8),
                              _buildInfoRow(
                                  "Living Environment",
                                  app.livingEnvironment?.isNotEmpty == true
                                      ? app.livingEnvironment!
                                      : (isNgo
                                          ? "Verified Shelter Facility"
                                          : "Residential")),
                              const SizedBox(height: 8),
                              _buildInfoRow(
                                  "Experience & Household",
                                  app.experience?.isNotEmpty == true
                                      ? app.experience!
                                      : (isNgo
                                          ? "Experienced Shelter Caregiver"
                                          : "Family Pet Care")),
                              const SizedBox(height: 8),
                              _buildInfoRow(
                                  "Reason for Adopting",
                                  app.reason?.isNotEmpty == true
                                      ? app.reason!
                                      : "Not specified"),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 4. Meetup Status Section
                        _buildSectionHeader(
                            Icons.handshake_outlined, "Meetup Status"),
                        const SizedBox(height: 8),
                        if (hasMeetup)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: const Color(0xFF5D1F00), width: 1.5),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.event_available,
                                    color: Color(0xFF5D1F00), size: 24),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Linked Meetup #${app.meetupId}",
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFF5D1F00),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        "A physical handover meetup session is scheduled.",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF5D1F00),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                  ),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text("View Meetup",
                                      style: TextStyle(fontSize: 12)),
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    viewModel.gotoApplicatiopage(
                                        user?.userId ?? "", app);
                                  },
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFEBE9),
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: const Color(0xFFD7CCC8)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.schedule,
                                    color: Color(0xFF8D6E63), size: 24),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Meetup not scheduled yet",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Color(0xFF5D4037),
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        "This application is not linked to a scheduled meetup session yet.",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF8D6E63),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF5D1F00)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5D1F00),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF3E2723),
          ),
        ),
      ],
    );
  }

  Widget _buildCnicThumbnail(String label, String imageUrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            imageUrl,
            height: 70,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              height: 70,
              color: Colors.grey.shade200,
              child: const Center(
                child: Icon(Icons.broken_image, color: Colors.grey, size: 24),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
