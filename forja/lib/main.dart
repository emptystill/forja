import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'logic/plan.dart';
import 'state/drive_backup.dart';
import 'state/store.dart';
import 'state/updater.dart';
import 'ui/common.dart';
import 'ui/food_tab.dart';
import 'ui/media.dart';
import 'ui/profile_form.dart';
import 'ui/profile_tab.dart';
import 'ui/progress_tab.dart';
import 'ui/rest_timer.dart';
import 'ui/train_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = ExerciseDb.fromJson(jsonDecode(await rootBundle.loadString('assets/data/exercises.json')) as Map<String, dynamic>);
  await Figure.load();
  final store = await Store.open(db);
  runApp(ForjaApp(store: store));
}

class ForjaApp extends StatefulWidget {
  const ForjaApp({super.key, required this.store});
  final Store store;

  @override
  State<ForjaApp> createState() => _ForjaAppState();
}

/// Modo claro u oscuro: el que elijas en Perfil, o el del teléfono ("Automático").
class _ForjaAppState extends State<ForjaApp> with WidgetsBindingObserver {
  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onStore);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(_onStore);
    super.dispose();
  }

  String _mode = '';
  void _onStore() {
    final m = store.themeMode;
    if (m != _mode) setState(() => _mode = m);
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final mode = store.themeMode;
    final dark = mode == 'dark' || (mode == 'auto' && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark);
    pal = dark ? Palette.darkPal : Palette.lightPal;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: pal.surface,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    ));
    // La clave rehace toda la interfaz al cambiar de modo, para que ningún color quede del modo anterior
    return KeyedSubtree(
      key: ValueKey(dark),
      child: MaterialApp(
        title: 'Forja',
        debugShowCheckedModeBanner: false,
        theme: forjaTheme(pal),
        home: ListenableBuilder(
          listenable: store,
          builder: (context, _) => store.profile == null ? Welcome(store: store) : Shell(store: store),
        ),
      ),
    );
  }
}

/// Primera pantalla: crear el plan o traer los datos de Mi Rutina.
class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            Center(
              child: Container(
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: kGrad,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [BoxShadow(color: kGlow.withValues(alpha: .5), blurRadius: 40, spreadRadius: -6)],
                ),
                child: const Text('🔥', style: TextStyle(fontSize: 48)),
              ),
            ),
            const SizedBox(height: 22),
            const Text('Forja', textAlign: TextAlign.center, style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: -.5)),
            const SizedBox(height: 8),
            Text('Tu rutina de gimnasio, tus calorías y tu progreso.\nGratis y sin cuentas: todo se queda en tu teléfono.',
                textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 15.5, height: 1.45)),
            const SizedBox(height: 36),
            const Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Point('🏋️', 'Rutina a tu medida', 'Según tu objetivo, tu nivel, tus días y dónde entrenas: gimnasio, casa, parque o sin equipo.'),
                _Point('📈', 'Progresa cada semana', 'Ciclos de 4 semanas, pesos sugeridos y ejercicios nuevos al terminar cada ciclo.'),
                _Point('🍽️', 'Calorías y menús', 'Tus calorías y macros, ideas de comidas y un contador de agua y proteína.'),
              ]),
            ),
            const SizedBox(height: 12),
            GradButton(
              big: true,
              label: 'Crear mi plan',
              onPressed: () async {
                final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ProfileForm(store: store)));
                if (r != null && context.mounted) toast(context, r);
              },
            ),
            const SizedBox(height: 10),
            SoftButton(icon: Icons.folder_open, label: 'Ya usaba Mi Rutina: restaurar mi copia', onPressed: () => Backup.restore(context, store)),
            const SizedBox(height: 10),
            Text('En Mi Rutina (la web), ve a Progreso → Guardar copia y elige aquí ese archivo. Se traen tu perfil, entrenamientos, pesos, medidas y fotos.',
                textAlign: TextAlign.center, style: kMutedSmall),
          ],
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.text);
  final String icon, title, text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(text, style: kMutedSmall),
            ]),
          ),
        ]),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.store});
  final Store store;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _tabs = ['rutina', 'nutricion', 'progreso', 'perfil'];
  static const _titles = ['Tu rutina', 'Comida y cuerpo', 'Tu progreso', 'Tu perfil'];
  late int _i = (_tabs.indexOf(widget.store.s['tab'] as String? ?? 'rutina')).clamp(0, 3);
  final _scroll = <int, ScrollController>{};

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    // Al abrir la app, mira en GitHub si hay una versión nueva (sin avisar si no hay conexión)
    DriveBackup.instance.auto(store);
    Updater.instance.check(quiet: true).then((_) {
      final v = Updater.instance.available;
      if (v != null && mounted) toast(context, '🔄 Hay una versión nueva de Forja (${v.version}). Mírala en Perfil.');
    });
  }

  void _go(int i) {
    setState(() => _i = i);
    store.s['tab'] = _tabs[i];
    store.save();
  }

  Future<void> _editProfile() async {
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ProfileForm(store: store)));
    if (r != null && mounted) {
      toast(context, r);
      _go(0);
    }
  }

  void _celebrate() {
    if (store.freshMedals.isEmpty) return;
    final fresh = [...store.freshMedals];
    store.freshMedals.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      toast(context, '🏅 ¡Nueva medalla! ${fresh.map((m) => '${m.icon} ${m.name}').join(' · ')}');
    });
  }

  @override
  Widget build(BuildContext context) {
    _celebrate();
    final pages = [
      TrainTab(store: store, onProgress: () => _go(2)),
      FoodTab(store: store, onEditProfile: _editProfile),
      ProgressTab(store: store, onBackup: () => Backup.saveToPhone(context, store)),
      ProfileTab(store: store, onEditProfile: _editProfile),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_i], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
      ),
      body: Stack(children: [
        PrimaryScrollController(controller: _scroll[_i] ??= ScrollController(), child: pages[_i]),
        const Positioned(left: 0, right: 0, bottom: 0, child: RestTimerBar()),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: _go,
        destinations: [
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Rutina'),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Comida'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: 'Progreso'),
          NavigationDestination(
            icon: ListenableBuilder(
              listenable: Updater.instance,
              builder: (_, _) => Badge(isLabelVisible: Updater.instance.available != null, child: const Icon(Icons.person_outline)),
            ),
            selectedIcon: const Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
