import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;
import 'package:video_player/video_player.dart';

import '../core/api.dart';
import '../core/theme.dart';

class _Peer {
  _Peer(this.socketId, this.user);
  final String socketId;
  final Map<String, dynamic> user;
  RTCPeerConnection? pc;
  final RTCVideoRenderer renderer = RTCVideoRenderer();
  bool rendererReady = false;
}

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.initialRoom});
  final Map<String, dynamic> initialRoom;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  late Map<String, dynamic> _room;
  sio.Socket? _socket;
  final List<Map<String, dynamic>> _messages = [];
  final List<String> _reactions = [];
  final _chatCtrl = TextEditingController();
  final _scroll = ScrollController();

  VideoPlayerController? _video;
  String _videoUrl = '';
  final AudioPlayer _audio = AudioPlayer();
  String _audioUrl = '';
  bool _applyingRemote = false;

  MediaStream? _localStream;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  bool _localRendererReady = false;
  bool _inCall = false;
  bool _cameraOn = true;
  bool _micOn = true;
  bool _frontCamera = true;
  final Map<String, _Peer> _peers = {};

  String get _code => _room['code'] as String;
  Map<String, dynamic> get _playback =>
      ((_room['playback'] as Map?) ?? {}).cast<String, dynamic>();
  List<Map<String, dynamic>> get _members =>
      ((_room['members'] as List?) ?? []).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> get _queue =>
      ((_room['queue'] as List?) ?? []).cast<Map<String, dynamic>>();
  bool get _isHost => (_room['host'] as Map?)?['id'] == Api.instance.user?['id'];
  bool get _canControl {
    if (_room['hostOnlyControl'] != true) return true;
    final me = _members.where(
        (m) => (m['user'] as Map?)?['id'] == Api.instance.user?['id']);
    if (me.isEmpty) return false;
    return me.first['role'] == 'host' || me.first['role'] == 'moderator';
  }

  @override
  void initState() {
    super.initState();
    _room = widget.initialRoom;
    _init();
  }

  Future<void> _init() async {
    await _localRenderer.initialize();
    _localRendererReady = true;
    try {
      final history = await Api.instance.messages(_code);
      if (mounted) setState(() => _messages.addAll(history));
    } catch (_) {}
    _connectSocket();
    _applyPlayback(_playback);
  }

  void _connectSocket() {
    final socket = sio.io(
      Api.instance.baseUrl,
      sio.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': Api.instance.token})
          .enableAutoConnect()
          .build(),
    );
    _socket = socket;
    socket.onConnect((_) {
      socket.emitWithAck('room:join', {'code': _code}, ack: (data) {
        if (data is Map && data['ok'] == true && mounted) {
          setState(() =>
              _room = (data['room'] as Map).cast<String, dynamic>());
          _applyPlayback(_playback);
        }
      });
    });
    socket.on('room:state', (data) {
      if (!mounted || data is! Map) return;
      setState(() => _room = data.cast<String, dynamic>());
    });
    socket.on('chat:new', (data) {
      if (!mounted || data is! Map) return;
      setState(() => _messages.add(data.cast<String, dynamic>()));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    });
    socket.on('reaction:new', (data) {
      if (!mounted || data is! Map) return;
      final emoji = data['emoji']?.toString() ?? '❤️';
      setState(() => _reactions.add(emoji));
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _reactions.remove(emoji));
      });
    });
    socket.on('playback:state', (data) {
      if (data is Map) _applyPlayback(data.cast<String, dynamic>());
    });
    socket.on('presence', (data) async {
      if (data is! Map) return;
      final socketId = data['socketId']?.toString() ?? '';
      if (data['online'] == false) {
        await _removePeer(socketId);
      }
      // Peserta baru yang masuk saat kita sudah di panggilan: kita yang
      // membuat offer agar tidak bentrok (glare) dua arah.
      if (data['online'] == true && _inCall && socketId.isNotEmpty) {
        final user = ((data['user'] as Map?) ?? {}).cast<String, dynamic>();
        await _createPeer(socketId, user, initiator: true);
      }
    });
    socket.on('webrtc:signal', (data) async {
      if (data is! Map) return;
      await _onSignal(data.cast<String, dynamic>());
    });
  }

  // ---------- Pemutaran video/musik sinkron ----------

  Future<void> _applyPlayback(Map<String, dynamic> playback) async {
    if (!mounted) return;
    setState(() {
      _room = {..._room, 'playback': playback};
    });
    final kind = playback['kind']?.toString() ?? 'none';
    final url = playback['url']?.toString() ?? '';
    final playing = playback['isPlaying'] == true;
    final positionMs = (playback['positionMs'] as num?)?.toInt() ?? 0;
    final updatedAt =
        DateTime.tryParse(playback['updatedAt']?.toString() ?? '');
    var targetMs = positionMs;
    if (playing && updatedAt != null) {
      targetMs += DateTime.now().difference(updatedAt).inMilliseconds;
    }
    _applyingRemote = true;
    try {
      if (kind == 'video' && url.isNotEmpty) {
        await _audio.pause();
        if (_videoUrl != url) {
          await _video?.dispose();
          _videoUrl = url;
          _video = VideoPlayerController.networkUrl(Uri.parse(url));
          await _video!.initialize();
          if (mounted) setState(() {});
        }
        final current = _video!.value.position.inMilliseconds;
        if ((current - targetMs).abs() > 2000) {
          await _video!.seekTo(Duration(milliseconds: targetMs));
        }
        if (playing) {
          await _video!.play();
        } else {
          await _video!.pause();
        }
      } else if (kind == 'music' && url.isNotEmpty) {
        await _video?.pause();
        if (_audioUrl != url) {
          _audioUrl = url;
          await _audio.setUrl(url);
        }
        final current = _audio.position.inMilliseconds;
        if ((current - targetMs).abs() > 2000) {
          await _audio.seek(Duration(milliseconds: targetMs));
        }
        if (playing) {
          await _audio.play();
        } else {
          await _audio.pause();
        }
      } else {
        await _video?.pause();
        await _audio.pause();
      }
    } catch (_) {
      // URL media tidak bisa diputar di perangkat ini; tampilkan judulnya saja.
    } finally {
      _applyingRemote = false;
    }
  }

  void _emitPlayback({bool? playing, int? positionMs}) {
    if (_applyingRemote || !_canControl) return;
    final kind = _playback['kind']?.toString() ?? 'none';
    var pos = positionMs ?? 0;
    if (positionMs == null) {
      pos = kind == 'video'
          ? (_video?.value.position.inMilliseconds ?? 0)
          : _audio.position.inMilliseconds;
    }
    _socket?.emit('playback:update', {
      'kind': kind,
      'title': _playback['title'] ?? '',
      'url': _playback['url'] ?? '',
      'isPlaying': playing ?? (_playback['isPlaying'] == true),
      'positionMs': pos,
    });
  }

  Future<void> _togglePlay() async {
    if (!_canControl) {
      _snack('Kontrol pemutaran dikunci host.');
      return;
    }
    final playing = _playback['isPlaying'] == true;
    final next = {..._playback, 'isPlaying': !playing};
    await _applyPlayback({
      ...next,
      'positionMs': _playback['kind'] == 'video'
          ? (_video?.value.position.inMilliseconds ?? 0)
          : _audio.position.inMilliseconds,
      'updatedAt': DateTime.now().toIso8601String(),
    });
    _emitPlayback(playing: !playing);
  }

  Future<void> _addMediaDialog() async {
    final title = TextEditingController();
    final url = TextEditingController();
    var kind = 'video';
    var toQueue = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Putar / Antrekan Media'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'video', label: Text('Video/Film')),
                    ButtonSegment(value: 'music', label: Text('Musik')),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setLocal(() => kind = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Judul'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL MP4/HLS/MP3 legal',
                    helperText:
                        'Gunakan video/musik milikmu atau yang legal untuk dibagikan.',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Masukkan antrean'),
                  subtitle: const Text('Mati = putar sekarang (host/moderator)'),
                  value: toQueue,
                  onChanged: (v) => setLocal(() => toQueue = v),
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
                child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || url.text.trim().isEmpty) return;
    try {
      if (toQueue) {
        await Api.instance.addToQueue(
            _code, kind, title.text.trim().isEmpty ? 'Tanpa judul' : title.text.trim(),
            url.text.trim());
        final detail = await Api.instance.roomDetail(_code);
        if (mounted) setState(() => _room = detail);
        _snack('Ditambahkan ke antrean.');
      } else {
        if (!_canControl) {
          _snack('Hanya host/moderator yang bisa memutar sekarang. Gunakan antrean.');
          return;
        }
        final playback = {
          'kind': kind,
          'title': title.text.trim(),
          'url': url.text.trim(),
          'isPlaying': true,
          'positionMs': 0,
          'updatedAt': DateTime.now().toIso8601String(),
        };
        await _applyPlayback(playback);
        _socket?.emit('playback:update', playback);
      }
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // ---------- Voice/Video WebRTC ----------

  List<Map<String, dynamic>> get _iceServers {
    final raw = Api.instance.config['iceServers'];
    if (raw is List && raw.isNotEmpty) {
      return raw.cast<Map<String, dynamic>>();
    }
    return [
      {
        'urls': ['stun:stun.l.google.com:19302']
      }
    ];
  }

  Future<void> _joinCall() async {
    final cam = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    if (!cam.isGranted && !mic.isGranted) {
      _snack('Izin kamera/mikrofon ditolak. Aktifkan di pengaturan perangkat.');
      return;
    }
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': mic.isGranted,
        'video': cam.isGranted
            ? {'facingMode': _frontCamera ? 'user' : 'environment'}
            : false,
      });
      _cameraOn = cam.isGranted;
      _micOn = mic.isGranted;
      _localRenderer.srcObject = _localStream;
      setState(() => _inCall = true);
      _emitMediaState();
      _socket?.emitWithAck('webrtc:peers', null, ack: (data) async {
        if (data is Map && data['peers'] is List) {
          for (final p in (data['peers'] as List).cast<Map<String, dynamic>>()) {
            await _createPeer(
              p['socketId'].toString(),
              ((p['user'] as Map?) ?? {}).cast<String, dynamic>(),
              initiator: true,
            );
          }
        }
      });
    } catch (e) {
      _snack('Tidak bisa membuka kamera/mikrofon: $e');
    }
  }

  Future<void> _leaveCall() async {
    for (final peer in _peers.values) {
      await peer.pc?.close();
      await peer.renderer.dispose();
    }
    _peers.clear();
    for (final track in _localStream?.getTracks() ?? []) {
      await track.stop();
    }
    await _localStream?.dispose();
    _localStream = null;
    _localRenderer.srcObject = null;
    if (mounted) setState(() => _inCall = false);
    _socket?.emit('media:state', {'cameraOn': false, 'micOn': false});
  }

  void _emitMediaState() {
    _socket?.emit('media:state', {'cameraOn': _cameraOn, 'micOn': _micOn});
  }

  Future<_Peer> _createPeer(String socketId, Map<String, dynamic> user,
      {required bool initiator}) async {
    final existing = _peers[socketId];
    if (existing != null) return existing;
    final peer = _Peer(socketId, user);
    _peers[socketId] = peer;
    await peer.renderer.initialize();
    peer.rendererReady = true;
    final pc = await createPeerConnection({'iceServers': _iceServers});
    peer.pc = pc;
    for (final track in _localStream?.getTracks() ?? []) {
      await pc.addTrack(track, _localStream!);
    }
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        peer.renderer.srcObject = event.streams.first;
        if (mounted) setState(() {});
      }
    };
    pc.onIceCandidate = (candidate) {
      _socket?.emit('webrtc:signal', {
        'toSocketId': socketId,
        'signal': {
          'type': 'ice',
          'candidate': candidate.toMap(),
        },
      });
    };
    if (initiator) {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      _socket?.emit('webrtc:signal', {
        'toSocketId': socketId,
        'signal': {'type': 'offer', 'sdp': offer.sdp},
      });
    }
    if (mounted) setState(() {});
    return peer;
  }

  Future<void> _onSignal(Map<String, dynamic> data) async {
    if (!_inCall) return;
    final from = data['fromSocketId']?.toString() ?? '';
    final signal = ((data['signal'] as Map?) ?? {}).cast<String, dynamic>();
    final user = ((data['fromUser'] as Map?) ?? {}).cast<String, dynamic>();
    final peer = await _createPeer(from, user, initiator: false);
    final pc = peer.pc;
    if (pc == null) return;
    switch (signal['type']) {
      case 'offer':
        await pc.setRemoteDescription(
            RTCSessionDescription(signal['sdp']?.toString(), 'offer'));
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        _socket?.emit('webrtc:signal', {
          'toSocketId': from,
          'signal': {'type': 'answer', 'sdp': answer.sdp},
        });
        break;
      case 'answer':
        await pc.setRemoteDescription(
            RTCSessionDescription(signal['sdp']?.toString(), 'answer'));
        break;
      case 'ice':
        final c = ((signal['candidate'] as Map?) ?? {}).cast<String, dynamic>();
        await pc.addCandidate(RTCIceCandidate(
          c['candidate']?.toString(),
          c['sdpMid']?.toString(),
          (c['sdpMLineIndex'] as num?)?.toInt(),
        ));
        break;
    }
  }

  Future<void> _removePeer(String socketId) async {
    final peer = _peers.remove(socketId);
    await peer?.pc?.close();
    await peer?.renderer.dispose();
    if (mounted) setState(() {});
  }

  void _toggleCamera() {
    _cameraOn = !_cameraOn;
    for (final track in _localStream?.getVideoTracks() ?? []) {
      track.enabled = _cameraOn;
    }
    setState(() {});
    _emitMediaState();
  }

  void _toggleMic() {
    _micOn = !_micOn;
    for (final track in _localStream?.getAudioTracks() ?? []) {
      track.enabled = _micOn;
    }
    setState(() {});
    _emitMediaState();
  }

  Future<void> _switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? [];
    if (tracks.isEmpty) return;
    await Helper.switchCamera(tracks.first);
    _frontCamera = !_frontCamera;
    setState(() {});
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _chatCtrl.dispose();
    _scroll.dispose();
    _video?.dispose();
    _audio.dispose();
    _socket?.dispose();
    for (final peer in _peers.values) {
      peer.pc?.close();
      peer.renderer.dispose();
    }
    for (final track in _localStream?.getTracks() ?? []) {
      track.stop();
    }
    _localStream?.dispose();
    if (_localRendererReady) _localRenderer.dispose();
    super.dispose();
  }

  // ---------- UI ----------

  Widget _stage() {
    final kind = _playback['kind']?.toString() ?? 'none';
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: kind == 'video' && _video != null && _video!.value.isInitialized
                ? VideoPlayer(_video!)
                : kind == 'music'
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.music_note,
                                size: 64, color: ThridsColors.gold),
                            const SizedBox(height: 8),
                            Text(
                              _playback['title']?.toString() ?? 'Musik',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              _playback['isPlaying'] == true
                                  ? 'Sedang diputar bersama 🎵'
                                  : 'Musik dijeda',
                              style: const TextStyle(color: ThridsColors.muted),
                            ),
                          ],
                        ),
                      )
                    : const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.celebration,
                                size: 64, color: ThridsColors.accent),
                            SizedBox(height: 8),
                            Text('Panggung THRIDS PARTY',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold)),
                            Text(
                              'Putar film/musik atau nyalakan kamera untuk ngobrol.',
                              style: TextStyle(color: ThridsColors.muted),
                            ),
                          ],
                        ),
                      ),
          ),
        ),
        if (_reactions.isNotEmpty)
          Positioned(
            right: 14,
            bottom: 14,
            child: Column(
              children: _reactions
                  .map((e) => Text(e, style: const TextStyle(fontSize: 34)))
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _videoGrid() {
    final tiles = <Widget>[];
    if (_inCall) {
      tiles.add(_videoTile(
        label: 'Kamu ${_cameraOn ? '' : '(kamera mati)'}',
        child: _cameraOn && _localRendererReady
            ? RTCVideoView(_localRenderer, mirror: _frontCamera)
            : const Center(child: Icon(Icons.videocam_off, size: 40)),
      ));
    }
    for (final peer in _peers.values) {
      tiles.add(_videoTile(
        label: peer.user['displayName']?.toString() ?? 'Peserta',
        child: peer.rendererReady && peer.renderer.srcObject != null
            ? RTCVideoView(peer.renderer)
            : const Center(child: Icon(Icons.person, size: 40)),
      ));
    }
    if (tiles.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Voice/Video room belum aktif. Tekan "Gabung Suara/Video" untuk ngobrol. Kamera bisa dinyalakan/dimatikan kapan saja.',
            style: TextStyle(color: ThridsColors.muted),
          ),
        ),
      );
    }
    return GridView.count(
      crossAxisCount: tiles.length == 1 ? 1 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 4 / 3,
      children: tiles,
    );
  }

  Widget _videoTile({required String label, required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: ThridsColors.surface, child: child),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    final playing = _playback['isPlaying'] == true;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: _togglePlay,
          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
          label: Text(playing ? 'Jeda' : 'Putar'),
        ),
        OutlinedButton.icon(
          onPressed: _addMediaDialog,
          icon: const Icon(Icons.queue_music),
          label: const Text('Film/Musik'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final data = await Api.instance.nextInQueue(_code);
              final playback =
                  ((data['playback'] as Map?) ?? {}).cast<String, dynamic>();
              await _applyPlayback(playback);
              _socket?.emit('playback:update', playback);
            } catch (e) {
              _snack(e.toString().replaceFirst('Exception: ', ''));
            }
          },
          icon: const Icon(Icons.skip_next),
          label: Text('Berikutnya (${_queue.length})'),
        ),
        if (!_inCall)
          FilledButton.icon(
            onPressed: _joinCall,
            style: FilledButton.styleFrom(backgroundColor: ThridsColors.primary),
            icon: const Icon(Icons.video_call),
            label: const Text('Gabung Suara/Video'),
          )
        else ...[
          IconButton.filled(
            onPressed: _toggleCamera,
            icon: Icon(_cameraOn ? Icons.videocam : Icons.videocam_off),
            tooltip: _cameraOn ? 'Matikan kamera' : 'Nyalakan kamera',
          ),
          IconButton.filled(
            onPressed: _toggleMic,
            icon: Icon(_micOn ? Icons.mic : Icons.mic_off),
            tooltip: _micOn ? 'Matikan mikrofon' : 'Nyalakan mikrofon',
          ),
          IconButton.filled(
            onPressed: _switchCamera,
            icon: const Icon(Icons.cameraswitch),
            tooltip: 'Ganti kamera',
          ),
          IconButton.filled(
            onPressed: _leaveCall,
            style: IconButton.styleFrom(backgroundColor: Colors.red),
            icon: const Icon(Icons.call_end),
            tooltip: 'Keluar panggilan',
          ),
        ],
      ],
    );
  }

  Widget _chatPanel() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              final mine = m['userId'] == Api.instance.user?['id'];
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: mine ? ThridsColors.primary : ThridsColors.card,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!mine)
                        Text(
                          m['username']?.toString() ?? '',
                          style: const TextStyle(
                              fontSize: 11, color: ThridsColors.cyan),
                        ),
                      Text(m['content']?.toString() ?? ''),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ['❤️', '🔥', '😂', '👏', '🎉']
              .map((e) => IconButton(
                    onPressed: () =>
                        _socket?.emit('reaction:send', {'emoji': e}),
                    icon: Text(e, style: const TextStyle(fontSize: 22)),
                  ))
              .toList(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  decoration: const InputDecoration(hintText: 'Tulis pesan...'),
                  onSubmitted: (_) => _sendChat(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _sendChat,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _sendChat() {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty) return;
    _socket?.emit('chat:send', {'content': text});
    _chatCtrl.clear();
  }

  Widget _membersPanel() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('Peserta',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ..._members.map((m) {
          final user = ((m['user'] as Map?) ?? {}).cast<String, dynamic>();
          final isMe = user['id'] == Api.instance.user?['id'];
          return Card(
            child: ListTile(
              leading: Text(user['avatarEmoji']?.toString() ?? '😀',
                  style: const TextStyle(fontSize: 26)),
              title: Text(
                  '${user['displayName'] ?? '-'}${isMe ? ' (kamu)' : ''}'),
              subtitle: Text(
                '${m['role']} • ${m['online'] == true ? 'online' : 'offline'}'
                '${m['cameraOn'] == true ? ' • kamera nyala' : ''}'
                '${m['muted'] == true ? ' • dibisukan' : ''}',
              ),
              trailing: isMe
                  ? null
                  : PopupMenuButton<String>(
                      onSelected: (action) async {
                        try {
                          if (action == 'report') {
                            await Api.instance.report(_code,
                                user['id'].toString(), 'Dilaporkan dari aplikasi');
                            _snack('Laporan terkirim. Terima kasih.');
                          } else {
                            await Api.instance
                                .moderate(_code, user['id'].toString(), action);
                            final detail =
                                await Api.instance.roomDetail(_code);
                            if (mounted) setState(() => _room = detail);
                          }
                        } catch (e) {
                          _snack(e.toString().replaceFirst('Exception: ', ''));
                        }
                      },
                      itemBuilder: (_) => [
                        if (_canControl) ...[
                          const PopupMenuItem(
                              value: 'mute', child: Text('Bisukan chat')),
                          const PopupMenuItem(
                              value: 'unmute', child: Text('Buka bisu')),
                          const PopupMenuItem(
                              value: 'kick', child: Text('Keluarkan')),
                        ],
                        if (_isHost)
                          const PopupMenuItem(
                              value: 'promote',
                              child: Text('Jadikan moderator')),
                        const PopupMenuItem(
                            value: 'report', child: Text('Laporkan')),
                      ],
                    ),
            ),
          );
        }),
        const SizedBox(height: 16),
        const Text('Antrean',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_queue.isEmpty)
          const Text('Antrean kosong.',
              style: TextStyle(color: ThridsColors.muted)),
        ..._queue.asMap().entries.map(
              (e) => ListTile(
                leading: Icon(e.value['kind'] == 'music'
                    ? Icons.music_note
                    : Icons.movie_outlined),
                title: Text(e.value['title']?.toString() ?? ''),
                subtitle: Text('Antrean ke-${e.key + 1}'),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final left = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _stage(),
        const SizedBox(height: 12),
        _controls(),
        const SizedBox(height: 16),
        _videoGrid(),
        const SizedBox(height: 24),
      ],
    );
    final right = DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(tabs: [
            Tab(icon: Icon(Icons.chat_bubble_outline), text: 'Chat'),
            Tab(icon: Icon(Icons.people_outline), text: 'Peserta & Antrean'),
          ]),
          Expanded(
            child: TabBarView(children: [_chatPanel(), _membersPanel()]),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_room['title']?.toString() ?? 'Room',
                style: const TextStyle(fontSize: 18)),
            Text('Kode room: $_code',
                style:
                    const TextStyle(fontSize: 12, color: ThridsColors.muted)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salin kode undangan',
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              Clipboard.setData(ClipboardData(
                  text:
                      'Ayo gabung room THRIDS PARTY "${_room['title']}" dengan kode: $_code'));
              _snack('Kode undangan disalin.');
            },
          ),
        ],
      ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(flex: 3, child: left),
                  const VerticalDivider(width: 1),
                  Expanded(flex: 2, child: right),
                ],
              )
            : Column(
                children: [
                  Expanded(flex: 5, child: left),
                  Expanded(flex: 4, child: right),
                ],
              ),
      ),
    );
  }
}
