import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/viewModel/admin_view_models/meetup_verification_model.dart';
import 'package:provider/provider.dart';

final scaffoldKey = GlobalKey<ScaffoldState>();

final Color darkBrown = const Color(0xFF4E342E);
final Color lightBrown = const Color(0xFFD7CCC8);
final Color whiteColor = Colors.white;

String _formatCurrency(num? amount) {
  if (amount == null || amount == 0) return 'PKR 0';
  final formatted = amount.toInt().toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  return 'PKR $formatted';
}

MeetupVerificationViewModel get _meetupModel =>
    locator<MeetupVerificationViewModel>();

class MeetupVerificationAdmin extends StatefulWidget {
  const MeetupVerificationAdmin({super.key});

  @override
  State<MeetupVerificationAdmin> createState() =>
      _MeetupVerificationAdminState();
}

class _MeetupVerificationAdminState extends State<MeetupVerificationAdmin> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    _meetupModel.getMeetupVerifications();
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MeetupVerificationViewModel>();
    final selectedStatusChip =
        switch (viewModel.verificationStatusFilter?.toLowerCase()) {
      'pending' => 'Pending',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => 'All',
    };

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'Meetup Verification',
            onBack: () => navigationService.pop(),
            onRefresh: () => viewModel.getMeetupVerifications(),
          ),
          Row(
            children: [
              Expanded(
                child: AdminSearchBar(
                  controller: _searchController,
                  onChanged: viewModel.setSearchQuery,
                  onClear: () => viewModel.setSearchQuery(''),
                  hintText: 'Search by meetup ID or user email...',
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
              child: viewModel.fiteredMeetups == null
                  ? _buildLoading()
                  : viewModel.fiteredMeetups!.isEmpty
                      ? _buildEmpty()
                      : _buildList(viewModel),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(MeetupVerificationViewModel vm) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: vm.fiteredMeetups!.length,
      itemBuilder: (context, index) {
        final meetup = vm.fiteredMeetups![index];

        final status = meetup.adopterVerificationStatus ?? "Pending";
        final paymentStatus = meetup.paymentStatus ?? "Not Paid";
        final userVerStatus = (meetup.userVerification?.verificationStatus ??
                meetup.adopterVerificationStatus ??
                "")
            .trim()
            .toLowerCase();
        final userVerificationStatus = userVerStatus == "approved"
            ? "Done"
            : (userVerStatus == "pending"
                ? "Pending"
                : (userVerStatus == "rejected" ? "Rejected" : "Not Done"));
        final applicationVerificationStatus =
            meetup.application?.verificationStatus ?? "Pending";
        final amount = meetup.paymentInfo?.amount ?? meetup.paymentAmount ?? 0;

        return AdminCard(
          onTap: () {
            vm.gotoMeetupVerificationDetails(meetup);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Meetup #${meetup.displayMeetupNumber ?? (index + 1)}",
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AdminTheme.textPrimary,
                    fontSize: 16),
              ),
              if (meetup.time != null || meetup.createdAt != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.access_time,
                        size: 15, color: AdminTheme.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        formatMeetupDateTime(meetup.time ?? meetup.createdAt),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AdminTheme.textMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildStatusChip(
                      "Admin Verification", status, Icons.verified_user),
                  _buildStatusChip("Payment", paymentStatus,
                      Icons.account_balance_wallet),
                  _buildStatusChip("User Verification",
                      userVerificationStatus, Icons.person),
                  _buildStatusChip("Application",
                      applicationVerificationStatus, Icons.description),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                "Payment Amount: ${_formatCurrency(amount)}",
                style: const TextStyle(
                    fontSize: 14, color: AdminTheme.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                meetup.displayApplicationNumber != null
                    ? "Application #${meetup.displayApplicationNumber}"
                    : (meetup.applicationId != null && meetup.applicationId!.isNotEmpty
                        ? "Application #${meetup.applicationId}"
                        : "Application: N/A"),
                style: const TextStyle(
                    fontSize: 14, color: AdminTheme.textMuted),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusChip(String label, String status, IconData icon) {
    IconData displayIcon = icon;
    Color color;

    switch (status.toLowerCase()) {
      case "approved":
      case "verified":
      case "done":
      case "paid":
        color = Colors.green.shade600;
        displayIcon = Icons.check_circle;
        break;
      case "rejected":
      case "not done":
      case "not paid":
        color = Colors.red.shade600;
        displayIcon = Icons.cancel;
        break;
      case "pending":
      default:
        color = Colors.orange.shade600;
        displayIcon = Icons.hourglass_bottom;
        break;
    }

    return AdminStatusBadge(
      label: "$label: ${status[0].toUpperCase()}${status.substring(1)}",
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: 0.12),
      icon: displayIcon,
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Text("No meetup verifications found",
          style:
              TextStyle(color: darkBrown.withValues(alpha: 0.7), fontSize: 16)),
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

  void _showFilter(BuildContext context, MeetupVerificationViewModel vm) {
    final verificationStatuses = [
      {"label": "All", "value": null},
      {"label": "Pending", "value": "pending"},
      {"label": "Approved", "value": "approved"},
      {"label": "Rejected", "value": "rejected"},
    ];

    final paymentStatuses = [
      {"label": "All", "value": null},
      {"label": "Paid", "value": "paid"},
      {"label": "Not Paid", "value": "not paid"},
    ];

    final userVerificationStatuses = [
      {"label": "All", "value": null},
      {"label": "Done", "value": "done"},
      {"label": "Pending", "value": "pending"},
      {"label": "Not Done", "value": "not done"},
    ];

    final applicationVerificationStatuses = [
      {"label": "All", "value": null},
      {"label": "Pending", "value": "pending"},
      {"label": "Approved", "value": "approved"},
      {"label": "Rejected", "value": "rejected"},
    ];

    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          String? selectedVerification = vm.verificationStatusFilter;
          String? selectedPayment = vm.paymentStatusFilter;
          String? selectedUserVerification = vm.userVerificationStatusFilter;
          String? selectedApplicationVerification =
              vm.applicationVerificationStatusFilter;

          return StatefulBuilder(
            builder: (context, setState) {
              return Container(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.98),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 14,
                        offset: const Offset(0, -4)),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        "Apply Filters",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 20),
                      ),
                      const SizedBox(height: 24),

                      // Verification Status
                      const Text(
                        "Admin Verification Status",
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: verificationStatuses.map((status) {
                          final isSelected =
                              selectedVerification == status["value"];
                          return ChoiceChip(
                            label: Text(status["label"] as String),
                            selected: isSelected,
                            selectedColor: darkBrown,
                            backgroundColor: lightBrown,
                            labelStyle: TextStyle(
                              color: isSelected ? whiteColor : darkBrown,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (bool selected) {
                              setState(() {
                                selectedVerification =
                                    selected ? status["value"] : null;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 24),

                      // Payment Status
                      const Text(
                        "Payment Status",
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: paymentStatuses.map((status) {
                          final isSelected = selectedPayment == status["value"];
                          return ChoiceChip(
                            label: Text(status["label"] as String),
                            selected: isSelected,
                            selectedColor: darkBrown,
                            backgroundColor: lightBrown,
                            labelStyle: TextStyle(
                              color: isSelected ? whiteColor : darkBrown,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (bool selected) {
                              setState(() {
                                selectedPayment =
                                    selected ? status["value"] : null;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 24),

                      // User Verification Status
                      const Text(
                        "User Verification Status",
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: userVerificationStatuses.map((status) {
                          final isSelected =
                              selectedUserVerification == status["value"];
                          return ChoiceChip(
                            label: Text(status["label"] as String),
                            selected: isSelected,
                            selectedColor: darkBrown,
                            backgroundColor: lightBrown,
                            labelStyle: TextStyle(
                              color: isSelected ? whiteColor : darkBrown,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (bool selected) {
                              setState(() {
                                selectedUserVerification =
                                    selected ? status["value"] : null;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 24),

                      // Application Verification Status
                      const Text(
                        "Application Verification Status",
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: applicationVerificationStatuses.map((status) {
                          final isSelected = selectedApplicationVerification ==
                              status["value"];
                          return ChoiceChip(
                            label: Text(status["label"] as String),
                            selected: isSelected,
                            selectedColor: darkBrown,
                            backgroundColor: lightBrown,
                            labelStyle: TextStyle(
                              color: isSelected ? whiteColor : darkBrown,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (bool selected) {
                              setState(() {
                                selectedApplicationVerification =
                                    selected ? status["value"] : null;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 30),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                                foregroundColor: darkBrown),
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text("Cancel"),
                          ),
                          const SizedBox(width: 16),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: darkBrown,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              vm.setVerificationStatusFilter(
                                  selectedVerification);
                              vm.setPaymentStatusFilter(selectedPayment);
                              vm.setUserVerificationStatusFilter(
                                  selectedUserVerification);
                              vm.setApplicationVerificationStatusFilter(
                                  selectedApplicationVerification);
                              Navigator.pop(context);
                            },
                            child: const Text("Apply",
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        });
  }
}
