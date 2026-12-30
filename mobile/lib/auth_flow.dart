import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const _defaultApiBaseUrl = String.fromEnvironment('PADDY_API_BASE_URL');

class PaddyAuthSession {
  const PaddyAuthSession({
    required this.token,
    required this.apiBaseUrl,
    required this.needsWorkspaceSetup,
    this.workspaces = const [],
  });

  final String token;
  final String apiBaseUrl;
  final bool needsWorkspaceSetup;
  final List<Map<String, dynamic>> workspaces;
}

class PaddyAuthService {
  PaddyAuthService({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? FlutterSecureStorage();

  static const _tokenKey = 'paddy.session.token';
  static const _apiUrlKey = 'paddy.session.api_url';
  static const _workspaceSetupKey = 'paddy.session.needs_workspace_setup';
  static final Future<void> _googleInitialization =
      GoogleSignIn.instance.initialize(
    serverClientId:
        _googleServerClientId.isEmpty ? null : _googleServerClientId,
  );

  final http.Client _client;
  final FlutterSecureStorage _storage;

  String _normalizeApiUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const FormatException('Server address durust nahi hai.');
    }
    final isLocalDevelopment = uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' && isLocalDevelopment)) {
      throw const FormatException('Server address HTTPS hona zaroori hai.');
    }
    return uri.toString().replaceFirst(RegExp(r'/+
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      // A non-JSON proxy response is handled as a generic service error.
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = body['detail'];
      throw Exception(
        detail is String ? detail : 'Server se rabta nahi ho saka.',
      );
    }
    return body;
  }

  List<Map<String, dynamic>> _workspacesFrom(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<PaddyAuthSession> signIn(String apiUrl) async {
    final baseUrl = _normalizeApiUrl(apiUrl);
    await _googleInitialization;
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw Exception('Is device par Google sign-in available nahi.');
    }

    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Google verification token nahi mila.');
    }

    final response = await _client
        .post(
          Uri.parse('$baseUrl/auth/google'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'credential': idToken}),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeResponse(response);
    final token = body['access_token'];
    final user = body['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw Exception('Server ka login response durust nahi.');
    }

    final needsSetup = user['needs_workspace_setup'] == true;
    final workspaces = _workspacesFrom(body['workspaces']);
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _apiUrlKey, value: baseUrl);
    await _storage.write(
      key: _workspaceSetupKey,
      value: needsSetup.toString(),
    );
    return PaddyAuthSession(
      token: token,
      apiBaseUrl: baseUrl,
      needsWorkspaceSetup: needsSetup,
      workspaces: workspaces,
    );
  }

  Future<PaddyAuthSession?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    final apiUrl = await _storage.read(key: _apiUrlKey);
    if (token == null || apiUrl == null) return null;

    final response = await _client
        .get(
          Uri.parse('$apiUrl/auth/me'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      await clearLocalSession();
      return null;
    }
    final body = _decodeResponse(response);
    final user = body['user'];
    if (user is! Map<String, dynamic>) {
      throw Exception('Server ka account response durust nahi.');
    }
    final needsSetup = user['needs_workspace_setup'] == true;
    final workspaces = _workspacesFrom(body['workspaces']);
    await _storage.write(
      key: _workspaceSetupKey,
      value: needsSetup.toString(),
    );
    return PaddyAuthSession(
      token: token,
      apiBaseUrl: apiUrl,
      needsWorkspaceSetup: needsSetup,
      workspaces: workspaces,
    );
  }

  Future<List<Map<String, dynamic>>> createWorkspace({
    required PaddyAuthSession session,
    required String name,
    required String type,
  }) async {
    final response = await _client
        .post(
          Uri.parse('${session.apiBaseUrl}/auth/workspace'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.token}',
          },
          body: jsonEncode({'name': name.trim(), 'workspace_type': type}),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeResponse(response);
    await _storage.write(key: _workspaceSetupKey, value: 'false');
    return _workspacesFrom(body['workspaces']);
  }

  Future<void> signOut(PaddyAuthSession session) async {
    Object? revokeError;
    try {
      final response = await _client
          .post(
            Uri.parse('${session.apiBaseUrl}/auth/logout'),
            headers: {'Authorization': 'Bearer ${session.token}'},
          )
          .timeout(const Duration(seconds: 10));
      _decodeResponse(response);
    } on Object catch (error) {
      revokeError = error;
    } finally {
      await clearLocalSession();
      try {
        await GoogleSignIn.instance.signOut();
      } on Object {
        // Local Paddy session is still cleared if Google sign-out fails.
      }
    }
    if (revokeError != null) {
      throw Exception(
        'Phone se logout ho gaya, lekin server par session revoke nahi ho saka.',
      );
    }
  }

  Future<void> clearLocalSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _apiUrlKey);
    await _storage.delete(key: _workspaceSetupKey);
  }

  void dispose() => _client.close();
}

class AuthGate extends StatefulWidget {
  const AuthGate({required this.homeBuilder, super.key});

  final Widget Function(
    BuildContext context,
    Future<void> Function() onLogout,
    List<Map<String, dynamic>> workspaces,
  ) homeBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = PaddyAuthService();
  PaddyAuthSession? _session;
  bool _loading = true;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    setState(() {
      _loading = true;
      _restoreError = null;
    });
    try {
      final session = await _auth.restoreSession();
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _restoreError =
            'Server se rabta nahi ho raha. Internet ya server connection check karein.';
        _loading = false;
      });
    }
  }

  void _signedIn(PaddyAuthSession session) {
    setState(() => _session = session);
  }

  void _workspaceCreated(List<Map<String, dynamic>> workspaces) {
    final session = _session;
    if (session == null) return;
    setState(() {
      _session = PaddyAuthSession(
        token: session.token,
        apiBaseUrl: session.apiBaseUrl,
        needsWorkspaceSetup: false,
        workspaces: workspaces,
      );
    });
  }

  Future<void> _signOut() async {
    final session = _session;
    if (session == null) return;
    setState(() => _session = null);
    try {
      await _auth.signOut(session);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Phone se logout ho gaya; server session revoke nahi ho saka.',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_restoreError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 16),
                Text(_restoreError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _restore,
                  child: const Text('Dobara koshish'),
                ),
                TextButton(
                  onPressed: () async {
                    await _auth.clearLocalSession();
                    if (mounted) setState(() => _restoreError = null);
                  },
                  child: const Text('Doosray account se login'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final session = _session;
    if (session == null) {
      return LoginPage(auth: _auth, onSignedIn: _signedIn);
    }
    if (session.needsWorkspaceSetup) {
      return WorkspaceSetupPage(
        auth: _auth,
        session: session,
        onComplete: _workspaceCreated,
        onSignOut: _signOut,
      );
    }
    return widget.homeBuilder(context, _signOut, session.workspaces);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.auth,
    required this.onSignedIn,
    super.key,
  });

  final PaddyAuthService auth;
  final ValueChanged<PaddyAuthSession> onSignedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _serverController;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _serverController = TextEditingController(text: _defaultApiBaseUrl);
  }

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await widget.auth.signIn(_serverController.text);
      if (mounted) widget.onSignedIn(session);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.grass, size: 64, color: Color(0xFF246B45)),
                  const SizedBox(height: 18),
                  const Text(
                    'Paddy App',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Digital Munshi — aap ka apna hisaab kitab.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _serverController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Paddy server address',
                      hintText: 'https://your-server.example',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _signIn,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _busy
                            ? 'Login ho raha hai...'
                            : 'Google se Sign Up / Login',
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'Aap ka Google password Paddy App ko nahi diya jata. Login Google verify karta hai.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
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

class WorkspaceSetupPage extends StatefulWidget {
  const WorkspaceSetupPage({
    required this.auth,
    required this.session,
    required this.onComplete,
    required this.onSignOut,
    super.key,
  });

  final PaddyAuthService auth;
  final PaddyAuthSession session;
  final ValueChanged<List<Map<String, dynamic>>> onComplete;
  final VoidCallback onSignOut;

  @override
  State<WorkspaceSetupPage> createState() => _WorkspaceSetupPageState();
}

class _WorkspaceSetupPageState extends State<WorkspaceSetupPage> {
  final _nameController = TextEditingController();
  String _type = 'farmer';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _error = 'Workspace ka naam likhein.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final workspaces = await widget.auth.createWorkspace(
        session: widget.session,
        name: _nameController.text,
        type: _type,
      );
      if (!mounted) return;
      widget.onComplete(workspaces);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pehli setup'),
        actions: [
          TextButton(onPressed: widget.onSignOut, child: const Text('Logout')),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Aap ka kaam kis qisam ka hai?',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Apna workspace banayein. Baad mein team members add ho sakenge.',
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Farm ya business ka naam',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Workspace ki qisam',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'farmer',
                  child: Text('Farmer / Kisan'),
                ),
                DropdownMenuItem(
                  value: 'trader',
                  child: Text('Trader / Aarthi'),
                ),
                DropdownMenuItem(
                  value: 'mixed',
                  child: Text('Dono / Mixed'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _type = value);
                    },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _create,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_busy ? 'Ban raha hai...' : 'Workspace banayein'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
), '');
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      // A non-JSON proxy response is handled as a generic service error.
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = body['detail'];
      throw Exception(
        detail is String ? detail : 'Server se rabta nahi ho saka.',
      );
    }
    return body;
  }

  List<Map<String, dynamic>> _workspacesFrom(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<PaddyAuthSession> signIn(String apiUrl) async {
    final baseUrl = _normalizeApiUrl(apiUrl);
    await _googleInitialization;
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw Exception('Is device par Google sign-in available nahi.');
    }

    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Google verification token nahi mila.');
    }

    final response = await _client
        .post(
          Uri.parse('$baseUrl/auth/google'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'credential': idToken}),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeResponse(response);
    final token = body['access_token'];
    final user = body['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw Exception('Server ka login response durust nahi.');
    }

    final needsSetup = user['needs_workspace_setup'] == true;
    final workspaces = _workspacesFrom(body['workspaces']);
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _apiUrlKey, value: baseUrl);
    await _storage.write(
      key: _workspaceSetupKey,
      value: needsSetup.toString(),
    );
    return PaddyAuthSession(
      token: token,
      apiBaseUrl: baseUrl,
      needsWorkspaceSetup: needsSetup,
      workspaces: workspaces,
    );
  }

  Future<PaddyAuthSession?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    final apiUrl = await _storage.read(key: _apiUrlKey);
    if (token == null || apiUrl == null) return null;

    final response = await _client
        .get(
          Uri.parse('$apiUrl/auth/me'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      await clearLocalSession();
      return null;
    }
    final body = _decodeResponse(response);
    final user = body['user'];
    if (user is! Map<String, dynamic>) {
      throw Exception('Server ka account response durust nahi.');
    }
    final needsSetup = user['needs_workspace_setup'] == true;
    final workspaces = _workspacesFrom(body['workspaces']);
    await _storage.write(
      key: _workspaceSetupKey,
      value: needsSetup.toString(),
    );
    return PaddyAuthSession(
      token: token,
      apiBaseUrl: apiUrl,
      needsWorkspaceSetup: needsSetup,
      workspaces: workspaces,
    );
  }

  Future<List<Map<String, dynamic>>> createWorkspace({
    required PaddyAuthSession session,
    required String name,
    required String type,
  }) async {
    final response = await _client
        .post(
          Uri.parse('${session.apiBaseUrl}/auth/workspace'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.token}',
          },
          body: jsonEncode({'name': name.trim(), 'workspace_type': type}),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeResponse(response);
    await _storage.write(key: _workspaceSetupKey, value: 'false');
    return _workspacesFrom(body['workspaces']);
  }

  Future<void> signOut(PaddyAuthSession session) async {
    Object? revokeError;
    try {
      final response = await _client
          .post(
            Uri.parse('${session.apiBaseUrl}/auth/logout'),
            headers: {'Authorization': 'Bearer ${session.token}'},
          )
          .timeout(const Duration(seconds: 10));
      _decodeResponse(response);
    } on Object catch (error) {
      revokeError = error;
    } finally {
      await clearLocalSession();
      try {
        await GoogleSignIn.instance.signOut();
      } on Object {
        // Local Paddy session is still cleared if Google sign-out fails.
      }
    }
    if (revokeError != null) {
      throw Exception(
        'Phone se logout ho gaya, lekin server par session revoke nahi ho saka.',
      );
    }
  }

  Future<void> clearLocalSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _apiUrlKey);
    await _storage.delete(key: _workspaceSetupKey);
  }

  void dispose() => _client.close();
}

class AuthGate extends StatefulWidget {
  const AuthGate({required this.homeBuilder, super.key});

  final Widget Function(
    BuildContext context,
    Future<void> Function() onLogout,
    List<Map<String, dynamic>> workspaces,
  ) homeBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = PaddyAuthService();
  PaddyAuthSession? _session;
  bool _loading = true;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    setState(() {
      _loading = true;
      _restoreError = null;
    });
    try {
      final session = await _auth.restoreSession();
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _restoreError =
            'Server se rabta nahi ho raha. Internet ya server connection check karein.';
        _loading = false;
      });
    }
  }

  void _signedIn(PaddyAuthSession session) {
    setState(() => _session = session);
  }

  void _workspaceCreated(List<Map<String, dynamic>> workspaces) {
    final session = _session;
    if (session == null) return;
    setState(() {
      _session = PaddyAuthSession(
        token: session.token,
        apiBaseUrl: session.apiBaseUrl,
        needsWorkspaceSetup: false,
        workspaces: workspaces,
      );
    });
  }

  Future<void> _signOut() async {
    final session = _session;
    if (session == null) return;
    setState(() => _session = null);
    try {
      await _auth.signOut(session);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Phone se logout ho gaya; server session revoke nahi ho saka.',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_restoreError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 16),
                Text(_restoreError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _restore,
                  child: const Text('Dobara koshish'),
                ),
                TextButton(
                  onPressed: () async {
                    await _auth.clearLocalSession();
                    if (mounted) setState(() => _restoreError = null);
                  },
                  child: const Text('Doosray account se login'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final session = _session;
    if (session == null) {
      return LoginPage(auth: _auth, onSignedIn: _signedIn);
    }
    if (session.needsWorkspaceSetup) {
      return WorkspaceSetupPage(
        auth: _auth,
        session: session,
        onComplete: _workspaceCreated,
        onSignOut: _signOut,
      );
    }
    return widget.homeBuilder(context, _signOut, session.workspaces);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.auth,
    required this.onSignedIn,
    super.key,
  });

  final PaddyAuthService auth;
  final ValueChanged<PaddyAuthSession> onSignedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _serverController;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _serverController = TextEditingController(text: _defaultApiBaseUrl);
  }

  @override
  void dispose() {
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await widget.auth.signIn(_serverController.text);
      if (mounted) widget.onSignedIn(session);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.grass, size: 64, color: Color(0xFF246B45)),
                  const SizedBox(height: 18),
                  const Text(
                    'Paddy App',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Digital Munshi — aap ka apna hisaab kitab.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _serverController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Paddy server address',
                      hintText: 'https://your-server.example',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _signIn,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _busy
                            ? 'Login ho raha hai...'
                            : 'Google se Sign Up / Login',
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'Aap ka Google password Paddy App ko nahi diya jata. Login Google verify karta hai.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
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

class WorkspaceSetupPage extends StatefulWidget {
  const WorkspaceSetupPage({
    required this.auth,
    required this.session,
    required this.onComplete,
    required this.onSignOut,
    super.key,
  });

  final PaddyAuthService auth;
  final PaddyAuthSession session;
  final ValueChanged<List<Map<String, dynamic>>> onComplete;
  final VoidCallback onSignOut;

  @override
  State<WorkspaceSetupPage> createState() => _WorkspaceSetupPageState();
}

class _WorkspaceSetupPageState extends State<WorkspaceSetupPage> {
  final _nameController = TextEditingController();
  String _type = 'farmer';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _error = 'Workspace ka naam likhein.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final workspaces = await widget.auth.createWorkspace(
        session: widget.session,
        name: _nameController.text,
        type: _type,
      );
      if (!mounted) return;
      widget.onComplete(workspaces);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pehli setup'),
        actions: [
          TextButton(onPressed: widget.onSignOut, child: const Text('Logout')),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Aap ka kaam kis qisam ka hai?',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Apna workspace banayein. Baad mein team members add ho sakenge.',
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Farm ya business ka naam',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: 'Workspace ki qisam',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'farmer',
                  child: Text('Farmer / Kisan'),
                ),
                DropdownMenuItem(
                  value: 'trader',
                  child: Text('Trader / Aarthi'),
                ),
                DropdownMenuItem(
                  value: 'mixed',
                  child: Text('Dono / Mixed'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _type = value);
                    },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _create,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_busy ? 'Ban raha hai...' : 'Workspace banayein'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
