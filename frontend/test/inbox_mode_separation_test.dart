import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/response_models/message_info.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/views/home.dart';
import 'package:petadoption/views/message_info.dart' as views;
import 'package:provider/provider.dart';

class _InboxTestApi implements IAPIService {
  final List<String> requestedRoles = [];
  bool includeUnfilteredMixedThreads = false;

  @override
  Future<ApiStatus> getMessages(MessageInfo message, {String? role}) async {
    requestedRoles.add(role ?? '');
    final allThreads = [
      {
        'user_id': '200',
        'name': 'Inquiring Adopter',
        'email': 'Inquiring Adopter',
        'last_message': 'Is Bella still available?',
        'message_time': DateTime(2026, 11, 15, 10, 0).toIso8601String(),
        'pet_id': '10',
        'pet_name': 'Bella',
        'donor_id': '100',
        'adopter_id': '200',
        'role': 'donor',
        'unread_count': 2,
      },
      {
        'user_id': '300',
        'name': 'Other Donor',
        'email': 'Other Donor',
        'last_message': 'You can meet Max tomorrow.',
        'message_time': DateTime(2026, 11, 15, 11, 0).toIso8601String(),
        'pet_id': '20',
        'pet_name': 'Max',
        'donor_id': '300',
        'adopter_id': '100',
        'role': 'adopter',
        'unread_count': 3,
      },
    ];

    if (includeUnfilteredMixedThreads || role == null || role.isEmpty) {
      return ApiStatus(errorCode: 'PA0004', data: allThreads);
    }

    final filtered =
        allThreads.where((t) => t['role'] == role.toLowerCase()).toList();
    return ApiStatus(errorCode: 'PA0004', data: filtered);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyInboxApi implements IAPIService {
  @override
  Future<ApiStatus> getMessages(MessageInfo message, {String? role}) async {
    return ApiStatus(errorCode: 'PA0004', data: []);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubGlobalService extends GlobalService {
  @override
  Future<void> getfavourites() async {}
}

class _StubDialogService extends DialogService {}

class _StubNavigationService extends NavigationService {}

class _StubMeetupModel extends SecureMeetupAdminViewModel {}

void main() {
  setUp(() async {
    await locator.reset();
    locator.registerSingleton<GlobalService>(_StubGlobalService());
    locator.registerSingleton<IDialogService>(_StubDialogService());
    locator.registerSingleton<NavigationService>(_StubNavigationService());
    locator.registerSingleton<SecureMeetupAdminViewModel>(_StubMeetupModel());
  });

  tearDown(() async {
    await locator.reset();
  });

  test(
      'MessageViewModel separates inbox threads, labels, empty states, and unread counts by active mode',
      () async {
    final api = _InboxTestApi();
    locator.registerSingleton<IAPIService>(api);
    final global = locator<GlobalService>();
    global.setuser(User(userId: '100', role: 'Donor', name: 'Dual User'));

    final vm = MessageViewModel();
    addTearDown(vm.dispose);

    // Starts in primary Donor Mode.
    await vm.getMessagesInfo();
    expect(api.requestedRoles.last, 'donor');
    expect(vm.isDonorMode, isTrue);
    expect(vm.inboxTitle, 'Donor Inbox');
    expect(vm.emptyInboxMessage, 'No adoption inquiries on your listed pets yet');
    expect(vm.filteredMessage?.length, 1);
    expect(vm.filteredMessage?.first.petName, 'Bella');
    expect(vm.unreadCount, 2);

    // Switch to Adopter Mode: stale Donor threads & badges clear immediately and reload for Adopter Mode.
    global.setActiveRole('Adopter');
    // Immediately after synchronous switch, stale donor threads are cleared.
    expect(vm.isDonorMode, isFalse);
    expect(vm.inboxTitle, 'Adopter Inbox');
    expect(vm.emptyInboxMessage, 'No messages with donors yet');

    await Future<void>.delayed(Duration.zero);
    expect(api.requestedRoles.last, 'adopter');
    expect(vm.filteredMessage?.length, 1);
    expect(vm.filteredMessage?.first.petName, 'Max');
    expect(vm.unreadCount, 3);

    // Client-side safeguard rejects mismatched threads even if backend returns mixed rows.
    api.includeUnfilteredMixedThreads = true;
    global.setActiveRole('Donor');
    await Future<void>.delayed(Duration.zero);
    expect(vm.filteredMessage?.length, 1);
    expect(vm.filteredMessage?.first.donorId, '100');
    expect(vm.unreadCount, 2);
  });

  testWidgets(
      'MessageInfo shows mode-specific empty text, consistent chat icon, and search empty state',
      (WidgetTester tester) async {
    locator.registerSingleton<IAPIService>(_EmptyInboxApi());
    final global = locator<GlobalService>();
    global.setuser(User(userId: '100', role: 'Donor', name: 'Dual User'));

    final vm = MessageViewModel();
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<MessageViewModel>.value(
          value: vm,
          child: const views.MessageInfo(),
        ),
      ),
    );
    await tester.pump();

    // Donor Mode with empty search: Donor empty message + chat_bubble_outline icon.
    expect(find.text('No adoption inquiries on your listed pets yet'),
        findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    expect(find.byIcon(Icons.pets_outlined), findsNothing);

    // Non-empty search query: shows search empty state.
    await tester.enterText(find.byType(TextField), 'bella');
    await tester.pump();
    expect(find.text('No matching conversations found.'), findsOneWidget);

    // Switching to Adopter Mode clears search query and shows Adopter empty state + chat icon.
    global.setActiveRole('Adopter');
    await tester.pump();
    await tester.pump();
    expect(find.text('No messages with donors yet'), findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    expect(find.byIcon(Icons.pets_outlined), findsNothing);
    expect(find.text('No matching conversations found.'), findsNothing);

    vm.stopInbox();
  });

  testWidgets(
      'CircleNavBar centers active icons (including MessageNavIcon with badge) inside the raised circle',
      (WidgetTester tester) async {
    for (int activeIndex = 0; activeIndex < 5; activeIndex++) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: CircleNavBar(
              activeIndex: activeIndex,
              height: 50,
              circleWidth: 50,
              color: const Color.fromARGB(255, 99, 34, 10),
              activeIcons: const [
                Center(child: Icon(Icons.pets, color: Colors.white)),
                Center(child: Icon(Icons.search, color: Colors.white)),
                Center(child: Icon(Icons.home, color: Colors.white)),
                Center(
                  child: MessageNavIcon(
                    icon: Icons.message,
                    unreadCount: 5,
                  ),
                ),
                Center(child: Icon(Icons.person, color: Colors.white)),
              ],
              inactiveIcons: const [
                Center(child: Icon(Icons.pets, color: Colors.white)),
                Center(child: Icon(Icons.search, color: Colors.white)),
                Center(child: Icon(Icons.home, color: Colors.white)),
                Center(
                  child: MessageNavIcon(
                    icon: Icons.message_rounded,
                    unreadCount: 5,
                  ),
                ),
                Center(child: Icon(Icons.person, color: Colors.white)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify the active icon sits at the exact center of the painted circle:
      // Circle center in CircleNavBar local coords is (xOffsetPercent * width, miniRadius),
      // where miniRadius = (circleWidth / 2 * 1.2) * 0.3 = 9.0 for circleWidth = 50.
      final navBarBox = tester.getRect(find.byType(CircleNavBar));
      final expectedX = navBarBox.left +
          navBarBox.width * (activeIndex / 5 + (1 / 5) / 2);
      const expectedMiniRadius = (50 / 2 * 1.2) * 0.3;
      final expectedY = navBarBox.top + expectedMiniRadius;

      final circleContainerFinder = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.constraints?.maxWidth == 50 &&
            w.constraints?.maxHeight == 50 &&
            w.transform != null,
      );
      expect(circleContainerFinder, findsOneWidget);
      final activeIconFinder = find.descendant(
        of: circleContainerFinder,
        matching: find.byType(Icon),
      );
      expect(activeIconFinder, findsOneWidget);
      final iconCenter = tester.getCenter(activeIconFinder);

      expect((iconCenter.dx - expectedX).abs(), lessThan(0.01),
          reason: 'Active tab $activeIndex X center mismatch');
      expect((iconCenter.dy - expectedY).abs(), lessThan(0.01),
          reason: 'Active tab $activeIndex Y center mismatch');
    }
  });
}
