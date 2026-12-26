import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/session/chat_session_info.dart';
import 'features/session/session_screen.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'chat-on-hono',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const AppHome(),
    );
  }
}

class AppHome extends ConsumerWidget {
  const AppHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return auth.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) =>
          Scaffold(body: Center(child: Text('起動に失敗しました: $error'))),
      data: (state) {
        final userUid = state.userUid;
        if (userUid == null) return const LoginScreen();
        return _UserHome(key: ValueKey(userUid), userUid: userUid);
      },
    );
  }
}

class _UserHome extends StatefulWidget {
  const _UserHome({super.key, required this.userUid});

  final String userUid;

  @override
  State<_UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<_UserHome> {
  ChatSessionInfo? _session;

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session != null) {
      return ChatScreen(
        session: session,
        onLeave: () => setState(() => _session = null),
      );
    }
    return SessionScreen(
      userUid: widget.userUid,
      onSelected: (selected) => setState(() => _session = selected),
    );
  }
}
