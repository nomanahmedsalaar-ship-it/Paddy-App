import 'package:flutter/material.dart';

void main() => runApp(const PaddyApp());

class PaddyApp extends StatelessWidget {
  const PaddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Paddy App — Digital Munshi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF246B45)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
      ),
      home: const WorkspacePage(),
    );
  }
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paddy App'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              const Text('Digital Munshi',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'Apna kaam asaan alfaaz mein record karein.',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 28),
              _WorkspaceCard(
                title: 'Tijarat / Trader',
                subtitle: 'Kharid, farokht, stock aur hisaab',
                icon: Icons.storefront,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MunshiHome(workspace: 'Trader'),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _WorkspaceCard(
                title: 'Zaraat / Farmer',
                subtitle: 'Zameen, fasal, pani aur kharcha',
                icon: Icons.agriculture,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MunshiHome(workspace: 'Farmer'),
                  ),
                ),
              ),
              const Spacer(),
              const Text(
                'Abhi ibtidai preview hai — login, cloud sync aur asal ledger aglay marahil mein.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 21, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(subtitle, style: const TextStyle(fontSize: 15)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
}

class MunshiHome extends StatelessWidget {
  const MunshiHome({super.key, required this.workspace});

  final String workspace;

  @override
  Widget build(BuildContext context) {
    final actions = workspace == 'Trader'
        ? ['Nayi kharid', 'Nayi farokht', 'Payment', 'Stock dekhein', 'Khata']
        : ['Naya khet', 'Fasal diary', 'Pani / Aabpashi', 'Kharcha', 'Paidawar'];
    return Scaffold(
      appBar: AppBar(title: Text('$workspace — Digital Munshi')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Aaj aap kya karna chahte hain?',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.separated(
                itemCount: actions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => SizedBox(
                  height: 68,
                  child: OutlinedButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Yeh feature abhi tayyar ho raha hai.'),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(actions[index],
                          style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice Munshi aglay development phase mein.'),
                ),
              ),
              icon: const Icon(Icons.mic),
              label: const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Munshi se baat karein',
                    style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
