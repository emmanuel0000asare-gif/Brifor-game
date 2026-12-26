import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Game()));
}

class Fighter {
  final String name, image;
  final int power, speed, health;
  const Fighter(this.name, this.image, this.power, this.speed, this.health);
}

class Game extends StatefulWidget {
  const Game({super.key});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  final nameCtrl = TextEditingController();
  final rand = Random();
  final music = AudioPlayer();
  bool musicOn = true;

  final fighters = const [
    Fighter('Sei', 'assets/fighters/sei.png', 10, 2, 100),
    Fighter('Chowietey', 'assets/fighters/chowietey.png', 12, 1, 115),
    Fighter('Binewele', 'assets/fighters/binewele.png', 9, 3, 95),
    Fighter('Pinahunana', 'assets/fighters/pinahunana.png', 11, 2, 105),
    Fighter('Nagwinso', 'assets/fighters/nagwinso.png', 13, 1, 130),
    Fighter('Sansah', 'assets/fighters/sansah_boss.png', 16, 2, 175),
  ];
  final arenas = [
    'assets/arenas/village.jpg',
    'assets/arenas/market.jpg',
    'assets/arenas/village.jpg',
    'assets/arenas/night.jpg',
    'assets/arenas/night.jpg',
    'assets/arenas/palace.jpg',
  ];
  final stageSongs = [
    'music/gagaraa.mp3',
    'music/gagaraa.mp3',
    'music/ngan_maar.mp3',
    'music/ngan_maar.mp3',
    'music/naa_ba_poro.mp3',
    'music/am_the_king.mp3',
  ];

  int screen = 0, styleIndex = 0, stage = 0, coins = 500, gems = 20, bonusPower = 0;
  String player = '', talk = '', damageText = '';
  int pHp = 100, cHp = 100, meter = 0, combo = 0, round = 1, pWins = 0, cWins = 0, timeLeft = 60;
  double pX = 0.20, cX = 0.72;
  bool pJump = false, pCrouch = false, busy = false, matchOver = false, shakeP = false, shakeC = false;
  Timer? timer, aiTimer;

  Fighter get style => fighters[styleIndex];
  Fighter get cpu => fighters[stage];

  Future<void> playSong(String song) async {
    if (!musicOn) return;
    try {
      await music.stop();
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setVolume(0.45);
      await music.play(AssetSource(song));
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    playSong('music/libi_libi.mp3');
  }

  void startStory() {
    stage = 0;
    startMatch();
  }

  void startMatch() {
    pWins = 0; cWins = 0; round = 1;
    startRound();
  }

  void startRound() {
    timer?.cancel(); aiTimer?.cancel();
    playSong(stageSongs[stage]);
    setState(() {
      screen = 2; matchOver = false; busy = false;
      pHp = style.health; cHp = cpu.health;
      meter = 0; combo = 0; timeLeft = 60; pX = 0.20; cX = 0.72; damageText = '';
      talk = '${cpu.name}: Gwene a be?\n$player: Laa fɛɛ lɛɛ kaa gaa\n${cpu.name}: Dine engwe fo naa!\nSi pan piel a gyeere!';
    });
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || matchOver) return;
      if (timeLeft <= 1) {
        endRound(pHp / style.health >= cHp / cpu.health);
      } else {
        setState(() => timeLeft--);
      }
    });
    aiTimer = Timer.periodic(const Duration(milliseconds: 850), (_) => cpuMove());
  }

  void cpuMove() {
    if (!mounted || screen != 2 || matchOver || busy) return;
    setState(() {
      if ((cX - pX).abs() > 0.30) cX += cX > pX ? -0.06 : 0.06;
    });
    if ((cX - pX).abs() <= 0.34 && rand.nextInt(100) < 50 + stage * 7) cpuAttack();
  }

  void attack(String type) async {
    if (busy || matchOver) return;
    if (type == 'special' && meter < 100) {
      setState(() => talk = 'Special / Usi so: $meter%');
      return;
    }
    busy = true;
    bool inRange = (cX - pX).abs() <= 0.38 || type == 'special';
    int dmg = type == 'punch'
        ? style.power + bonusPower + rand.nextInt(7)
        : type == 'kick'
            ? style.power + bonusPower + 5 + rand.nextInt(9)
            : type == 'special'
                ? 28 + bonusPower + rand.nextInt(14)
                : 0;
    setState(() {
      if (type == 'block') {
        combo = 0;
        talk = '$player: Blocki!\n${cpu.name}: Fo bal koma!';
      } else if (!inRange) {
        combo = 0;
        talk = '${cpu.name}: Wa ka!';
      } else {
        cHp = max(0, cHp - dmg);
        combo++;
        shakeC = true;
        damageText = '-$dmg';
        talk = combo >= 3 ? 'Combo x$combo! 🔥\n${cpu.name}: Agyeii!' : '${cpu.name}: Agyeii!';
      }
      meter = type == 'special' ? 0 : min(100, meter + 25);
    });
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() { shakeC = false; damageText = ''; });
    busy = false;
    if (cHp <= 0) endRound(true);
  }

  void cpuAttack() async {
    if (matchOver) return;
    int dmg = cpu.power + rand.nextInt(9);
    if (pCrouch) dmg ~/= 2;
    if (pJump && rand.nextBool()) {
      setState(() => talk = '$player: Dodge!');
      return;
    }
    setState(() {
      pHp = max(0, pHp - dmg);
      shakeP = true;
      damageText = '-$dmg';
      talk = pHp <= 25 && pHp > 0 ? '$player: Fon ko ma naa!' : '$player: Agyeii!';
    });
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() { shakeP = false; damageText = ''; });
    if (pHp <= 0) endRound(false);
  }

  void endRound(bool won) {
    if (matchOver) return;
    matchOver = true;
    timer?.cancel(); aiTimer?.cancel();
    setState(() {
      if (won) pWins++; else cWins++;
      talk = won ? 'Fo winne na! 🏆\nMaa ne winne!' : 'Fo baar fo mɛɛ!\n${cpu.name}: Maa ne winne!';
    });
    if (pWins >= 2 || cWins >= 2) {
      if (pWins >= 2) {
        coins += 100 + stage * 50;
        playSong('music/winner.mp3');
      }
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => screen = 3);
      });
    } else {
      Future.delayed(const Duration(seconds: 2), () {
        round++;
        startRound();
      });
    }
  }

  Widget fighterImg(String path, double h) => Image.asset(path, height: h, fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Text('🥷🏾', style: TextStyle(fontSize: h * 0.7)));

  Widget hpBar(String name, int hp, int maxHp, Color c, bool right) => Expanded(
        child: Column(crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Text('$name • Health / Nyɛvur $hp', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          const SizedBox(height: 4),
          ClipRRect(borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(value: hp / maxHp, minHeight: 18, color: c, backgroundColor: Colors.black54)),
        ]),
      );

  Widget btn(String label, VoidCallback fn, Color c) => ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        onPressed: fn,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      );

  @override
  void dispose() {
    timer?.cancel(); aiTimer?.cancel(); music.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (screen == 0) {
      body = Column(children: [
        Row(children: [
          const CircleAvatar(backgroundColor: Colors.amber, child: Text('🥊')),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: nameCtrl,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(hintText: 'Enter your name / Yuor...',
                  hintStyle: TextStyle(color: Colors.white54), border: InputBorder.none))),
          Text('🪙 $coins   💎 $gems', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          IconButton(onPressed: () async {
            musicOn = !musicOn;
            if (musicOn) playSong('music/libi_libi.mp3'); else await music.pause();
            setState(() {});
          }, icon: Icon(musicOn ? Icons.volume_up : Icons.volume_off, color: Colors.white)),
        ]),
        Expanded(child: Row(children: [
          SizedBox(width: 130, child: Column(children: [
            for (final mode in ['🥊\nSTORY', '⚔️\nVERSUS', '🎯\nTRAINING'])
              Expanded(child: Container(margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: mode.contains('STORY') ? Colors.amber.shade700 : Colors.black54,
                      borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24)),
                  child: Center(child: Text(mode, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))))),
          ])),
          const SizedBox(width: 12),
          Expanded(child: Container(
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF0B1D2A), Color(0xFF3A1C00)]),
                borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.amber.shade700)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('Bɩrfʊɔr', style: TextStyle(color: Colors.amber, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 2)),
              fighterImg(style.image, 190),
              Text(style.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text('Power / Usi so ${style.power} • Speed ${style.speed} • Health / Nyɛvur ${style.health}',
                  style: const TextStyle(color: Colors.white70)),
              OutlinedButton(onPressed: () => setState(() => screen = 1),
                  child: const Text('CHANGE FIGHTER', style: TextStyle(color: Colors.amber))),
            ]),
          )),
        ])),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, height: 56, child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
          onPressed: () {
            if (nameCtrl.text.trim().isEmpty) return;
            setState(() => player = nameCtrl.text.trim());
            startStory();
          },
          child: const Text('START FIGHT / Ye piel a gyeere ▶', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        )),
      ]);
    } else if (screen == 1) {
      body = Column(children: [
        const Text('CHANGE FIGHTER', style: TextStyle(color: Colors.amber, fontSize: 28, fontWeight: FontWeight.w900)),
        Expanded(child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 1.5),
          itemCount: fighters.length,
          itemBuilder: (_, i) => Card(color: i == styleIndex ? Colors.amber : Colors.black54,
            child: InkWell(onTap: () => setState(() => styleIndex = i),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                fighterImg(fighters[i].image, 80),
                Text(fighters[i].name, style: TextStyle(color: i == styleIndex ? Colors.black : Colors.white, fontWeight: FontWeight.bold)),
                Text('Power / Usi so ${fighters[i].power} • Speed ${fighters[i].speed}',
                    style: TextStyle(color: i == styleIndex ? Colors.black : Colors.white70)),
              ]))),
        )),
        btn('BACK TO LOBBY', () => setState(() => screen = 0), Colors.deepOrange),
      ]);
    } else if (screen == 3) {
      bool wonMatch = pWins >= 2;
      bool finished = wonMatch && stage >= fighters.length - 1;
      body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(wonMatch ? '🏆' : '💀', style: const TextStyle(fontSize: 70)),
        Text(finished ? 'Maa ne winne! 👑' : wonMatch ? 'You Win! / Fo winne na!' : 'You Lose! / Fo baar fo mɛɛ!',
            style: const TextStyle(color: Colors.amber, fontSize: 32, fontWeight: FontWeight.w900)),
        Text('🪙 $coins • Power / Usi so +$bonusPower', style: const TextStyle(color: Colors.white, fontSize: 18)),
        const SizedBox(height: 20),
        Wrap(spacing: 10, children: [
          btn('Buy Power / Usi so +3 (100🪙)', () {
            if (coins >= 100) setState(() { coins -= 100; bonusPower += 3; });
          }, Colors.purple),
          if (wonMatch && !finished) btn('NEXT STAGE ▶', () { stage++; startMatch(); }, Colors.green),
          btn('Play Again / Ye la piel', () {
            playSong('music/libi_libi.mp3');
            setState(() => screen = 0);
          }, Colors.deepOrange),
        ]),
      ]);
    } else {
      body = Stack(children: [
        Positioned.fill(child: Image.asset(arenas[stage], fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: Colors.brown.shade800))),
        Positioned.fill(child: Container(color: Colors.black26)),
        Column(children: [
          Row(children: [
            hpBar(player, pHp, style.health, Colors.greenAccent, false),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Column(children: [
              Text('$timeLeft', style: const TextStyle(color: Colors.amber, fontSize: 28, fontWeight: FontWeight.w900)),
              Text('Round $round • $pWins-$cWins', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ])),
            hpBar(cpu.name, cHp, cpu.health, Colors.redAccent, true),
          ]),
          Row(children: [
            const Text('Special / Usi so ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(value: meter / 100, minHeight: 12, color: Colors.amber, backgroundColor: Colors.black54))),
            Text(' $meter%', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ]),
          Expanded(child: LayoutBuilder(builder: (_, box) => Stack(children: [
                AnimatedPositioned(duration: const Duration(milliseconds: 180),
                    left: pX * box.maxWidth - 60, bottom: pJump ? 90 : 10,
                    child: Transform.translate(offset: Offset(shakeP ? -12 : 0, 0),
                        child: fighterImg(style.image, pCrouch ? 130 : 190))),
                AnimatedPositioned(duration: const Duration(milliseconds: 220),
                    left: cX * box.maxWidth - 60, bottom: 10,
                    child: Transform.translate(offset: Offset(shakeC ? 12 : 0, 0),
                        child: Transform.flip(flipX: true, child: fighterImg(cpu.image, 190)))),
                Center(child: Text(damageText, style: const TextStyle(color: Colors.redAccent, fontSize: 40, fontWeight: FontWeight.w900))),
              ]))),
          Container(width: double.infinity, padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amber)),
              child: Text(talk, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            btn('⬅', () => setState(() => pX = (pX - 0.05 * style.speed).clamp(0.05, 0.90)), Colors.blueGrey),
            btn('➡', () => setState(() => pX = (pX + 0.05 * style.speed).clamp(0.05, 0.90)), Colors.blueGrey),
            btn('⬆ Jump', () async {
              if (pJump) return;
              setState(() => pJump = true);
              await Future.delayed(const Duration(milliseconds: 450));
              if (mounted) setState(() => pJump = false);
            }, Colors.teal),
            btn(pCrouch ? 'Stand' : '⬇ Crouch', () => setState(() => pCrouch = !pCrouch), Colors.teal),
            btn('👊 Punch / Gwer bloo', () => attack('punch'), Colors.deepOrange),
            btn('🦵 Kick / Tɛb', () => attack('kick'), Colors.purple),
            btn('🛡️ Block / Blocki', () => attack('block'), Colors.indigo),
            btn('⚡ Special / Usi so', () => attack('special'), Colors.amber.shade800),
          ]),
        ]),
      ]);
    }

    return Scaffold(body: Container(
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF050B12), Color(0xFF1A0D00)])),
      child: SafeArea(child: Padding(padding: const EdgeInsets.all(14), child: body)),
    ));
  }
}
