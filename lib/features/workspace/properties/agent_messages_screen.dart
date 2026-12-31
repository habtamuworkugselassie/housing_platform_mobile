import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/property_workspace_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../widgets/workspace_widgets.dart';

String _when(DateTime d) {
  final l = d.toLocal();
  return '${shortDay(l)}, ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Buyers' conversations about the properties assigned to this agent. Pull down to refresh.
class AgentMessagesScreen extends ConsumerStatefulWidget {
  const AgentMessagesScreen({super.key});

  @override
  ConsumerState<AgentMessagesScreen> createState() => _AgentMessagesScreenState();
}

class _AgentMessagesScreenState extends ConsumerState<AgentMessagesScreen> {
  List<PropertyConversation>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ref.read(propertyWorkspaceServiceProvider).conversations();
      rows.sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Unable to load conversations.'));
    }
  }

  Future<void> _open(PropertyConversation c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationScreen(conversation: c)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Messages'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: rows == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const Text('Conversations about your assigned property listings.', style: TextStyle(color: AppTheme.textSecondary)),
                  const SizedBox(height: 12),
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: EmptyView(icon: LucideIcons.messageCircle, message: 'No buyer messages yet.'),
                    )
                  else
                    for (final c in rows)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: workspaceCard(),
                        child: Material(
                          color: Colors.transparent,
                          child: ListTile(
                            key: Key('conversation-${c.id}'),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
                            leading: const CircleAvatar(
                              backgroundColor: AppTheme.violet50,
                              child: Icon(LucideIcons.user, size: 18, color: AppTheme.primaryColorDark),
                            ),
                            title: Text(c.buyerName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                            subtitle: Text(c.propertyTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: c.updatedAt == null
                                ? null
                                : Text(shortDay(c.updatedAt!.toLocal()), style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                            onTap: () => _open(c),
                          ),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}

/// One conversation: the messages, newest at the bottom, and a box to answer. A message that
/// cannot be sent stays in the box with the reason above it.
class ConversationScreen extends ConsumerStatefulWidget {
  final PropertyConversation conversation;
  const ConversationScreen({super.key, required this.conversation});

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  List<ConversationMessage>? _messages;
  String? _loadError;
  String? _sendError;
  bool _sending = false;
  final _draft = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(propertyWorkspaceServiceProvider).messages(widget.conversation.id);
      if (mounted) setState(() => _messages = rows);
      _toEnd();
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Unable to load messages.'));
    }
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final sent = await ref.read(propertyWorkspaceServiceProvider).send(widget.conversation.id, text);
      if (!mounted) return;
      setState(() {
        _messages = [...?_messages, sent];
        _draft.clear();
      });
      _toEnd();
    } catch (e) {
      if (mounted) setState(() => _sendError = failureText(e, 'Unable to send message.'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authProvider).user?.userId;
    final messages = _messages;
    final c = widget.conversation;
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.buyerName, style: const TextStyle(fontSize: 16)),
          Text('Regarding: ${c.propertyTitle}', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: Column(children: [
        Expanded(
          child: messages == null
              ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    children: [
                      if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 8)],
                      if (messages.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: Center(child: Text('No messages in this conversation.', style: TextStyle(color: AppTheme.textSecondary))),
                        ),
                      for (final m in messages) _bubble(m, mine: me != null && m.senderUserId == me),
                    ],
                  ),
                ),
        ),
        if (!readOnly)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: const BoxDecoration(color: AppTheme.surfaceColor, border: Border(top: BorderSide(color: AppTheme.borderColor))),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_sendError != null) ...[InlineError(_sendError!), const SizedBox(height: 8)],
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: TextField(
                      key: const Key('message-draft'),
                      controller: _draft,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: trn('Write a reply'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('message-send'),
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(LucideIcons.send, size: 18),
                    tooltip: trn('Send'),
                  ),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _bubble(ConversationMessage m, {required bool mine}) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        key: Key('message-${m.id}'),
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: mine ? AppTheme.violet50 : AppTheme.surfaceColor,
          border: Border.all(color: mine ? AppTheme.violet100 : AppTheme.borderColor),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (m.senderName.isNotEmpty) Text(m.senderName, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          Text(m.message, style: const TextStyle(color: AppTheme.textPrimary)),
          if (m.createdAt != null)
            Align(
              alignment: Alignment.centerRight,
              child: Text(_when(m.createdAt!), style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
            ),
        ]),
      ),
    );
  }
}
