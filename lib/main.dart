import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

const violet = Color(0xFF9B5CFF), cyan = Color(0xFF35D9FF), crimson = Color(0xFFFF3B2F);

void main() => runApp(MaterialApp(
    title: 'ORACLE OS',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(scaffoldBackgroundColor: const Color(0xFF05030D)),
    home: const Home()));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with TickerProviderStateMixin {
  late final anim = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  late final sight = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  final input = TextEditingController();
  final stt = SpeechToText();
  final tts = FlutterTts();
  final msgs = <Map<String, String>>[];
  String server = 'http://10.0.2.2:8000', token = '', status = 'Microphone off';
  bool mic = false, awake = false, speaking = false, busy = false, red = false, still = false;
  Timer? idle;

  Color get accent => red ? crimson : violet;

  @override
  void initState() {
    super.initState();
    tts.awaitSpeakCompletion(true);
    SharedPreferences.getInstance().then((p) {
      server = p.getString('server') ?? server;
      token = p.getString('token') ?? '';
      final old = jsonDecode(p.getString('chat') ?? '[]') as List;
      if (mounted) setState(() => msgs.insertAll(0, old.map((m) => Map<String, String>.from(m))));
    });
  }

  @override
  void dispose() {
    idle?.cancel();
    stt.cancel();
    tts.stop();
    anim.dispose();
    sight.dispose();
    input.dispose();
    super.dispose();
  }

  void wake() {
    idle?.cancel();
    setState(() => awake = true);
    idle = Timer(const Duration(seconds: 15), () {
      if (busy || speaking) return wake();
      if (mounted) setState(() => awake = false);
    });
  }

  Future<void> toggleMic() async {
    if (mic) {
      setState(() { mic = false; status = 'Microphone off'; });
      await stt.cancel();
      return;
    }
    var ok = false;
    try {
      ok = await stt.initialize(
          onStatus: (s) { if (s == 'done') Future.delayed(const Duration(milliseconds: 400), listen); },
          onError: (_) => Future.delayed(const Duration(seconds: 1), listen));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      mic = ok;
      status = ok ? 'Microphone on. Say “Hey Oracle”' : 'Voice input unavailable on this device';
    });
    listen();
  }

  Future<void> listen() async {
    if (!mic || speaking || busy || stt.isListening || !mounted) return;
    await stt.listen(
        localeId: 'en_IN',
        onResult: (r) {
          if (!r.finalResult) return;
          var t = r.recognizedWords.trim();
          final i = t.toLowerCase().indexOf('hey oracle');
          if (i >= 0) {
            t = t.substring(i + 10).replaceFirst(RegExp(r'^s\b'), '').trim();
            wake();
            if (t.isEmpty) { say('Main haazir hoon sir.'); return; }
          } else if (!awake) {
            return;
          }
          if (t.isNotEmpty) run(t);
        });
  }

  Future<void> say(String text) async {
    setState(() => speaking = true);
    await stt.stop();
    await tts.setLanguage(RegExp(r'[\u0900-\u097F]').hasMatch(text) ? 'hi-IN' : 'en-IN');
    await tts.speak(text);
    if (!mounted) return;
    setState(() => speaking = false);
    if (awake) wake();
    listen();
  }

  void setRed(bool v) {
    setState(() => red = v);
    if (still) {
      sight.value = v ? 1 : 0;
    } else {
      v ? sight.forward(from: 0) : sight.reverse(from: 1);
    }
    say('Oracle Sight ${v ? 'activated, sir' : 'deactivated'}.');
  }

  Future<void> run(String text) async {
    if (busy || text.trim().isEmpty) return;
    input.clear();
    wake();
    final c = text.toLowerCase().trim();
    if (c == 'stop') { await tts.stop(); return; }
    if (RegExp(r'oracle (sight|site)').hasMatch(c)) return setRed(!RegExp(r'\b(off|deactivate)\b').hasMatch(c));
    const apps = {'youtube': 'https://www.youtube.com', 'whatsapp': 'https://wa.me/', 'roblox': 'https://www.roblox.com'};
    for (final a in apps.entries) {
      if (c == 'open ${a.key}') {
        final ok = await launchUrl(Uri.parse(a.value), mode: LaunchMode.externalApplication);
        setState(() => msgs.add({'role': 'model', 'text': ok ? 'Sent the request to open ${a.key}.' : 'Could not open ${a.key}.'}));
        return;
      }
    }
    final reply = {'role': 'model', 'text': ''};
    setState(() {
      busy = true;
      msgs.add({'role': 'user', 'text': text});
    });
    final history = msgs.length > 20 ? msgs.sublist(msgs.length - 20) : [...msgs];
    setState(() => msgs.add(reply));
    final client = http.Client();
    var ok = false;
    try {
      final req = http.Request('POST', Uri.parse('$server/chat'))
        ..headers.addAll({'content-type': 'application/json', 'x-token': token})
        ..body = jsonEncode({'messages': history});
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      await for (final part in res.stream.transform(utf8.decoder)) {
        if (!mounted) return;
        setState(() => reply['text'] = reply['text']! + part);
      }
      ok = res.statusCode == 200;
    } catch (e) {
      reply['text'] = 'Cannot reach the server at $server. Check Settings. ($e)';
    } finally {
      client.close();
    }
    if (!mounted) return;
    setState(() => busy = false);
    await saveChat();
    if (ok && mic) await say(reply['text']!);
    listen();
  }

  Future<void> saveChat() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('chat', jsonEncode(msgs));
  }

  Future<void> settings() async {
    final s = TextEditingController(text: server), k = TextEditingController(text: token);
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
          title: const Text('Settings'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: s, decoration: const InputDecoration(labelText: 'Server address')),
            TextField(controller: k, obscureText: true, decoration: const InputDecoration(labelText: 'Access token')),
            SwitchListTile(title: const Text('Reduced motion'), value: still, onChanged: (v) {
              set(() {});
              setState(() { still = v; v ? anim.stop() : anim.repeat(); });
            }),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Save'))],
        )));
    server = s.text.trim();
    token = k.text.trim();
    final p = await SharedPreferences.getInstance();
    await p.setString('server', server);
    await p.setString('token', token);
  }

  Widget core(double size) => AnimatedBuilder(
      animation: anim,
      builder: (_, __) => CustomPaint(size: Size.square(size), painter: Core(anim.value, red, speaking || busy)));


  Widget glass(Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: accent.withOpacity(.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withOpacity(.45)),
          boxShadow: [BoxShadow(color: accent.withOpacity(.15), blurRadius: 24, blurStyle: BlurStyle.outer)]),
      child: child);

  Widget action(IconData icon, String label, VoidCallback f) =>
      OutlinedButton.icon(onPressed: f, icon: Icon(icon, color: accent), label: Text(label));

  @override
  Widget build(BuildContext context) {
    final hero = Column(mainAxisSize: MainAxisSize.min, children: [
      core(MediaQuery.sizeOf(context).width > 800 ? 300 : 150),
      Text(status, style: TextStyle(color: mic ? cyan : Colors.white60)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        action(mic ? Icons.mic : Icons.mic_off, mic ? 'Stop listening' : 'Start listening', toggleMic),
        action(Icons.remove_red_eye, 'Oracle Sight', () => setRed(!red)),
        action(Icons.play_circle, 'Open YouTube', () => run('open youtube')),
        action(Icons.stop, 'Stop speaking', () => tts.stop()),
      ]),
    ]);
    final chat = glass(Column(children: [
      Expanded(
          child: msgs.isEmpty
              ? const Center(child: Text('Ask ORACLE anything, in Hindi or English.'))
              : ListView(reverse: true, children: [
                  for (final m in msgs.reversed)
                    Align(
                        alignment: m['role'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                            margin: const EdgeInsets.all(4),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: m['role'] == 'user' ? accent.withOpacity(.3) : Colors.white10, borderRadius: BorderRadius.circular(14)),
                            child: SelectableText(m['text']!.isEmpty ? 'Thinking…' : m['text']!)))
                ])),
      TextField(
          controller: input,
          onSubmitted: run,
          decoration: InputDecoration(hintText: 'Message ORACLE', suffixIcon: IconButton(tooltip: 'Send', icon: const Icon(Icons.send), onPressed: () => run(input.text)))),
    ]));
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('ORACLE AI'), actions: [
        IconButton(tooltip: 'Delete chat history', onPressed: busy ? null : () { setState(msgs.clear); saveChat(); }, icon: const Icon(Icons.delete_outline)),
        IconButton(tooltip: 'Settings', onPressed: settings, icon: const Icon(Icons.settings))
      ]),
      body: SafeArea(
          child: Stack(children: [
        Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
                builder: (_, b) => b.maxWidth > 800
                    ? Row(children: [Expanded(child: Center(child: SingleChildScrollView(child: hero))), Expanded(child: chat)])
                    : Column(children: [hero, const SizedBox(height: 10), Expanded(child: chat)]))),
        Positioned(
            right: 0,
            top: 8,
            child: GestureDetector(
                onTap: wake,
                child: AnimatedContainer(
                    duration: Duration(milliseconds: still ? 0 : 350),
                    width: awake ? 200 : 52,
                    height: 52,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(color: const Color(0xEE140B2E), borderRadius: const BorderRadius.horizontal(left: Radius.circular(30)), border: Border.all(color: accent)),
                    child: Row(children: [
                      core(48),
                      if (awake) Expanded(child: Text(speaking ? ' Speaking' : busy ? ' Thinking' : ' Ready', maxLines: 1, softWrap: false)),
                    ])))),
        Positioned.fill(
            child: IgnorePointer(
                child: AnimatedBuilder(
                    animation: Listenable.merge([sight, anim]),
                    builder: (_, __) => sight.isAnimating
                        ? CustomPaint(painter: Cinematic(sight.value, anim.value))
                        : const SizedBox.shrink()))),
      ])),
    );
  }
}

class Core extends CustomPainter {
  Core(this.t, this.red, this.active);
  final double t;
  final bool red, active;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    if (red) return drawEye(canvas, c, r, 1, t, active);
    const a = violet, b = cyan;
    final pulse = 1 + sin(t * 2 * pi * (active ? 8 : 2)) * (active ? .09 : .04);
    canvas.drawCircle(c, r * .7 * pulse, Paint()..shader = RadialGradient(colors: [Colors.white, a, a.withOpacity(0)], stops: const [0, .35, 1]).createShader(Rect.fromCircle(center: c, radius: r * .7 * pulse)));
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = max(1, r / 70);
    for (var i = 0; i < 4; i++) {
      final rect = Rect.fromCircle(center: c, radius: r * (.45 + i * .16));
      final turn = t * 2 * pi * (i.isEven ? 1 : -1);
      for (var k = 0; k < 3; k++) {
        canvas.drawArc(rect, turn + k * 2 * pi / 3, 1.5, false, p..color = i.isEven ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(Core old) => true;
}

/// Original mechanical iris. p is formation progress from 0 to 1.
void drawEye(Canvas canvas, Offset c, double r, double p, double t, bool active) {
  double stage(double from, double to) => Curves.easeOutCubic.transform(((p - from) / (to - from)).clamp(0.0, 1.0));
  final beat = active ? sin(t * 2 * pi * 12) * .06 : sin(t * 2 * pi * 2) * .02;
  final line = Paint()..style = PaintingStyle.stroke..strokeWidth = max(1.0, r / 60)..color = crimson;
  Offset at(double angle, double d) => c + Offset.fromDirection(angle, d);

  final gather = stage(.1, .55);
  final rnd = Random(7);
  for (var i = 0; i < 90; i++) {
    final angle = rnd.nextDouble() * 2 * pi + t * 2 * pi;
    final d = r * (2.5 - rnd.nextDouble() - gather * 1.1);
    canvas.drawCircle(at(angle, d), r / 90, Paint()..color = Colors.orangeAccent.withOpacity(gather));
  }

  final lock = stage(.35, .75);
  for (var i = 0; i < 72; i++) {
    final angle = i * pi / 36 + (1 - lock) * pi + t * 2 * pi;
    canvas.drawLine(at(angle, r * .84), at(angle, r * (i % 6 == 0 ? .98 : .91)), line..color = crimson.withOpacity(lock));
  }
  canvas.drawCircle(c, r * .8 * lock, line);

  final open = stage(.5, .9);
  final iris = r * (.62 + beat) * open;
  for (var i = 0; i < 8; i++) {
    final angle = i * pi / 4 - t * 4 * pi;
    final blade = Path()..addPolygon([at(angle, iris), at(angle + pi / 4, iris), at(angle + pi / 2, iris * .38)], true);
    canvas.drawPath(blade, Paint()..color = crimson.withOpacity(.3));
    canvas.drawPath(blade, line..color = crimson);
  }
  if (iris > 0) {
    canvas.drawCircle(c, iris * .34, Paint()..shader = const RadialGradient(colors: [Colors.white, Colors.orangeAccent, Color(0x00FF3B2F)]).createShader(Rect.fromCircle(center: c, radius: iris * .34)));
  }

  if (p > .8) {
    final y = c.dy + sin(t * 2 * pi * 4) * r * .8;
    canvas.drawLine(Offset(c.dx - r, y), Offset(c.dx + r, y), line..color = Colors.white70);
  }
}

class Cinematic extends CustomPainter {
  Cinematic(this.p, this.t);
  final double p, t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = ((1 - p) * 4).clamp(0.0, 1.0);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black.withOpacity(.88 * fade));
    canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.white.withOpacity(fade));
    drawEye(canvas, size.center(Offset.zero), size.shortestSide * .42, p, t, false);
    canvas.restore();
    final flash = (1 - (p - .12).abs() / .1).clamp(0.0, 1.0);
    canvas.drawRect(Offset.zero & size, Paint()..color = crimson.withOpacity(flash * .7));
  }

  @override
  bool shouldRepaint(Cinematic old) => true;
}
