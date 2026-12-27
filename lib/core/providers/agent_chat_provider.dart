import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/agent_chat_service.dart';
import 'auth_provider.dart';

final agentChatServiceProvider = Provider<AgentChatService>((ref) => AgentChatService(ref.read(apiClientProvider)));

/// The conversation with the agent, kept while the app is open so closing the chat and opening it
/// again continues where it was. It is not stored on the phone or in an account.
final agentConversationProvider = StateProvider<List<AgentChatMessage>>((ref) => const []);
