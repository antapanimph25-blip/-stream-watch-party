import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/theme.dart';
import 'auth_screen.dart';
import 'room_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _rooms = [];
  bool _loading = true;
  String? _error;
  int _tab = 0;
  Map<String, dynamic>? _coins;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rooms = await Api.instance.rooms();
      final coins = await Api.instance.coins();
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _coins = coins;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _openRoom(String code) async {
    try {
      final room = await Api.instance.joinRoom(code);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RoomScreen(initialRoom: room)),
      );
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _createRoomDialog() async {
    final title = TextEditingController();
    final desc = TextEditingController();
    var category = 'Ngobrol';
    var isPrivate = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Buat Room 🎉'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Judul room'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: ['Ngobrol', 'Film', 'Musik', 'Game', 'Belajar', 'Lainnya']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setLocal(() => category = v ?? 'Ngobrol'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Room privat'),
                  subtitle: const Text('Hanya bisa gabung dengan kode undangan'),
                  value: isPrivate,
                  onChanged: (v) => setLocal(() => isPrivate = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Buat Room')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().length < 3) return;
    try {
      final room = await Api.instance.createRoom(
        title: title.text.trim(),
        description: desc.text.trim(),
        category: category,
        isPrivate: isPrivate,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RoomScreen(initialRoom: room)),
      );
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _joinByCodeDialog() async {
    final code = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gabung dengan Kode'),
        content: TextField(
          controller: code,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Kode room (6 karakter)',
            prefixIcon: Icon(Icons.key_outlined),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gabung')),
        ],
      ),
    );
    if (ok == true && code.text.trim().isNotEmpty) {
      _openRoom(code.text.trim().toUpperCase());
    }
  }

  Widget _roomCard(Map<String, dynamic> room) {
    final host = (room['host'] as Map?)?.cast<String, dynamic>();
    final playback = (room['playback'] as Map?)?.cast<String, dynamic>();
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openRoom(room['code'] as String),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Chip(label: Text(room['category']?.toString() ?? 'Ngobrol')),
                  const SizedBox(width: 8),
                  Chip(
                    avatar: const Icon(Icons.people, size: 16),
                    label: Text('${room['onlineCount'] ?? 0} online'),
                  ),
                  const Spacer(),
                  Text(
                    '#${room['code']}',
                    style: const TextStyle(
                        color: ThridsColors.cyan, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                room['title']?.toString() ?? 'Room',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              if ((room['description']?.toString() ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(room['description'].toString(),
                      style: const TextStyle(color: ThridsColors.muted)),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(host?['avatarEmoji']?.toString() ?? '😀',
                      style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 6),
                  Text(host?['displayName']?.toString() ?? 'Host'),
                  const Spacer(),
                  if (playback != null && playback['kind'] != 'none')
                    Row(children: [
                      Icon(
                        playback['kind'] == 'music'
                            ? Icons.music_note
                            : Icons.play_circle_fill,
                        color: ThridsColors.gold,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Text(
                          playback['title']?.toString() ?? '',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileTab() {
    final user = Api.instance.user ?? {};
    final referral = _coins?['referralCode']?.toString() ??
        user['referralCode']?.toString() ??
        '-';
    final ledger = ((_coins?['ledger'] as List?) ?? []).cast<Map<String, dynamic>>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Column(
            children: [
              Text(user['avatarEmoji']?.toString() ?? '😀',
                  style: const TextStyle(fontSize: 64)),
              Text(user['displayName']?.toString() ?? '-',
                  style:
                      const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Text('@${user['username'] ?? '-'}',
                  style: const TextStyle(color: ThridsColors.muted)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            leading: const Icon(Icons.monetization_on, color: ThridsColors.gold),
            title: Text('${_coins?['coins'] ?? user['coins'] ?? 0} koin'),
            subtitle: const Text('Koin THRIDS PARTY'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.card_giftcard, color: ThridsColors.accent),
            title: Text('Kode undangan: $referral'),
            subtitle: Text(
                'Ajak teman daftar dengan kodemu. Saat teman pertama kali gabung room, kamu dapat ${_coins?['referralRewardCoins'] ?? 50} koin.'),
            trailing: IconButton(
              icon: const Icon(Icons.copy),
              onPressed: () {
                Clipboard.setData(ClipboardData(
                    text:
                        'Ayo gabung THRIDS PARTY! Daftar pakai kode undanganku: $referral'));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Pesan undangan disalin.')),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Riwayat koin',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (ledger.isEmpty)
          const Text('Belum ada riwayat koin.',
              style: TextStyle(color: ThridsColors.muted)),
        ...ledger.map(
          (e) => ListTile(
            leading: Icon(
              (e['amount'] as num) >= 0 ? Icons.add_circle : Icons.remove_circle,
              color: ThridsColors.gold,
            ),
            title: Text(e['reason']?.toString() ?? ''),
            trailing: Text('${e['amount']}'),
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            await Api.instance.logout();
            if (!mounted) return;
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const AuthScreen()),
            );
          },
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(
        title: const BrandHeader(compact: true),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: _createRoomDialog,
              backgroundColor: ThridsColors.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Buat Room'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Room'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil & Koin'),
        ],
      ),
      body: _tab == 1
          ? _profileTab()
          : RefreshIndicator(
              onRefresh: _refresh,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: [
                            const Icon(Icons.cloud_off, size: 56),
                            const SizedBox(height: 12),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton(
                                onPressed: _refresh, child: const Text('Coba Lagi')),
                          ],
                        )
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Room yang sedang seru 🔥',
                                    style: TextStyle(
                                        fontSize: 22, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _joinByCodeDialog,
                                  icon: const Icon(Icons.key_outlined),
                                  label: const Text('Kode Room'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_rooms.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 40),
                                child: Text(
                                  'Belum ada room publik. Buat room pertamamu!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: ThridsColors.muted),
                                ),
                              ),
                            if (wide)
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 460,
                                  mainAxisExtent: 215,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                                itemCount: _rooms.length,
                                itemBuilder: (_, i) => _roomCard(_rooms[i]),
                              )
                            else
                              ..._rooms.map((r) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _roomCard(r),
                                  )),
                            const SizedBox(height: 80),
                          ],
                        ),
            ),
    );
  }
}
