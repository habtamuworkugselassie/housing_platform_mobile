import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/agent_chat_provider.dart';
import 'package:housing_platform_mobile/core/services/agent_chat_service.dart';
import 'package:housing_platform_mobile/features/agent/agent_chat_screen.dart';

/// Answers from memory and keeps what was sent. It never reaches the network.
class _Api extends ApiClient {
  String? path;
  Map<String, dynamic>? sent;
  dynamic answer = <String, dynamic>{'reply': ' Open Marketplace, then choose Addis Ababa. ', 'ai': true};
  @override
  Future<Response> post(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    this.path = path;
    sent = Map<String, dynamic>.from(data as Map);
    return Response(requestOptions: RequestOptions(path: path), data: answer, statusCode: 200);
  }
}

class FakeAgent extends AgentChatService {
  FakeAgent() : super(ApiClient());
  final asked = <List<AgentChatMessage>>[];
  final languages = <String>[];
  Object? failure;
  String reply = 'Bole is in Addis Ababa. Open Marketplace and choose Addis Ababa.';
  @override
  Future<String> ask(List<AgentChatMessage> conversation, {required String language}) async {
    asked.add(List.of(conversation));
    languages.add(language);
    if (failure != null) throw failure!;
    return reply;
  }
}

Future<ProviderContainer> pump(WidgetTester tester, FakeAgent agent, {Widget home = const AgentChatScreen()}) async {
  tester.view.physicalSize = const Size(1030, 2287.5);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [agentChatServiceProvider.overrideWithValue(agent)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: home)));
  await tester.pumpAndSettle();
  return container;
}

/// Selam, the Ethio Build Connect agent: the website's public chat, in the app with the same words.
void main() {
  test('asks the public address, with the app\'s language and that the reader is in the app', () async {
    final api = _Api();
    final reply = await AgentChatService(api).ask(const [
      AgentChatMessage(role: 'user', content: 'Apartment in Bole'),
      AgentChatMessage(role: 'assistant', content: 'Could not answer', failed: true),
      AgentChatMessage(role: 'user', content: 'To rent'),
    ], language: 'am');
    expect(api.path, '/public/support/chat');
    expect(api.sent!['locale'], 'am');
    expect(api.sent!['channel'], 'app');
    // A line the app wrote itself is not sent back as the agent's.
    expect(api.sent!['messages'], [
      {'role': 'user', 'content': 'Apartment in Bole'},
      {'role': 'user', 'content': 'To rent'},
    ]);
    expect(reply, 'Open Marketplace, then choose Addis Ababa.');
  });

  test('an answer that is not text is an empty answer, not a crash', () async {
    final api = _Api()..answer = <String, dynamic>{'ai': false};
    expect(await AgentChatService(api).ask(const [AgentChatMessage(role: 'user', content: 'Hi')], language: 'en'), '');
  });

  testWidgets('opens as Selam, with the website\'s greeting and suggested questions', (tester) async {
    await pump(tester, FakeAgent());
    expect(find.text('Selam'), findsOneWidget);
    expect(find.text('Your Ethio Build Connect agent'), findsOneWidget);
    expect(find.textContaining('I’m Selam, your Ethio Build Connect agent'), findsOneWidget);
    expect(find.textContaining('I’m an AI assistant'), findsOneWidget);
    expect(find.text('Try asking:'), findsOneWidget);
    expect(find.text('What does a verified company or property mean?'), findsOneWidget);
    expect(find.text('When is the Expo, and how do I register?'), findsOneWidget);
  });

  testWidgets('a typed question is sent with what was said before, and the answer is shown', (tester) async {
    final agent = FakeAgent();
    await pump(tester, agent);
    await tester.enterText(find.byKey(const Key('agent-draft')), ' Apartment in Bole ');
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();
    expect(agent.asked.single.map((m) => '${m.role}:${m.content}'), ['user:Apartment in Bole']);
    expect(agent.languages.single, 'en');
    expect(find.text('Apartment in Bole'), findsOneWidget);
    expect(find.textContaining('Bole is in Addis Ababa'), findsOneWidget);
    // Once the conversation is under way the suggestions make room for it.
    expect(find.text('Try asking:'), findsNothing);

    agent.reply = 'Are you renting or buying?';
    await tester.enterText(find.byKey(const Key('agent-draft')), 'Two bedrooms');
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();
    expect(agent.asked.last.map((m) => m.role), ['user', 'assistant', 'user']);
  });

  testWidgets('a suggested question is asked as it is written', (tester) async {
    final agent = FakeAgent();
    await pump(tester, agent);
    await tester.tap(find.byKey(const Key('agent-quick-4')));
    await tester.pumpAndSettle();
    expect(agent.asked.single.single.content, 'When is the Expo, and how do I register?');
  });

  testWidgets('nothing is sent for an empty question', (tester) async {
    final agent = FakeAgent();
    await pump(tester, agent);
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();
    expect(agent.asked, isEmpty);
  });

  testWidgets('a failure is shown above the box and the question stays, to ask again', (tester) async {
    final agent = FakeAgent()..failure = const ApiException('Too many requests. Please wait a moment.');
    await pump(tester, agent);
    await tester.enterText(find.byKey(const Key('agent-draft')), 'Apartment in Bole');
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();
    expect(find.text('Too many requests. Please wait a moment.'), findsOneWidget);
    expect(find.text('Apartment in Bole'), findsOneWidget);

    agent.failure = null;
    await tester.enterText(find.byKey(const Key('agent-draft')), 'Apartment in Bole');
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();
    expect(find.text('Too many requests. Please wait a moment.'), findsNothing);
    expect(find.textContaining('Bole is in Addis Ababa'), findsOneWidget);
  });

  testWidgets('the floating button opens the chat, and the conversation is still there on coming back', (tester) async {
    final agent = FakeAgent();
    await pump(tester, agent, home: const Scaffold(body: Align(alignment: Alignment.bottomRight, child: AgentLauncher())));
    await tester.tap(find.byKey(const Key('agent-launcher')));
    await tester.pumpAndSettle();
    expect(find.byType(AgentChatScreen), findsOneWidget);
    await tester.enterText(find.byKey(const Key('agent-draft')), 'Apartment in Bole');
    await tester.tap(find.byKey(const Key('agent-send')));
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(AgentChatScreen), findsNothing);
    await tester.tap(find.byKey(const Key('agent-launcher')));
    await tester.pumpAndSettle();
    expect(find.text('Apartment in Bole'), findsOneWidget);
    expect(find.textContaining('Bole is in Addis Ababa'), findsOneWidget);
  });
}
