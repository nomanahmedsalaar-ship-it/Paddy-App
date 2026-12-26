import 'package:flutter/material.dart';

import 'data/farmer_record.dart';
import 'data/farmer_repository.dart';
import 'farm_activity_page.dart';

class FarmerWorkspacePage extends StatefulWidget {
  const FarmerWorkspacePage({super.key, required this.repository});

  final FarmerRepository repository;

  @override
  State<FarmerWorkspacePage> createState() => _FarmerWorkspacePageState();
}

class _FarmerWorkspacePageState extends State<FarmerWorkspacePage> {
  late Future<_FarmerOverview> _overview;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _overview = _load();
  }

  Future<_FarmerOverview> _load() async {
    final results = await Future.wait([
      widget.repository.getProfile(),
      widget.repository.listFields(),
      widget.repository.listSeasons(),
    ]);
    return _FarmerOverview(
      results[0] as FarmerProfile?,
      results[1] as List<FarmField>,
      results[2] as List<CropSeason>,
    );
  }

  Future<void> _refresh() async {
    setState(_reload);
    await _overview;
  }

  Future<void> _editProfile(FarmerProfile? current) async {
    final name = TextEditingController(text: current?.name ?? '');
    final phone = TextEditingController(text: current?.phone ?? '');
    final village = TextEditingController(text: current?.village ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Farmer profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Farmer ka naam')),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)')),
              TextField(controller: village, decoration: const InputDecoration(labelText: 'Gaon / ilaqa (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.saveProfile(name: name.text, phone: phone.text, village: village.text);
        await _refresh();
      } catch (error) {
        _showError(error);
      }
    }
    name.dispose();
    phone.dispose();
    village.dispose();
  }

  Future<void> _addField() async {
    final name = TextEditingController();
    final area = TextEditingController();
    final location = TextEditingController();
    String unit = 'Acre';
    String status = 'Owned';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Naya khet / zameen'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Khet ka naam / number')),
                TextField(controller: area, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Raqba (misal: 12.5)')),
                DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: 'Area unit'),
                  items: const ['Acre', 'Hectare'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) => setDialogState(() => unit = v ?? unit),
                ),
                DropdownButtonFormField<String>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'Zameen ki haisiyat'),
                  items: const [
                    DropdownMenuItem(value: 'Owned', child: Text('Apni / Owned')),
                    DropdownMenuItem(value: 'Rented', child: Text('Thekay par / Rented')),
                    DropdownMenuItem(value: 'Shared', child: Text('Mushtarka / Shared')),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  onChanged: (v) => setDialogState(() => status = v ?? status),
                ),
                TextField(controller: location, decoration: const InputDecoration(labelText: 'Location / pehchan (optional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Khet save karein')),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.addField(name: name.text, area: area.text, areaUnit: unit, landStatus: status, location: location.text);
        await _refresh();
      } catch (error) {
        _showError(error);
      }
    }
    name.dispose();
    area.dispose();
    location.dispose();
  }

  Future<void> _addSeason(List<FarmField> fields) async {
    if (fields.isEmpty) {
      _showError('Pehle kam az kam aik khet add karein.');
      return;
    }
    final crop = TextEditingController();
    final variety = TextEditingController();
    final season = TextEditingController();
    final sowing = TextEditingController();
    final harvest = TextEditingController();
    int fieldId = fields.first.id!;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Naya fasal season'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: fieldId,
                  decoration: const InputDecoration(labelText: 'Khet select karein'),
                  items: fields.map((f) => DropdownMenuItem(value: f.id, child: Text(f.name))).toList(),
                  onChanged: (v) => setDialogState(() => fieldId = v ?? fieldId),
                ),
                TextField(controller: crop, decoration: const InputDecoration(labelText: 'Fasal (misal: Chawal)')),
                TextField(controller: variety, decoration: const InputDecoration(labelText: 'Variety (optional)')),
                TextField(controller: season, decoration: const InputDecoration(labelText: 'Season / saal (misal: Kharif 2027)')),
                TextField(controller: sowing, decoration: const InputDecoration(labelText: 'Beej / transplant date (optional, YYYY-MM-DD)')),
                TextField(controller: harvest, decoration: const InputDecoration(labelText: 'Expected harvest (optional, YYYY-MM-DD)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Season save karein')),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await widget.repository.addSeason(fieldId: fieldId, crop: crop.text, variety: variety.text, season: season.text, sowingDate: sowing.text, expectedHarvestDate: harvest.text);
        await _refresh();
      } catch (error) {
        _showError(error);
      }
    }
    crop.dispose();
    variety.dispose();
    season.dispose();
    sowing.dispose();
    harvest.dispose();
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Invalid argument(s): ', ''))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Farmer — Digital Munshi')),
        body: FutureBuilder<_FarmerOverview>(
          future: _overview,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const Center(child: Text('Farmer records load nahi ho sakay.'));
            }
            final data = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person, size: 34),
                    title: Text(data.profile?.name ?? 'Farmer profile abhi nahi bana'),
                    subtitle: Text(data.profile == null
                        ? 'Apna naam aur basic maloomat add karein.'
                        : [data.profile!.phone, data.profile!.village].where((v) => v.isNotEmpty).join(' • ')),
                    trailing: IconButton(
                      tooltip: 'Profile edit karein',
                      icon: const Icon(Icons.edit),
                      onPressed: () => _editProfile(data.profile),
                    ),
                    onTap: () => _editProfile(data.profile),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('Zameen / Khet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                    FilledButton.icon(onPressed: _addField, icon: const Icon(Icons.add), label: const Text('Naya khet')),
                  ],
                ),
                if (data.fields.isEmpty)
                  const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi khet register nahi hua.')))
                else
                  ...data.fields.map((field) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.landscape),
                          title: Text(field.name),
                          subtitle: Text('${_formatArea(field.areaMilli)} ${field.areaUnit} • ${_landStatus(field.landStatus)}${field.location.isEmpty ? '' : ' • ${field.location}'}'),
                        ),
                      )),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('Fasal seasons', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                    FilledButton.icon(onPressed: () => _addSeason(data.fields), icon: const Icon(Icons.add), label: const Text('Naya season')),
                  ],
                ),
                if (data.seasons.isEmpty)
                  const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi fasal season record nahi hua.')))
                else
                  ...data.seasons.map((season) {
                    final matches = data.fields.where((f) => f.id == season.fieldId).toList();
                    final field = matches.isEmpty ? null : matches.first;
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.grass),
                        title: Text('${season.crop}${season.variety.isEmpty ? '' : ' • ${season.variety}'}'),
                        subtitle: Text('${season.season} • ${field?.name ?? 'Khet'}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => FarmSeasonActivityPage(
                              repository: widget.repository,
                              season: season,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      );

  String _formatArea(int milli) => '${milli ~/ 1000}.${(milli % 1000).toString().padLeft(3, '0')}';
  String _landStatus(String value) => switch (value) {
        'Owned' => 'Apni',
        'Rented' => 'Thekay par',
        'Shared' => 'Mushtarka',
        _ => 'Other',
      };
}

class _FarmerOverview {
  const _FarmerOverview(this.profile, this.fields, this.seasons);
  final FarmerProfile? profile;
  final List<FarmField> fields;
  final List<CropSeason> seasons;
}
