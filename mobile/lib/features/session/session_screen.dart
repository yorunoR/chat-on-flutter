import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import 'chat_session_client.dart';
import 'chat_session_info.dart';

class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({
    super.key,
    required this.userUid,
    required this.onSelected,
  });

  final String userUid;
  final ValueChanged<ChatSessionInfo> onSelected;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  final _controller = TextEditingController();
  bool _creating = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_creating) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    final text = _controller.text.trim();
    final initialMessage = text.isEmpty ? null : text;
    try {
      final uid = await ref
          .read(chatSessionClientProvider)
          .createSession(
            userUid: widget.userUid,
            initialMessage: initialMessage,
          );
      if (!mounted) return;
      widget.onSelected(
        ChatSessionInfo(uid: uid, initialMessage: initialMessage),
      );
    } on UnauthorizedException catch (e) {
      await ref
          .read(authControllerProvider.notifier)
          .logout(error: '${e.message}。もう一度ログインしてください');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _logout() async {
    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'chat-on-hono',
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              widget.userUid,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _logout,
                        child: const Text('ログアウト'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('新しいセッション', style: theme.textTheme.titleLarge),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _controller,
                            minLines: 2,
                            maxLines: 5,
                            decoration: const InputDecoration(
                              labelText: '初期メッセージ (任意)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _creating ? null : _create,
                            child: const Text('作成して開始'),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
