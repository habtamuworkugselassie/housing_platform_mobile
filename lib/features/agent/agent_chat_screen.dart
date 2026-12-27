import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/agent_chat_provider.dart';
import '../../core/services/agent_chat_service.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/custom_back_button.dart';
import '../orders/widgets/order_widgets.dart';
import '../workspace/widgets/workspace_widgets.dart';

/// What Selam says first, in the app's language: the website's words (`common.supportChat.welcome`).
String agentWelcome() => tr(
    'Hello, I’m Selam, your Ethio Build Connect agent. Ask me about properties and buildings, companies in the directory, products and services, tenders, or the Expo, and I’ll point you to the right place. I’m an AI assistant: I can’t see your account or orders, and I never guess a price or availability.');

/// Questions offered before the first one is asked, in the app's language: the website's
/// (`common.supportChat.quickReplies`).
List<String> agentQuickReplies() => [
      tr('I’m looking for a place in a neighborhood (e.g. Bole)'),
      tr('I want to rent — what should I do first?'),
      tr('I want to buy — how do I search?'),
      tr('What does a verified company or property mean?'),
      tr('When is the Expo, and how do I register?'),
    ];

/// The round button that floats over every tab and opens the chat with Selam, as the website's
/// launcher does. It is the same for everyone, signed in or not.
class AgentLauncher extends StatelessWidget {
  const AgentLauncher({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('Chat with Selam, your Ethio Build Connect agent'),
      child: Material(
        color: AppTheme.primaryColor,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.goldBright, width: 2)),
        elevation: 4,
        shadowColor: Colors.black38,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('agent-launcher'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AgentChatScreen())),
          child: const SizedBox(width: 54, height: 54, child: Icon(LucideIcons.messageCircle, color: Colors.white, size: 24)),
        ),
      ),
    );
  }
}

/// The chat with Selam. The conversation is the provider's, so it survives closing this screen.
class AgentChatScreen extends ConsumerStatefulWidget {
  const AgentChatScreen({super.key});

  @override
  ConsumerState<AgentChatScreen> createState() => _AgentChatScreenState();
}

class _AgentChatScreenState extends ConsumerState<AgentChatScreen> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  bool _waiting = false;
  String? _error;

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || _waiting) return;
    final conversation = [...ref.read(agentConversationProvider), AgentChatMessage(role: 'user', content: text)];
    ref.read(agentConversationProvider.notifier).state = conversation;
    _draft.clear();
    setState(() {
      _waiting = true;
      _error = null;
    });
    _toLatest();
    try {
      final reply = await ref.read(agentChatServiceProvider).ask(conversation, language: currentLanguage);
      if (reply.isEmpty) throw const FormatException('empty');
      ref.read(agentConversationProvider.notifier).state = [...conversation, AgentChatMessage(role: 'assistant', content: reply)];
    } catch (e) {
      // The question stays in the conversation, so it can be asked again without retyping.
      if (mounted) setState(() => _error = failureText(e, 'Something went wrong. Please try again or use the contact form on the homepage.'));
    } finally {
      if (mounted) setState(() => _waiting = false);
      _toLatest();
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversation = ref.watch(agentConversationProvider);
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Selam', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          Text('Your Ethio Build Connect agent', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              key: const Key('agent-conversation'),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                _bubble(AgentChatMessage(role: 'assistant', content: agentWelcome()), welcome: true),
                for (var i = 0; i < conversation.length; i++) _bubble(conversation[i], index: i),
                if (_waiting)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('Thinking…', key: Key('agent-thinking'), style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                  ),
                if (conversation.isEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Try asking:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                  const SizedBox(height: 6),
                  for (final (i, question) in agentQuickReplies().indexed)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: ActionChip(
                          key: Key('agent-quick-$i'),
                          backgroundColor: AppTheme.violet50,
                          side: const BorderSide(color: AppTheme.violet100),
                          label: Text(question, style: const TextStyle(color: AppTheme.primaryColorDark, fontSize: 13)),
                          onPressed: _waiting ? null : () => _ask(question),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(color: AppTheme.surfaceColor, border: Border(top: BorderSide(color: AppTheme.borderColor))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_error != null) ...[InlineError(_error!), const SizedBox(height: 8)],
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    key: const Key('agent-draft'),
                    controller: _draft,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _ask,
                    decoration: InputDecoration(
                      hintText: trn('Your city or neighborhood, rent or buy, or any question…'),
                      counterText: '',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('agent-send'),
                  onPressed: _waiting ? null : () => _ask(_draft.text),
                  icon: _waiting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(LucideIcons.send, size: 18),
                  tooltip: trn('Send'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  /// The reader's lines on the right in violet, Selam's on the left, as in the agent messages.
  /// Selam's answers are the server's words and are shown as they come.
  Widget _bubble(AgentChatMessage m, {int? index, bool welcome = false}) {
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        key: Key(welcome ? 'agent-welcome' : 'agent-message-$index'),
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: m.mine ? AppTheme.violet50 : AppTheme.surfaceColor,
          border: Border.all(color: m.mine ? AppTheme.violet100 : AppTheme.borderColor),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(m.content, style: const TextStyle(color: AppTheme.textPrimary, height: 1.35)),
      ),
    );
  }
}
