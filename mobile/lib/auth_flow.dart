import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

const _tokenKey = 'paddy_session_token';
const _serverKey = 'paddy_api_base_url';

class PaddyAuthSession {
  const PaddyAuthSession({
    required this.token,
    required this.apiBaseUrl,
    this.needsWorkspaceSetup = false,
    this.workspaces = const [],
  });

  final String token;
  final String apiBaseUrl;
  final bool needsWorkspaceSetup;
  final List<Map<String, dynamic>> workspaces;
}

class PaddyAuthService {
  PaddyAuthService({
    FlutterSecureStorage? storage,
    http.Client? client,
    GoogleSignIn? googleSignIn,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _client = client ?? http.Client(),
       _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FlutterSecureStorage _storage;
  final http.Client _client;
  final GoogleSignIn _googleSignIn;

  static const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  Uri _serverUri(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const FormatException('Server address durust nahi.');
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      throw const FormatException(
        'Server address HTTPS ya local HTTP hona chahiye.',
      );
    }
    if (uri.scheme == 'http' && !_isPrivateHost(uri.host)) {
      throw const FormatException('Public server ke liye HTTPS zaroori hai.');
    }
    if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
      throw const FormatException(
        'Server address mein extra details nahi honi chahiye.',
      );
    }
    return uri.replace(path: uri.path.replaceFirst(RegExp(r'/+$'), ''));
  }

  bool _isPrivateHost(String host) {
    final normalized = host.toLowerCase();
    if (normalized == 'localhost' || normalized == '::1') return true;
    final address = InternetAddress.tryParse(normalized);
    if (address == null || address.type != InternetAddressType.IPv4) {
      return false;
    }
    final octets = address.rawAddress;
    return octets[0] == 10 ||
        (octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31) ||
        (octets[0] == 192 && octets[1] == 168) ||
        (octets[0] == 127);
  }

  Future<PaddyAuthSession> signIn(String serverAddress) async {
    final base = _serverUri(serverAddress);
    await _googleSignIn.initialize(
      serverClientId: _webClientId.isEmpty ? null : _webClientId,
    );
    final account = await _googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Google ne verified ID token nahi diya.');
    }
    final response = await _client.post(
      base.resolve('/auth/google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'credential': idToken}),
    );
    if (response.statusCode != 200) {
      throw StateError(
        'Login mukammal nahi hua. Server: ${response.statusCode}',
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final token = body['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw StateError('Server ne valid session nahi diya.');
    }
    final user = body['user'] as Map<String, dynamic>? ?? const {};
    final workspaces = _workspaces(body['workspaces']);
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _serverKey, value: base.toString());
    return PaddyAuthSession(
      token: token,
      apiBaseUrl: base.toString(),
      needsWorkspaceSetup: user['needs_workspace_setup'] == true,
      workspaces: workspaces,
    );
  }

  Future<PaddyAuthSession?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    final server = await _storage.read(key: _serverKey);
    if (token == null || server == null) return null;
    try {
      final base = _serverUri(server);
      final response = await _client.get(
        base.resolve('/auth/me'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode != 200) {
        await clearSession();
        return null;
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final user = body['user'] as Map<String, dynamic>? ?? const {};
      return PaddyAuthSession(
        token: token,
        apiBaseUrl: base.toString(),
        needsWorkspaceSetup: user['needs_workspace_setup'] == true,
        workspaces: _workspaces(body['workspaces']),
      );
    } catch (_) {
      return null;
    }
  }

  Future<PaddyAuthSession> createWorkspace(
    PaddyAuthSession session, {
    required String name,
    required String workspaceType,
  }) async {
    final response = await _client.post(
      Uri.parse(session.apiBaseUrl).resolve('/auth/workspace'),
      headers: {
        'Authorization': 'Bearer ${session.token}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'name': name.trim(), 'workspace_type': workspaceType}),
    );
    if (response.statusCode != 200) {
      throw StateError(
        'Workspace save nahi hua. Server: ${response.statusCode}',
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return PaddyAuthSession(
      token: session.token,
      apiBaseUrl: session.apiBaseUrl,
      workspaces: _workspaces(body['workspaces']),
    );
  }

  Future<void> logout() async {
    final token = await _storage.read(key: _tokenKey);
    final server = await _storage.read(key: _serverKey);
    if (token != null && server != null) {
      try {
        await _client.post(
          Uri.parse(server).resolve('/auth/logout'),
          headers: {'Authorization': 'Bearer $token'},
        );
      } finally {
        await clearSession();
      }
    } else {
      await clearSession();
    }
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Local Paddy session has already been cleared.
    }
  }

  Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _serverKey);
  }

  List<Map<String, dynamic>> _workspaces(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  void dispose() => _client.close();
}

class AuthGate extends StatefulWidget {
  const AuthGate({required this.homeBuilder, super.key});

  final Widget Function(
    BuildContext context,
    Future<void> Function() onLogout,
    List<Map<String, dynamic>> workspaces,
  )
  homeBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = PaddyAuthService();
  PaddyAuthSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final session = await _auth.restoreSession();
    if (!mounted) return;
    setState(() {
      _session = session;
      _loading = false;
    });
  }

  void _signedIn(PaddyAuthSession session) {
    setState(() => _session = session);
  }

  void _workspaceCreated(PaddyAuthSession session) {
    setState(() => _session = session);
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (mounted) setState(() => _session = null);
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
        onSignOut: _logout,
      );
    }
    return widget.homeBuilder(context, _logout, session.workspaces);
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({required this.auth, required this.onSignedIn, super.key});

  final PaddyAuthService auth;
  final ValueChanged<PaddyAuthSession> onSignedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _serverController = TextEditingController(
    text: 'http://192.168.1.3:8000',
  );
  bool _busy = false;
  String? _error;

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
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.grass, size: 64, color: Color(0xFF246B45)),
            const SizedBox(height: 16),
            const Text(
              'Paddy App',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Digital Munshi — aap ka paddy aur khet ka hisaab',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _serverController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Paddy server address',
                hintText: 'http://192.168.1.3:8000',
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
              label: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Google se Sign Up / Login'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    ),
  );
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
  final ValueChanged<PaddyAuthSession> onComplete;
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
      final session = await widget.auth.createWorkspace(
        widget.session,
        name: _nameController.text,
        workspaceType: _type,
      );
      widget.onComplete(session);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Pehli martaba setup'),
      actions: [
        IconButton(
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout),
          tooltip: 'Sign out',
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Aap ka kaam kis qisam ka hai?',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Farm / business ka naam',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        RadioListTile<String>(
          value: 'farmer',
          groupValue: _type,
          onChanged: (value) => setState(() => _type = value!),
          title: const Text('Farmer / Kisan'),
        ),
        RadioListTile<String>(
          value: 'trader',
          groupValue: _type,
          onChanged: (value) => setState(() => _type = value!),
          title: const Text('Trader / Aarthi'),
        ),
        RadioListTile<String>(
          value: 'mixed',
          groupValue: _type,
          onChanged: (value) => setState(() => _type = value!),
          title: const Text('Dono / Mixed'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _create,
          child: Text(_busy ? 'Save ho raha hai...' : 'Workspace banayein'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ],
    ),
  );
}
