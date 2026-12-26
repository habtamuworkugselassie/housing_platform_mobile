import '../network/api_client.dart';

/// One line of the conversation with the agent: the reader's, or the agent's answer.
class AgentChatMessage {
  /// As the server names it: `user` or `assistant`.
  final String role;
  final String content;

  /// A "could not answer" line is the app's, not the agent's: it is not sent back as history.
  final bool failed;

  const AgentChatMessage({required this.role, required this.content, this.failed = false});

  bool get mine => role == 'user';

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// Selam, the Ethio Build Connect agent: the same public chat as the website's
/// (`POST /public/support/chat`). It needs no sign-in and knows only what public pages show.
class AgentChatService {
  final ApiClient _api;
  AgentChatService(this._api);

  /// Sends the conversation so far and returns the agent's answer. [language] is the app's
  /// language, so the answer comes in it; `channel: app` tells the server the reader is in the
  /// app, whose menus are not the website's.
  Future<String> ask(List<AgentChatMessage> conversation, {required String language}) async {
    final data = (await _api.post('/public/support/chat', data: {
      'messages': [for (final m in conversation) if (!m.failed) m.toJson()],
      'locale': language,
      'channel': 'app',
    }))
        .data;
    final reply = data is Map ? data['reply'] : null;
    return reply is String ? reply.trim() : '';
  }
}
