import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math' as math;

part 'main.g.dart';

// Potência ótica estimada por tipo de LED (em mW)
const Map<String, double> potenciasLED = {
  '640': 3.0,   // Vermelho
  '850': 7.7,   // Infravermelho 850 nm
  '940': 6.0,   // Infravermelho 940 nm
};
// Mapa "linha-coluna" -> comprimento de onda
const Map<String, String> ledWavelengthByPos = {
  // linha 1
  '11': '640', '12': '940', '13': '640', '14': '850', '15': '640',
  // linha 2
  '21': '940', '22': '850', '23': '940', '24': '640', '25': '850',
  // linha 3
  '31': '850', '32': '940', '33': '850', '34': '940', '35': '640',
  // linha 4
  '41': '850', '42': '640', '43': '940', '44': '640', '45': '850',
};

const List<String> coreRecomendado = ['22', '23', '32', '33'];


@HiveType(typeId: 0)
class Tratamento extends HiveObject {
  @HiveField(0)
  String nome;

  @HiveField(1)
  String tempo;

  @HiveField(2)
  List<List<String>> coordenadasPorDivisao;

  @HiveField(3)
  List<int> temposPorFase;

  @HiveField(4)
  double energiaTotal = 0.0;

  @HiveField(5)
  List<String> ledsCore = [];

  @HiveField(6)
  double energiaCore = 0.0;


  Tratamento({
    required this.nome,
    required this.tempo,
    required this.coordenadasPorDivisao,
    this.ledsCore = const [],
    this.energiaCore = 0.0,
    List<int>? temposPorFase,
    this.energiaTotal = 0.0,
  }): temposPorFase = temposPorFase ?? [];
}

@HiveType(typeId: 1)
class HistoricoItem extends HiveObject {
  @HiveField(0)
  String nomeTratamento;

  @HiveField(1)
  DateTime dataHora;

  HistoricoItem({
    required this.nomeTratamento,
    required this.dataHora,
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final dir = await getApplicationDocumentsDirectory();
  await Hive.initFlutter(dir.path);

  Hive.registerAdapter(TratamentoAdapter());
  Hive.registerAdapter(HistoricoItemAdapter());


  await Hive.openBox<Tratamento>('tratamentos');
  await Hive.openBox<HistoricoItem>('historico');

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFA31B14),
      brightness: Brightness.light,
    );

    final pastelBg = const Color(0xFFF7F6F6);


    final baseLight = ThemeData.light();
    final baseDark = ThemeData.dark();

    final light = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      textTheme: GoogleFonts.poppinsTextTheme(baseLight.textTheme),

      // ----------------- FUNDO GERAL -----------------
      scaffoldBackgroundColor: const Color(0xFFF7F6F6),

      // ----------------- APPBAR -----------------
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black.withOpacity(0.85),
        centerTitle: false,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.black87,
        ),
      ),

      // ----------------- BOTÃO PRINCIPAL -----------------
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFA31B14),
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: const StadiumBorder(),
        ),
      ),

      // ----------------- OUTLINED BUTTON -----------------
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFA31B14),
          side: const BorderSide(color: Color(0xFFA31B14), width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),

      // ----------------- CARTÕES -----------------
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shadowColor: Colors.black.withOpacity(0.05),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),

      // ----------------- LISTTILES -----------------
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),

      // ----------------- CHIPS -----------------
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        labelStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
        backgroundColor: const Color(0xFFF2D7D5),   // rosa suave pastel
        selectedColor: const Color(0xFFA31B14),      // vermelho elegante
      ),
    );



    final dark = ThemeData(
      colorScheme:
      ColorScheme.fromSeed(seedColor: scheme.primary, brightness: Brightness.dark),
      useMaterial3: true,
      textTheme: baseDark.textTheme,
      scaffoldBackgroundColor:
      Color.alphaBlend(scheme.primary.withOpacity(0.18), Colors.black),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle:
          const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: const StadiumBorder(),
        ),
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LedCare',
      theme: light,
      darkTheme: dark,
      themeMode: ThemeMode.light,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final scaled = (mq.textScaleFactor * 1.08).clamp(1.0, 1.20);
        return MediaQuery(
          data: mq.copyWith(textScaleFactor: scaled),
          child: child!,
        );
      },
      home: SplashScreen(),

    );
  }
}

String capitalize(String s) {
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1).toLowerCase();
}


class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [

          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.blur_on,
                    size: 100,
                    color: Colors.black87,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'LedCare',
                    style: GoogleFonts.poppins(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 40),
                  FilledButton(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const HomePage()),
                      );
                    },
                    child: const Text('Começar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}



class LedCareAppBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget>? actions;
  final bool showBack;
  final double logoHeight;
  final Offset logoOffset;
  final double? titleSpacingOverride;
  final double titleFontSize;

  const LedCareAppBar({
    super.key,
    this.actions,
    this.showBack = true,
    this.logoHeight = 24,
    this.logoOffset = Offset.zero,
    this.titleSpacingOverride,
    this.titleFontSize = 18,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: showBack,
      titleSpacing: titleSpacingOverride ?? 0,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.translate(
            offset: logoOffset,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Image.asset(
                'assets/logo.png',
                height: logoHeight,
                errorBuilder: (_, __, ___) =>
                const Icon(Icons.blur_on, size: 20),
              ),
            ),
          ),
          Text(
            'LedCare',
            style: GoogleFonts.poppins(
              fontSize: titleFontSize,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
        ],
      ),
      actions: actions,
    );
  }
}



class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: const LedCareAppBar(
        showBack: false,
        logoHeight: 28,
        titleFontSize: 22,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(height: 90),
            _HomeButton(
              icon: Icons.add,
              label: "Criar Tratamento",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CriarTratamentoPage()),
                );
              },
              color: Colors.white,
              iconColor: const Color(0xFFA31B14),
            ),
            const SizedBox(height: 20),
            _HomeButton(
              icon: Icons.list_alt,
              label: "Lista de Tratamentos",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ListaTratamentosPage()),
                );
              },
              color: Colors.white,
              iconColor: const Color(0xFFC83A32),
            ),
            const SizedBox(height: 20),
            _HomeButton(
              icon: Icons.history,
              label: "Histórico",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoricoPage()),
                );
              },
              color: Colors.white,
              iconColor: const Color(0xFFD65C55),
            ),
          ],
        ),
      ),
    );

  }
}

class _HomeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;

  const _HomeButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 105,
        width: double.infinity,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(
            color: Colors.black.withOpacity(0.25),
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(width: 22),
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(width: 26),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


//Cada LED na matriz é controlado por multiplexação, ficando ativo apenas durante ¼ do ciclo de varrimento.
// Assim, a potência média total do conjunto é reduzida por um fator de 0.25.
// Este fator é aplicado na função de cálculo da energia, garantindo que o valor de energia total (J) exibido na aplicação
// reflete corretamente o tempo efetivo de emissão de cada LED durante o tratamento.


double calcularEnergiaMatriz(List<String> ledsAtivos, double tempoSegundos) {
  double potenciaTotalmW = 0.0;

  for (String led in ledsAtivos) {
    if (led.contains('850')) potenciaTotalmW += potenciasLED['850']!;
    else if (led.contains('940') || led.contains('950')) potenciaTotalmW += potenciasLED['940']!;
    else if (led.contains('640')) potenciaTotalmW += potenciasLED['640']!;
  }

  // === FATOR DE MULTIPLEXAÇÃO ===
  // No ESP32 é 1 linha ativa de cada vez (4 linhas totais)
  // => fEff = 1 / 4 = 0.25
  const double fEff = 0.25; // Fração de tempo ON de cada LED

  double potenciaMediaW = (potenciaTotalmW / 1000.0) * fEff;

  return potenciaMediaW * tempoSegundos;
}

class CriarTratamentoPage extends StatefulWidget {
  @override
  _CriarTratamentoPageState createState() => _CriarTratamentoPageState();
}

class _CriarTratamentoPageState extends State<CriarTratamentoPage> {
  final nomeController = TextEditingController();
  final divisoesController = TextEditingController();
  List<TextEditingController> temposControllers = [];

  @override
  void dispose() {
    nomeController.dispose();
    divisoesController.dispose();
    for (var c in temposControllers) c.dispose();
    super.dispose();
  }

  int get tempoTotal {
    return temposControllers.fold<int>(
      0,
          (soma, c) => soma + (int.tryParse(c.text) ?? 0),
    );
  }

  InputDecoration _decorationCampoTexto({
    required BuildContext context,
    String? hint,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: Colors.black.withOpacity(0.15),
          width: 0.9,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: Colors.black.withOpacity(0.15),
          width: 0.9,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: cs.primary,
          width: 1.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LedCareAppBar(),


      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
          child: FilledButton(
            child: const Text('Seguinte'),
            onPressed: () async {
              String nome = nomeController.text.trim();
              int? divs = int.tryParse(divisoesController.text);


              if (nome.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('O nome não pode estar vazio.')),
                );
                return;
              }
              if (nome.length > 30) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('O nome não pode exceder 30 caracteres.')),
                );
                return;
              }


              if (divs == null || divs <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Indica um número de fases válido.')),
                );
                return;
              }
              if (divs > 99) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('O número máximo permitido são 99 fases.')),
                );
                return;
              }


              final tempoTotalCalculado = temposControllers.fold<int>(
                0,
                    (soma, c) => soma + (int.tryParse(c.text) ?? 0),
              );

              if (tempoTotalCalculado <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Insere tempos válidos (>0 segundos).')),
                );
                return;
              }

              if (tempoTotalCalculado > 1200) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('O tempo total não pode exceder 1200 segundos (20 minutos).')),
                );
                return;
              }


              final querAjustar = await Navigator.push<bool>(
                context,
                MaterialPageRoute(builder: (_) => const FocoTerapPage()),
              );

              final ajustar = querAjustar ?? false;

// Se NÃO ajustar → usar core recomendado e seguir direto
              if (!ajustar) {
                final List<String> ledsCoreSelecionados = List<String>.from(coreRecomendado);

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ConfigurarTratamentoPage(
                      nome: nomeController.text,
                      tempo: tempoTotalCalculado.toString(),
                      divisoes: divs,
                      temposPorFase: temposControllers
                          .map((c) => int.tryParse(c.text) ?? 0)
                          .toList(),
                      ledsCore: ledsCoreSelecionados,
                    ),
                  ),
                );

                return;
              }

// Se SIM ajustar → abre a SelecionarCorePage
              final coreEscolhido = await Navigator.push<List<String>>(
                context,
                MaterialPageRoute(
                  builder: (context) => SelecionarCorePage(
                    nomeController: nomeController,
                    tempoTotal: tempoTotalCalculado.toDouble(),
                    divs: divs,
                    temposControllers: temposControllers,
                  ),
                ),
              );

              if (coreEscolhido != null && coreEscolhido.length == 4) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ConfigurarTratamentoPage(
                      nome: nomeController.text,
                      tempo: tempoTotalCalculado.toString(),
                      divisoes: divs,
                      temposPorFase: temposControllers
                          .map((c) => int.tryParse(c.text) ?? 0)
                          .toList(),
                      ledsCore: coreEscolhido,
                    ),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Seleciona exatamente 4 LEDs para o foco terapêutico.')),
                );
              }

            },

          ),
        ),
      ),

      // ======== CORPO PRINCIPAL ========
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [

            // ======== TÍTULO + SUBTÍTULO ========
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Criar Tratamento",
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(Icons.edit_note_rounded,
                          size: 18, color: Colors.black54),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          "Preencha as parâmetros do tratamento",
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ======= FORMULÁRIO COMPLETO =======
            Text(
              'Nome do Utilizador',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black.withOpacity(0.75),
              ),
            ),
            const SizedBox(height: 8),

            TextField(
              controller: nomeController,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black.withOpacity(0.65),
              ),
              decoration: _decorationCampoTexto(context: context),
            ),

            const SizedBox(height: 24),

            Text(
              'Quantas fases do tratamento pretende configurar?',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black.withOpacity(0.75),
              ),
            ),
            const SizedBox(height: 8),

            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 65,
                height: 65,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.black.withOpacity(0.15),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    )
                  ],
                ),
                child: Center(
                  child: TextField(
                    controller: divisoesController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.black.withOpacity(0.65),
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (value) {
                      int n = int.tryParse(value) ?? 0;

                      for (var c in temposControllers) c.dispose();

                      temposControllers =
                          List.generate(n, (_) => TextEditingController());

                      setState(() {});
                    },
                  ),
                ),
              ),
            ),

            if (temposControllers.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),

                  Text(
                    'Duração de cada fase (segundos)',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: Colors.black.withOpacity(0.75),
                    ),
                  ),

                  const SizedBox(height: 16),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children:
                      List.generate(temposControllers.length, (i) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // 🔹 ORDINAL (1º, 2º, 3º, ...)
                              Text(
                                '${i + 1}º',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black.withOpacity(0.65),
                                ),
                              ),

                              const SizedBox(width: 8),


                              Container(
                                width: 65,
                                height: 65,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.black.withOpacity(0.15),
                                    width: 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: TextField(
                                    controller: temposControllers[i],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black.withOpacity(0.65),
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      isCollapsed: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );

                      }),
                    ),
                  ),

                  Container(
                    margin: const EdgeInsets.only(top: 20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.black.withOpacity(0.1),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 18,
                          color: Colors.black.withOpacity(0.7),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Tempo total →',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.black.withOpacity(0.65),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatarTempo(tempoTotal),
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),

                  ),
                ],
              ),

            const SizedBox(height: 120),

          ],
        ),
      ),
    );
  }

}

class SelecionarCorePage extends StatefulWidget {
  final TextEditingController nomeController;
  final double tempoTotal;
  final int divs;
  final List<TextEditingController> temposControllers;
  final List<String>? ledsSelecionadosIniciais;

  const SelecionarCorePage({
    super.key,
    required this.nomeController,
    required this.tempoTotal,
    required this.divs,
    required this.temposControllers,
    this.ledsSelecionadosIniciais,
  });

  @override
  _SelecionarCorePageState createState() => _SelecionarCorePageState();
}

class _SelecionarCorePageState extends State<SelecionarCorePage> {
  List<String> ledsSelecionadosNoCore = [];

  @override
  void initState() {
    super.initState();

    // Se estiver a editar, usa os LEDs já escolhidos
    if (widget.ledsSelecionadosIniciais != null) {
      ledsSelecionadosNoCore = List.from(widget.ledsSelecionadosIniciais!);
    } else {
      // Sugestão inicial 2x2
      ledsSelecionadosNoCore = ['22', '23', '32', '33'];
    }
  }

  void toggleLed(String pos) {
    setState(() {
      if (ledsSelecionadosNoCore.contains(pos)) {
        ledsSelecionadosNoCore.remove(pos);
      } else {
        if (ledsSelecionadosNoCore.length < 4) {
          ledsSelecionadosNoCore.add(pos);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: LedCareAppBar(
        showBack: true,
        titleFontSize: 18,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),

            // ======== TÍTULO ESTILO "GREEN GARDEN" ========
            Text(
              "Core",
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 6),

            // ======== SUBTÍTULO COM ÍCONE ========
            Row(
              children: [
                Icon(
                  Icons.grid_view_rounded,
                  size: 18,
                  color: Colors.black54,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "Selecione 4 LEDs em formato 2×2",
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // ================= MATRIZ =================
            Center(
              child: Column(
                children: List.generate(4, (linha) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (coluna) {
                      String pos = '${linha + 1}${coluna + 1}';
                      bool selecionado =
                      ledsSelecionadosNoCore.contains(pos);

                      return GestureDetector(
                        onTap: () => toggleLed(pos),
                        child: Container(
                          margin: const EdgeInsets.all(6),
                          width: 55,
                          height: 55,
                          decoration: BoxDecoration(
                            color: selecionado
                                ? Theme.of(context)
                                .colorScheme
                                .secondaryContainer
                                : Colors.grey[200],
                            border: Border.all(
                              color: selecionado
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.black26,
                              width: selecionado ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    }),
                  );
                }),
              ),
            ),

            const Spacer(),

            // ======== BOTÃO CONFIRMAR ========
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (ledsSelecionadosNoCore.length == 4) {
                    Navigator.pop(context, ledsSelecionadosNoCore);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Seleciona exatamente 4 LEDs para o core.'),
                      ),
                    );
                  }
                },
                child: const Text("Confirmar Core"),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),

    );
  }
}


class ConfigurarTratamentoPage extends StatefulWidget {
  final String nome;
  final String tempo;
  final int divisoes;
  final List<int> temposPorFase;
  final List<String> ledsCore;

  const ConfigurarTratamentoPage({
    required this.nome,
    required this.tempo,
    required this.divisoes,
    required this.temposPorFase,
    required this.ledsCore,
  });

  @override
  _ConfigurarTratamentoPageState createState() =>
      _ConfigurarTratamentoPageState();
}

class _ConfigurarTratamentoPageState extends State<ConfigurarTratamentoPage> {
  late List<List<String>> coordenadasPorDivisao;
  late List<int> temposPorFase;
  int currentDivisao = 0;

  // Etapa atual
  double energiaAtual = 0.0;
  double energiaCore = 0.0;
  double energiaRestante = 0.0;

  // Acumulado em TODAS as etapas
  double energiaTotal = 0.0;
  double energiaCoreAcumulada = 0.0;
  double energiaRestanteAcumulada = 0.0;

  @override
  void initState() {
    super.initState();
    coordenadasPorDivisao = List.generate(widget.divisoes, (_) => <String>[]);
    temposPorFase = List.from(widget.temposPorFase);
    _recalcularEnergiaAtualETotal();
  }

  List<String> _wavelengthsForDivision(int divIndex) {
    final posList = coordenadasPorDivisao[divIndex];
    return posList.map((pos) => ledWavelengthByPos[pos] ?? '850').toList();
  }

  void _recalcularEnergiaAtualETotal() {
    if (currentDivisao >= coordenadasPorDivisao.length) return;

    final ledsCoreSet = widget.ledsCore;

    // ======== ENERGIA DA ETAPA ATUAL ========
    final tempoAtual = (currentDivisao < temposPorFase.length)
        ? temposPorFase[currentDivisao].toDouble()
        : 0.0;

    final ledsAtivos = coordenadasPorDivisao[currentDivisao];

    final ledsNoCoreAtual =
    ledsAtivos.where((pos) => ledsCoreSet.contains(pos)).toList();
    final ledsForaDoCoreAtual =
    ledsAtivos.where((pos) => !ledsCoreSet.contains(pos)).toList();

    energiaCore = calcularEnergiaMatriz(
      ledsNoCoreAtual
          .map((p) => ledWavelengthByPos[p] ?? '850')
          .toList(),
      tempoAtual,
    );

    energiaRestante = calcularEnergiaMatriz(
      ledsForaDoCoreAtual
          .map((p) => ledWavelengthByPos[p] ?? '850')
          .toList(),
      tempoAtual,
    );

    energiaAtual = energiaCore + energiaRestante;

    // ======== ENERGIA ACUMULADA EM TODAS AS ETAPAS ========
    double somaTotal = 0.0;
    double somaCore = 0.0;
    double somaRestante = 0.0;

    for (int i = 0; i < coordenadasPorDivisao.length; i++) {
      final tDiv = (i < temposPorFase.length) ? temposPorFase[i].toDouble() : 0.0;
      final ledsDiv = coordenadasPorDivisao[i];

      final ledsCoreDiv =
      ledsDiv.where((pos) => ledsCoreSet.contains(pos)).toList();
      final ledsForaCoreDiv =
      ledsDiv.where((pos) => !ledsCoreSet.contains(pos)).toList();

      final energiaCoreDiv = calcularEnergiaMatriz(
        ledsCoreDiv.map((p) => ledWavelengthByPos[p] ?? '850').toList(),
        tDiv,
      );

      final energiaRestanteDiv = calcularEnergiaMatriz(
        ledsForaCoreDiv.map((p) => ledWavelengthByPos[p] ?? '850').toList(),
        tDiv,
      );

      somaCore += energiaCoreDiv;
      somaRestante += energiaRestanteDiv;
      somaTotal += (energiaCoreDiv + energiaRestanteDiv);
    }

    energiaCoreAcumulada = somaCore;
    energiaRestanteAcumulada = somaRestante;
    energiaTotal = somaTotal;

    setState(() {});
  }

  void toggleCoordenada(int linha, int coluna) {
    final pos = '${linha + 1}${coluna + 1}';
    setState(() {
      if (coordenadasPorDivisao[currentDivisao].contains(pos)) {
        coordenadasPorDivisao[currentDivisao].remove(pos);
      } else {
        coordenadasPorDivisao[currentDivisao].add(pos);
      }
    });
    _recalcularEnergiaAtualETotal();
  }


  Color getCorEnergiaCore(double energia) {
    if (energia < 4.0) return Colors.grey;
    if (energia <= 6.0) return Colors.green;
    if (energia <= 8.0) return Colors.yellow.shade700;
    return Colors.redAccent;
  }


  Color getCorEnergiaRestante(double energia) {
    if (energia <= 30) return Colors.green;
    return Colors.redAccent;
  }

  Color getEnergiaGradiente(double energia) {
    // 🔴 abaixo do mínimo aceitável
    if (energia <= 4.0) return Colors.red;

    // 🔴➡️🟢 de 4 a 6 (aproxima do ideal)
    if (energia <= 6.0) {
      final t = (energia - 4.0) / 2.0; // 0..1
      return Color.lerp(Colors.red, Colors.green, t)!;
    }

    // 🟢➡️🔴 de 6 a 8 (afasta do ideal até ao limite)
    if (energia <= 8.0) {
      final t = (energia - 6.0) / 2.0; // 0..1
      return Color.lerp(Colors.green, Colors.red, t)!;
    }

    // 🔴 acima do limite
    return Colors.red;
  }


  Color corEnergiaCoreCircular(double energia) {
    if (energia <= 4.0) return Colors.redAccent;

    if (energia <= 6.0) {
      double t = (energia - 4.0) / 2.0;
      return Color.lerp(Colors.redAccent, Colors.green, t)!;
    }

    return Colors.green;
  }


  //  MATRIZ RESTANTE – usa energiaRestanteAcumulada
  Color corEnergiaMatrizCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 15.0) {
      double t = energia / 15.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 30.0) {
      double t = (energia - 15.0) / 15.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }


  // TOTAL – já era acumulado
  Color corEnergiaTotalCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 17.0) {
      double t = energia / 17.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 34.0) {
      double t = (energia - 17.0) / 17.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }

  void guardarTratamento() async {
    final box = Hive.box<Tratamento>('tratamentos');

    if (coordenadasPorDivisao.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhuma divisão configurada.')),
      );
      return;
    }

    if (temposPorFase.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum tempo definido para as fases.')),
      );
      return;
    }

    if (temposPorFase.length != coordenadasPorDivisao.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O número de tempos e divisões não coincide.'),
        ),
      );
      return;
    }

    final tempoTotal = temposPorFase.fold<int>(0, (a, b) => a + b);

    // Validação de tempo máximo (1200 segundos)
    if (tempoTotal > 1200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O tempo total não pode exceder 1200 segundos (20 minutos).'),
        ),
      );
      return;
    }


    // Validação de energia máxima
    if (energiaCoreAcumulada > 6.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A energia no core não pode exceder 6 J.'),
        ),
      );
      return;
    }

    if (energiaTotal > 36.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A energia total não pode exceder 36 J.'),
        ),
      );
      return;
    }


    final novoTratamento = Tratamento(
      nome: widget.nome,
      tempo: tempoTotal.toString(),
      coordenadasPorDivisao: coordenadasPorDivisao,
      temposPorFase: temposPorFase,
      energiaTotal: energiaTotal,
      energiaCore: energiaCoreAcumulada,
      ledsCore: widget.ledsCore,
    );

    await box.add(novoTratamento);

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomePage()),
          (Route<dynamic> route) => false,
    );
  }


  Widget buildMatrizSelecionavel() {
    final cs = Theme.of(context).colorScheme;
    final faseIndex = currentDivisao.clamp(0, widget.divisoes - 1);

    return CustomPaint(
      painter: CorePainter(widget.ledsCore),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(4, (linha) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (coluna) {
              String pos = '${linha + 1}${coluna + 1}';
              bool selecionado =
              coordenadasPorDivisao[faseIndex].contains(pos);
              String? wavelength = ledWavelengthByPos[pos];

              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => toggleCoordenada(linha, coluna),
                child: Container(
                  margin: const EdgeInsets.all(4),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color:
                    selecionado ? cs.primaryContainer : Colors.grey[200],
                    border: Border.all(
                      color: selecionado ? cs.primary : Colors.black45,
                      width: selecionado ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      wavelength ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selecionado
                            ? cs.onPrimaryContainer
                            : Colors.black87,
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const LedCareAppBar(),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),

            Text(
              "LEDs",
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 6),

            Row(
              children: [
                const Icon(
                  Icons.light_mode_outlined,
                  size: 18,
                  color: Colors.black54,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "Selecione os LEDs que quer ativar nesta etapa",
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            buildMatrizSelecionavel(),
            const SizedBox(height: 22),


            BarraSegmentadaEtapas(
              total: widget.divisoes,
              atual: currentDivisao,
            ),

            const SizedBox(height: 22),


            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaCoreAcumulada,
                      max: 6.0,
                      cor: corEnergiaCoreCircular(energiaCoreAcumulada),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Core",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaRestanteAcumulada,
                      max: 30.0,
                      cor: corEnergiaMatrizCircular(energiaRestanteAcumulada),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Resto da Matriz",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaTotal,
                      max: 34.0,
                      cor: corEnergiaTotalCircular(energiaTotal),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Energia Total",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),



            Row(
              children: [
                if (currentDivisao > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => currentDivisao--);
                        _recalcularEnergiaAtualETotal();
                      },
                      child: const Text('Anterior'),
                    ),
                  ),
                if (currentDivisao > 0) const SizedBox(width: 10),
                if (currentDivisao < widget.divisoes - 1)
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () {
                        setState(() => currentDivisao++);
                        _recalcularEnergiaAtualETotal();
                      },
                      child: const Text('Seguinte'),
                    ),
                  ),
                if (currentDivisao == widget.divisoes - 1)
                  Expanded(
                    child: FilledButton(
                      onPressed: guardarTratamento,
                      child: const Text('Guardar'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}




class CircularEnergyIndicator extends StatelessWidget {
  final double valor;
  final double max;
  final Color cor;
  final double tamanho;

  const CircularEnergyIndicator({
    super.key,
    required this.valor,
    required this.max,
    required this.cor,
    this.tamanho = 80,
  });

  @override
  Widget build(BuildContext context) {
    final proporcao = (valor / max).clamp(0.0, 1.0);

    return SizedBox(
      width: tamanho,
      height: tamanho,
      child: CustomPaint(
        painter: _CirclePainter(
          proporcao: proporcao,
          cor: cor,
        ),
        child: Center(
          child: Text(
            '${valor.toStringAsFixed(1)} J',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  final double proporcao;
  final Color cor;

  _CirclePainter({required this.proporcao, required this.cor});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 6.0;
    final radius = (size.width / 2) - strokeWidth;
    final center = Offset(size.width / 2, size.height / 2);

    final fundo = Paint()
      ..color = Colors.grey.shade300.withOpacity(0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final frente = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    // círculo base
    canvas.drawCircle(center, radius, fundo);

    // arco preenchido
    final rect = Rect.fromCircle(center: center, radius: radius);
    final startAngle = -math.pi / 2; // começa em cima
    final sweepAngle = 2 * math.pi * proporcao;

    canvas.drawArc(rect, startAngle, sweepAngle, false, frente);
  }

  @override
  bool shouldRepaint(covariant _CirclePainter oldDelegate) {
    return oldDelegate.proporcao != proporcao || oldDelegate.cor != cor;
  }
}




class CorePainter extends CustomPainter {
  final List<String> ledsCore;
  CorePainter(this.ledsCore);

  @override
  void paint(Canvas canvas, Size size) {
    if (ledsCore.isEmpty) return;


    const double cellSize = 42;
    const double margin = 4;
    const double spacing = cellSize + margin * 2;


    final coords = ledsCore.map((pos) {
      final row = int.parse(pos[0]) - 1;
      final col = int.parse(pos[1]) - 1;
      return Offset(col * spacing, row * spacing);
    }).toList();


    final minX = coords.map((o) => o.dx).reduce((a, b) => a < b ? a : b);
    final maxX = coords.map((o) => o.dx).reduce((a, b) => a > b ? a : b);
    final minY = coords.map((o) => o.dy).reduce((a, b) => a < b ? a : b);
    final maxY = coords.map((o) => o.dy).reduce((a, b) => a > b ? a : b);


    const double correcaoX = spacing + 9;
    const double correcaoY = 4;


    final rect = Rect.fromLTRB(
      minX + correcaoX,
      minY + correcaoY,
      maxX + cellSize + correcaoX,
      maxY + cellSize + correcaoY,
    );


    final paint = Paint()
      ..color = Colors.redAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class CorePainterMini extends CustomPainter {
  final List<String> ledsCore;

  CorePainterMini(this.ledsCore);

  @override
  void paint(Canvas canvas, Size size) {
    if (ledsCore.isEmpty) return;

    const double cellSize = 20;
    const double margin = 2;
    const double spacing = cellSize + margin * 2;

    // MAPEAMENTO DOS LEDs DO CORE (rows e cols)
    final coords = ledsCore.map((pos) {
      final row = int.parse(pos[0]) - 1;
      final col = int.parse(pos[1]) - 1;
      return Offset(col.toDouble(), row.toDouble());
    }).toList();

    final minRow = coords.map((o) => o.dy).reduce((a, b) => a < b ? a : b);
    final maxRow = coords.map((o) => o.dy).reduce((a, b) => a > b ? a : b);
    final minCol = coords.map((o) => o.dx).reduce((a, b) => a < b ? a : b);
    final maxCol = coords.map((o) => o.dx).reduce((a, b) => a > b ? a : b);

    final left = minCol * spacing + margin;
    final top = minRow * spacing + margin;
    final right = (maxCol * spacing) + cellSize + margin;
    final bottom = (maxRow * spacing) + cellSize + margin;

    final rect = Rect.fromLTRB(left, top, right, bottom);

    final paint = Paint()
      ..color = Colors.redAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}


String formatarTempo(int segundos) {
  final minutos = segundos ~/ 60;
  final restoSegundos = segundos % 60;
  if (minutos > 0) {
    return '$minutos:${restoSegundos.toString().padLeft(2, '0')} min';
  } else {
    return '$segundos s';
  }
}


class EditarTratamentoPage extends StatefulWidget {
  final Tratamento tratamento;
  final List<String> ledsCore;

  const EditarTratamentoPage({
    super.key,
    required this.tratamento,
    required this.ledsCore,
  });

  @override
  _EditarTratamentoPageState createState() => _EditarTratamentoPageState();
}

class _EditarTratamentoPageState extends State<EditarTratamentoPage> {
  late TextEditingController nomeController;
  late List<List<String>> coordenadasPorDivisao;
  late List<TextEditingController> temposControllers;
  late List<int> temposPorFase;

  int currentDivisao = 0;

  // --- ENERGIA (J) ---
  double energiaAtual = 0.0;
  double energiaTotal = 0.0;
  double energiaCore = 0.0;
  double energiaRestante = 0.0;

  @override
  void initState() {
    super.initState();

    nomeController = TextEditingController(text: widget.tratamento.nome);
    coordenadasPorDivisao = List.from(widget.tratamento.coordenadasPorDivisao);
    temposPorFase = widget.tratamento.temposPorFase;
    temposControllers = widget.tratamento.temposPorFase
        .map((t) => TextEditingController(text: t.toString()))
        .toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recalcularEnergiaAtualETotal();
    });
  }

  @override
  void dispose() {
    nomeController.dispose();
    for (var c in temposControllers) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _decorationCampoTexto(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: Colors.black.withOpacity(0.15),
          width: 0.9,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: Colors.black.withOpacity(0.15),
          width: 0.9,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: cs.primary,
          width: 1.2,
        ),
      ),
    );
  }

  List<String> _wavelengthsForDivision(int divIndex) {
    final posList = coordenadasPorDivisao[divIndex];
    return posList.map((pos) => ledWavelengthByPos[pos] ?? '850').toList();
  }

  void _recalcularEnergiaAtualETotal() {
    double somaCore = 0.0;
    double somaRestante = 0.0;

    for (int i = 0; i < coordenadasPorDivisao.length; i++) {
      final tempo = (i < temposControllers.length)
          ? (int.tryParse(temposControllers[i].text) ?? 0).toDouble()
          : 0.0;

      final ledsAtuais = coordenadasPorDivisao[i];
      final ledsCore = widget.ledsCore;

      final ledsNoCore =
      ledsAtuais.where((pos) => ledsCore.contains(pos)).toList();
      final ledsForaCore =
      ledsAtuais.where((pos) => !ledsCore.contains(pos)).toList();

      somaCore += calcularEnergiaMatriz(
        ledsNoCore.map((pos) => ledWavelengthByPos[pos] ?? "").toList(),
        tempo,
      );

      somaRestante += calcularEnergiaMatriz(
        ledsForaCore.map((pos) => ledWavelengthByPos[pos] ?? "").toList(),
        tempo,
      );
    }

    setState(() {
      energiaCore = somaCore;
      energiaRestante = somaRestante;
      energiaTotal = somaCore + somaRestante;
    });
  }

  String _ordinalDivisao(int index) {
    final n = index + 1;

    if (n % 100 >= 11 && n % 100 <= 13) return '${n}ª';

    return '${n}ª';
  }



  void toggleCoordenada(int linha, int coluna) {
    String pos = '${linha + 1}${coluna + 1}';
    setState(() {
      if (coordenadasPorDivisao[currentDivisao].contains(pos)) {
        coordenadasPorDivisao[currentDivisao].remove(pos);
      } else {
        coordenadasPorDivisao[currentDivisao].add(pos);
      }
    });

    _recalcularEnergiaAtualETotal();
  }

  Color getCorEnergiaCore(double energia) {
    if (energia < 4.0) return Colors.grey;
    if (energia <= 6.0) return Colors.green;
    if (energia <= 8.0) return Colors.yellow.shade700;
    return Colors.redAccent;
  }

  Color getCorEnergiaRestante(double energia) {
    if (energia <= 30) return Colors.green;
    return Colors.redAccent;
  }

  Color getEnergiaGradiente(double energia) {
    if (energia <= 4.0) return Colors.red;

    if (energia <= 6.0) {
      double t = (energia - 4.0) / 2.0;
      return Color.lerp(Colors.red, Colors.green, t)!;
    }

    if (energia <= 8.0) {
      double t = (energia - 6.0) / 2.0;
      return Color.lerp(Colors.green, Colors.red, t)!;
    }

    return Colors.red;
  }


  Color corEnergiaCoreCircular(double energia) {
    if (energia <= 4.0) return Colors.redAccent;

    if (energia <= 6.0) {
      double t = (energia - 4.0) / 2.0;
      return Color.lerp(Colors.redAccent, Colors.green, t)!;
    }

    return Colors.green;
  }


  Color corEnergiaMatrizCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 15.0) {
      double t = energia / 15.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 30.0) {
      double t = (energia - 15.0) / 15.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }


  Color corEnergiaTotalCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 17.0) {
      double t = energia / 17.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 34.0) {
      double t = (energia - 17.0) / 17.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }


  Future<void> guardarAlteracoes() async {
    final novosTempos =
    temposControllers.map((c) => int.tryParse(c.text) ?? 0).toList();

    final tempoTotal = novosTempos.fold(0, (a, b) => a + b);

    // Validação: tempo total ≤ 1200s
    if (tempoTotal > 1200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O tempo total não pode exceder 1200 segundos (20 minutos).'),
        ),
      );
      return;
    }

    // Validação: energia core ≤ 6 J
    if (energiaCore > 6.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A energia no core não pode exceder 6 J.'),
        ),
      );
      return;
    }

    // Validação: energia total ≤ 36 J
    if (energiaTotal > 36.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A energia total não pode exceder 36 J.'),
        ),
      );
      return;
    }

    // Guardar alterações
    widget.tratamento.nome = nomeController.text;
    widget.tratamento.coordenadasPorDivisao = coordenadasPorDivisao;
    widget.tratamento.temposPorFase = novosTempos;
    widget.tratamento.tempo = tempoTotal.toString();
    widget.tratamento.energiaTotal = energiaTotal;
    widget.tratamento.ledsCore = widget.ledsCore;

    await widget.tratamento.save();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomePage()),
          (Route<dynamic> route) => false,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tratamento atualizado com sucesso')),
    );
  }


  Widget buildMatrizSelecionavel() {
    final cs = Theme.of(context).colorScheme;
    final faseIndex =
    currentDivisao.clamp(0, coordenadasPorDivisao.length - 1);

    return Column(
      children: List.generate(4, (linha) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (coluna) {
            String pos = '${linha + 1}${coluna + 1}';
            bool selecionado =
            coordenadasPorDivisao[faseIndex].contains(pos);
            String? wavelength = ledWavelengthByPos[pos];

            return GestureDetector(
              onTap: () => toggleCoordenada(linha, coluna),
              child: Container(
                margin: const EdgeInsets.all(4),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selecionado ? cs.primaryContainer : Colors.grey[200],
                  border: Border.all(
                    color: widget.ledsCore.contains(pos)
                        ? Colors.redAccent
                        : (selecionado ? cs.primary : Colors.black45),
                    width: widget.ledsCore.contains(pos)
                        ? 2.5
                        : (selecionado ? 2 : 1),
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    wavelength ?? '',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selecionado
                          ? cs.onPrimaryContainer
                          : Colors.black87,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalDivisoes = coordenadasPorDivisao.length;

    return Scaffold(
      appBar: const LedCareAppBar(),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ===== NOME DO PACIENTE =====
            Text(
              'Nome do Paciente',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black.withOpacity(0.80),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: nomeController,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black.withOpacity(0.75),
              ),
              decoration: _decorationCampoTexto(context),
            ),

            const SizedBox(height: 24),

            // ===== TEMPO (CAIXA QUADRADA) =====
            Text(
              'Tempo da ${_ordinalDivisao(currentDivisao)} divisão',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black.withOpacity(0.80),
              ),
            ),
            const SizedBox(height: 8),

            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.black.withOpacity(0.15),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: TextField(
                    controller: temposControllers[currentDivisao],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black.withOpacity(0.75),
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (_) => _recalcularEnergiaAtualETotal(),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ===== PARTE SCROLLÁVEL: DIVISÃO, MATRIZ, CÍRCULOS =====
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    buildMatrizSelecionavel(),
                    const SizedBox(height: 16),

                    BarraSegmentadaEtapas(
                      total: totalDivisoes,
                      atual: currentDivisao,
                    ),

                    const SizedBox(height: 20),

                    // ===== CÍRCULOS DE ENERGIA =====
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            CircularEnergyIndicator(
                              valor: energiaCore,
                              max: 6.0,
                              cor: corEnergiaCoreCircular(energiaCore),
                              tamanho: 85,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Core",
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            CircularEnergyIndicator(
                              valor: energiaRestante,
                              max: 30.0,
                              cor:
                              corEnergiaMatrizCircular(energiaRestante),
                              tamanho: 85,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Resto da Matriz",
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            CircularEnergyIndicator(
                              valor: energiaTotal,
                              max: 34.0,
                              cor: corEnergiaTotalCircular(energiaTotal),
                              tamanho: 85,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Energia Total",
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // ===== NAVEGAÇÃO / GUARDAR =====
            Row(
              children: [
                if (currentDivisao > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => currentDivisao--);
                        _recalcularEnergiaAtualETotal();
                      },
                      child: const Text('Anterior'),
                    ),
                  ),
                if (currentDivisao > 0) const SizedBox(width: 10),
                if (currentDivisao < totalDivisoes - 1)
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () {
                        setState(() => currentDivisao++);
                        _recalcularEnergiaAtualETotal();
                      },
                      child: const Text('Seguinte'),
                    ),
                  ),
                if (currentDivisao == totalDivisoes - 1)
                  Expanded(
                    child: FilledButton(
                      onPressed: guardarAlteracoes,
                      child: const Text('Guardar Alterações'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class ListaTratamentosPage extends StatelessWidget {
  static const String esp32IpAddress = "172.20.10.2";

  const ListaTratamentosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final box = Hive.box<Tratamento>('tratamentos');

    return Scaffold(
      appBar: LedCareAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever),
            onPressed: () async {
              await box.clear();
            },
            tooltip: 'Apagar todos',
          ),
        ],
      ),

      body: ValueListenableBuilder(
        valueListenable: box.listenable(),
        builder: (context, Box<Tratamento> box, _) {
          if (box.isEmpty) {
            return const Center(child: Text('Nenhum tratamento guardado.'));
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Text(
                  "Lista de Tratamentos",
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),

                Row(
                  children: [
                    const Icon(Icons.list_alt, size: 18, color: Colors.black54),
                    const SizedBox(width: 6),
                    Text(
                      "Consulte os tratamentos configurados",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                /// LISTA
                Expanded(
                  child: ListView.builder(
                    itemCount: box.length,
                    itemBuilder: (context, index) {
                      final tratamento = box.getAt(index)!;

                      final redShades = <Color>[
                        Theme.of(context).colorScheme.primary.withOpacity(0.35),
                        Theme.of(context).colorScheme.primary.withOpacity(0.55),
                        Theme.of(context).colorScheme.primary.withOpacity(0.75),
                        Theme.of(context).colorScheme.primary.withOpacity(0.95),
                      ];

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                settings: const RouteSettings(name: "/detalheTratamento"),
                                builder: (_) => TratamentoDetalhePage(
                                  tratamento: tratamento,
                                  esp32IpAddress: ListaTratamentosPage.esp32IpAddress,
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [

                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        capitalize(tratamento.nome),
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 18,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),

                                    const SizedBox(width: 12),

                                    /// T TOTAL (badge)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.timer_outlined,
                                            size: 14,
                                            color: Color(0xFFFF3B30),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            formatarTempo(int.tryParse(tratamento.tempo) ?? 0),
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(width: 8),

                                    /// Ecore (badge)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.bolt,
                                            size: 14,
                                            color: Color(0xFFFF3B30),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            "${(tratamento.energiaCore != 0.0 ? tratamento.energiaCore : tratamento.energiaTotal).toStringAsFixed(2)}J",
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 10),

                                /// BARRAS
                                if (tratamento.temposPorFase.isNotEmpty)
                                  Row(
                                    children: [
                                      for (int i = 0; i < tratamento.temposPorFase.length; i++)
                                        Expanded(
                                          flex: tratamento.temposPorFase[i] > 0
                                              ? tratamento.temposPorFase[i]
                                              : 1,
                                          child: Container(
                                            height: 10,
                                            margin: const EdgeInsets.only(right: 4),
                                            decoration: BoxDecoration(
                                              color: redShades[i % redShades.length],
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),

                                const SizedBox(height: 6),

                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Icon(
                                    Icons.chevron_right,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );

        },
      ),
    );
  }
}




class TratamentoDetalhePage extends StatelessWidget {
  final Tratamento tratamento;
  final String esp32IpAddress;

  const TratamentoDetalhePage({
    super.key,
    required this.tratamento,
    required this.esp32IpAddress,
  });

  int get numeroDivisoes => tratamento.coordenadasPorDivisao.length;

  double get _energiaCore {
    if (tratamento.energiaCore != 0.0) return tratamento.energiaCore;
    return tratamento.energiaTotal;
  }

  double get _energiaTotal => tratamento.energiaTotal;

  double get _energiaRestante {
    final restante = _energiaTotal - _energiaCore;
    return restante < 0 ? 0 : restante;
  }

  // Mesma lógica de cores dos outros ecrãs
  Color _corEnergiaCoreCircular(double energia) {
    if (energia <= 4.0) return Colors.redAccent;

    if (energia <= 5.0) {
      final t = (energia - 4.0) / 1.0; // 0..1
      return Color.lerp(Colors.redAccent, Colors.orangeAccent, t)!;
    }

    if (energia <= 6.0) {
      final t = (energia - 5.0) / 1.0; // 0..1
      return Color.lerp(Colors.orangeAccent, Colors.green, t)!;
    }

    return Colors.green;
  }


  Color _corEnergiaMatrizCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 15.0) {
      double t = energia / 15.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 30.0) {
      double t = (energia - 15.0) / 15.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }

  Color _corEnergiaTotalCircular(double energia) {
    if (energia <= 0.0) return Colors.white;

    if (energia <= 17.0) {
      double t = energia / 17.0;
      return Color.lerp(Colors.white, Colors.green, t)!;
    }

    if (energia <= 34.0) {
      double t = (energia - 17.0) / 17.0;
      return Color.lerp(Colors.green, Colors.redAccent, t)!;
    }

    return Colors.redAccent;
  }

  Future<void> _iniciarTratamento(BuildContext context) async {
    try {
      // Montar string com coordenadas (LEDs por divisão)
      String coordenadasStr = tratamento.coordenadasPorDivisao
          .map((fase) => fase.join(","))
          .join("|");

      // Montar parte dos tempos por fase
      String temposStr = tratamento.temposPorFase.join(",");

      // Montar string final
      String mensagem = "$coordenadasStr|$temposStr";
      print("🔹 String enviada para ESP32: $mensagem");

      // Envia tratamento para o ESP32 via HTTP POST
      final url = Uri.parse("http://$esp32IpAddress/start");
      final response = await http.post(
        url,
        body: mensagem,
        headers: {'Content-Type': 'text/plain'},
      );

      if (response.statusCode != 200) {
        throw Exception("Falha ao enviar comando para ESP32: ${response.body}");
      }

      // Calcular total de tempo somando todas as fases
      final totalSegundos = tratamento.temposPorFase.fold(0, (a, b) => a + b);

      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExecucaoPage(
            totalSegundos: totalSegundos,
            numeroDivisoes: numeroDivisoes,
            nomeTratamento: tratamento.nome,
            esp32IpAddress: esp32IpAddress,
            coordenadasPorDivisao: tratamento.coordenadasPorDivisao,
            temposPorFase: tratamento.temposPorFase,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro na ligação: $e')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final redShades = <Color>[
      cs.primary.withOpacity(0.35),
      cs.primary.withOpacity(0.55),
      cs.primary.withOpacity(0.75),
      cs.primary.withOpacity(0.95),
    ];

    final totalSegundos = int.tryParse(tratamento.tempo) ?? 0;

    // 🔢 Valores de energia já calculados
    final energiaCoreVal = _energiaCore;
    final energiaTotalVal = _energiaTotal;
    final energiaRestanteVal = _energiaRestante;

    return Scaffold(
      appBar: LedCareAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar',
            onPressed: () async {
              final novoCore = await Navigator.push<List<String>>(
                context,
                MaterialPageRoute(
                  builder: (_) => SelecionarCorePage(
                    nomeController: TextEditingController(text: tratamento.nome),
                    tempoTotal: (int.tryParse(tratamento.tempo) ?? 0).toDouble(),
                    divs: tratamento.temposPorFase.length,
                    temposControllers: tratamento.temposPorFase.map((t) => TextEditingController(text: t.toString())).toList(),
                    ledsSelecionadosIniciais: tratamento.ledsCore,
                  ),
                ),
              );

              if (novoCore != null && novoCore.length == 4) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditarTratamentoPage(
                      tratamento: tratamento,
                      ledsCore: novoCore,
                    ),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditarTratamentoPage(
                      tratamento: tratamento,
                      ledsCore: tratamento.ledsCore,
                    ),
                  ),
                );
              }
            },
          ),
          IconButton(
            onPressed: () async {
              await tratamento.delete();
              if (!context.mounted) return;
              Navigator.pop(context);
            },
            icon: const Icon(Icons.delete),
            tooltip: 'Apagar',
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: FilledButton.icon(
            onPressed: () => _iniciarTratamento(context),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Iniciar'),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              capitalize(tratamento.nome),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Divisão Temporal',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 14),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          for (int i = 0; i < tratamento.temposPorFase.length; i++)
                            Expanded(
                              flex: tratamento.temposPorFase[i] > 0 ? tratamento.temposPorFase[i] : 1,
                              child: Container(
                                height: 12,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: redShades[i % redShades.length],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          for (int i = 0; i < tratamento.temposPorFase.length; i++)
                            Expanded(
                              flex: tratamento.temposPorFase[i] > 0 ? tratamento.temposPorFase[i] : 1,
                              child: Center(
                                child: Text(
                                  '${tratamento.temposPorFase[i]} s',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 4),

            Center(
              child: Text(
                "───────────────────",
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.black.withOpacity(0.35),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(height: 2),

            Center(
              child: Text(
                "${tratamento.temposPorFase.fold(0, (a, b) => a + b)} s",
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ),

            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),

            Text(
              'Sequência de Matrizes',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 18),

            SizedBox(
              height: 180,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(numeroDivisoes, (i) {
                    final leds = tratamento.coordenadasPorDivisao[i];
                    final tempo = (i < tratamento.temposPorFase.length)
                        ? tratamento.temposPorFase[i]
                        : 0;

                    return Container(
                      width: 150,
                      margin: EdgeInsets.only(
                        right: i == numeroDivisoes - 1 ? 0 : 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 👉 Matriz
                          MiniMatriz(
                            ledsAtivos: leds,
                            ledsCore: tratamento.ledsCore,
                          ),
                          const SizedBox(height: 8),
                          // 👉 "x segundos" por baixo
                          Text(
                            '${i + 1}ª',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),

            const SizedBox(height: 6),
            Divider(thickness: 1, height: 16),
            const SizedBox(height: 6),

            Text(
              'Valores de Energia',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),


            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaCoreVal,
                      max: 6.0,
                      cor: _corEnergiaCoreCircular(energiaCoreVal),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Core",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaRestanteVal,
                      max: 30.0,
                      cor: _corEnergiaMatrizCircular(energiaRestanteVal),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Resto da Matriz",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                Column(
                  children: [
                    CircularEnergyIndicator(
                      valor: energiaTotalVal,
                      max: 34.0,
                      cor: _corEnergiaTotalCircular(energiaTotalVal),
                      tamanho: 85,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Energia Total",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }


}



class SegmentedPreviewBar extends StatelessWidget {
  final int segments;
  final double height;
  const SegmentedPreviewBar({super.key, required this.segments, this.height = 18});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (segments <= 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        final segW = totalW / segments;

        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              ...List.generate(segments - 1, (i) {
                final left = segW * (i + 1);
                return Positioned(
                  left: left - 0.75,
                  top: 3,
                  bottom: 3,
                  child: _DashedLineVertical(
                    color: cs.onSecondaryContainer.withOpacity(0.55),
                    dash: 4,
                    gap: 4,
                    width: 1.5,
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _DashedLineVertical extends StatelessWidget {
  final Color color;
  final double dash;
  final double gap;
  final double width;
  const _DashedLineVertical({
    required this.color,
    this.dash = 4,
    this.gap = 4,
    this.width = 1.5,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        final count = (h / (dash + gap)).floor().clamp(1, 1000);
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
                (_) => SizedBox(
              width: width,
              height: dash,
              child: DecoratedBox(decoration: BoxDecoration(color: color)),
            ),
          ),
        );
      },
    );
  }
}

class BarraSegmentadaEtapas extends StatelessWidget {
  final int total;
  final int atual;

  const BarraSegmentadaEtapas({
    super.key,
    required this.total,
    required this.atual,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(total, (i) {
        final bool ativo = (i == atual);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: 50,
          height: 10,
          decoration: BoxDecoration(
            color: ativo
                ? Colors.grey.shade600
                : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(6),
          ),
        );
      }),
    );
  }
}


class MiniMatriz extends StatelessWidget {
  final List<String> ledsAtivos;
  final List<String> ledsCore;
  final int linhas;
  final int colunas;

  const MiniMatriz({
    super.key,
    required this.ledsAtivos,
    required this.ledsCore,
    this.linhas = 4,
    this.colunas = 5,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      width: colunas * 24,
      height: linhas * 24,
      child: CustomPaint(
        painter: CorePainterMini(ledsCore),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(linhas, (r) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(colunas, (c) {
                  String pos = '${r + 1}${c + 1}';
                  bool ativo = ledsAtivos.contains(pos);

                  return Container(
                    margin: const EdgeInsets.all(2),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: ativo ? cs.primaryContainer : Colors.grey.shade200,
                      border: Border.all(
                        color: ativo ? cs.primary : Colors.grey.shade400,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              );
            }),
          ),
        ),
      ),
    );
  }


}



class ExecucaoPage extends StatefulWidget {
  final int totalSegundos;
  final int numeroDivisoes;
  final String nomeTratamento;
  final String esp32IpAddress;
  final List<List<String>> coordenadasPorDivisao;
  final List<int> temposPorFase;

  const ExecucaoPage({
    super.key,
    required this.totalSegundos,
    required this.numeroDivisoes,
    required this.nomeTratamento,
    required this.esp32IpAddress,
    required this.coordenadasPorDivisao,
    required this.temposPorFase,
  });

  @override
  State<ExecucaoPage> createState() => _ExecucaoPageState();
}

class _ExecucaoPageState extends State<ExecucaoPage>
    with SingleTickerProviderStateMixin {
  late int _restantes;
  Timer? _timer;
  bool _interrompido = false;
  bool _concluido = false;
  WebSocketChannel? _channel;
  StreamSubscription? _socketSubscription;
  String _temperatura = "--°C";
  int _faseAtiva = 0; //


  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _restantes = widget.totalSegundos;
    _fadeController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _iniciarTimer();
    _conectarWebSocket();
  }

  void _iniciarTimer() {
    if (widget.temposPorFase.isEmpty) return;

    int faseAtual = 0;
    int segundosRestantes = widget.temposPorFase[faseAtual];

    // Define a primeira fase imediatamente antes de começar o timer
    setState(() {
      _faseAtiva = faseAtual + 1;
      _restantes = widget.temposPorFase.fold(0, (a, b) => a + b);
    });

    // Mostra já o contador inicial da 1ª etapa
    _fadeController.forward(from: 0);
    setState(() {});

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;

      setState(() {
        segundosRestantes--;
        _restantes--;

        if (segundosRestantes <= 0) {
          faseAtual++;

          if (faseAtual >= widget.temposPorFase.length) {
            _concluido = true;
            t.cancel();
            HapticFeedback.mediumImpact();
            _registarNoHistorico();
            _mostrarPopupConclusao();
            return;
          }

          segundosRestantes = widget.temposPorFase[faseAtual];
          _faseAtiva = faseAtual + 1;

          _fadeController.forward(from: 0);
        }
      });
    });
  }



  void _registarNoHistorico() async {
    final box = Hive.box<HistoricoItem>('historico');
    await box.add(
      HistoricoItem(
        nomeTratamento: widget.nomeTratamento,
        dataHora: DateTime.now(),
      ),
    );
  }

  void _conectarWebSocket() {
    try {
      final wsUrl = Uri.parse('ws://${widget.esp32IpAddress}:81');
      _channel = WebSocketChannel.connect(wsUrl);
      _socketSubscription = _channel!.stream.listen((message) {
        if (!mounted) return;
        setState(() {
          if (message == "OVERHEAT" || message == "STOPPED") {
            _interromperTratamento(local: true);
          } else if (message == "FINISH") {
            _concluido = true;
            _registarNoHistorico(); //
            _mostrarPopupConclusao();
          } else {
            if (message.startsWith("TEMP:")) {
              final tempStr = message.substring(5);
              final temp = double.tryParse(tempStr);
              if (temp != null) {
                setState(() {
                  _temperatura = "${temp.toStringAsFixed(1)}°C";
                });
              }
            } else if (message == "OVERHEAT" || message == "STOPPED") {
              _interromperTratamento(local: true);
            } else if (message == "FINISH") {
              _concluido = true;
              _registarNoHistorico();
              _mostrarPopupConclusao();
            }

          }
        });
      });
    } catch (e) {
      debugPrint("Erro WebSocket: $e");
      setState(() => _temperatura = "--°C");
    }
  }

  void _interromperTratamento({bool local = false}) async {
    if (_interrompido) return;
    setState(() {
      _interrompido = true;
      _restantes = 0;
      _timer?.cancel();
    });
    try {
      if (!local) {
        await http.post(Uri.parse("http://${widget.esp32IpAddress}/stop"));
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tratamento interrompido')),
    );
    Navigator.pop(context);
  }


  void _mostrarPopupConclusao() {
    if (!mounted) return;

    showGeneralDialog(
      context: context,
      barrierDismissible: false, // não deixa fechar ao clicar fora
      barrierLabel: "Popup",
      barrierColor: Colors.black54, // fundo escurecido
      transitionDuration: const Duration(milliseconds: 300), // duração da animação
      pageBuilder: (context, animation, secondaryAnimation) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: FadeTransition(
                opacity: animation,
                child: AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  content: const Text(
                    "Tratamento concluído",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  actionsAlignment: MainAxisAlignment.center,
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop(); // fecha o popup
                        Navigator.of(context).popUntil(
                              (route) => route.settings.name == "/detalheTratamento",
                        );
                      },
                      child: const Text(
                        "OK",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOut,
          ),
          child: child,
        );
      },
    );
  }


  @override
  void dispose() {
    _timer?.cancel();
    _socketSubscription?.cancel();
    _channel?.sink.close();
    _fadeController.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  int get _faseAtual => _faseAtiva;

  int get _segundosRestantesDaFase {
    if (_faseAtiva <= 0 || _faseAtiva > widget.temposPorFase.length) return 0;

    // tempo total da fase atual
    final tempoFase = widget.temposPorFase[_faseAtiva - 1];

    // tempo total das fases seguintes
    final fasesRestantes = widget.temposPorFase.skip(_faseAtiva).fold(0, (a, b) => a + b);

    // tempo restante total - tempo das fases seguintes = tempo restante desta fase
    final restanteFase = _restantes - fasesRestantes;

    return restanteFase.clamp(0, tempoFase);
  }



  String _etapaLabel(int n) {
    if (n == 1) return "1ª Etapa";
    if (n == 2) return "2ª Etapa";
    if (n == 3) return "3ª Etapa";
    return "${n}ª Etapa";
  }

  Widget _buildMatriz() {
    final cs = Theme.of(context).colorScheme;
    final faseAtual = _faseAtual;
    final ledsAtivos = widget.coordenadasPorDivisao[faseAtual - 1];

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (linha) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (coluna) {
            String pos = '${linha + 1}${coluna + 1}';
            bool ativo = ledsAtivos.contains(pos) && !_interrompido && !_concluido;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.all(5),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: ativo
                    ? cs.primary.withOpacity(0.8)
                    : Colors.grey.shade300.withOpacity(0.25),
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(10),
              ),
            );
          }),
        );
      }),
    );
  }

  Widget _buildEtapas() {
    final cs = Theme.of(context).colorScheme;
    final faseAtual = _faseAtual;

    return Column(
      children: [
        // Barras de progresso
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.numeroDivisoes, (i) {
            bool ativo = (i + 1) <= faseAtual && !_interrompido && !_concluido;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              width: 60,
              height: 8,
              decoration: BoxDecoration(
                color: ativo ? cs.primary : Colors.grey.shade400,
                borderRadius: BorderRadius.circular(6),
              ),
            );
          }),
        ),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.numeroDivisoes, (i) {
            final bool atual = (i + 1) == faseAtual && !_interrompido && !_concluido;
            final texto = atual ? _segundosRestantesDaFase.toString() : '';
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              width: 60,
              alignment: Alignment.topCenter,
              child: FadeTransition(
                opacity: atual ? _fadeAnimation : const AlwaysStoppedAnimation(0),
                child: Text(
                  texto,
                  style: TextStyle(
                    color: atual ? cs.primary : Colors.grey,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final faseLabel = _etapaLabel(_faseAtual);

    return Scaffold(
      appBar: const LedCareAppBar(),

      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Cabeçalho
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  /// TÍTULO
                  Text(
                    "Em execução...",
                    style: GoogleFonts.poppins(
                      fontSize: 26,            // mesmo tamanho dos outros títulos
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 6),

                  /// SUBTÍTULO
                  Row(
                    children: [
                      const Icon(
                        Icons.monitor_heart_rounded,
                        size: 18,
                        color: Colors.black54,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          "Monitorize o tratamento em tempo real",
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

            ),

            const SizedBox(height: 24),

            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  faseLabel,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface.withOpacity(0.75),
                  ),
                ),
              ),
            ),

            // Matriz
            _buildMatriz(),

            const SizedBox(height: 20),

            // Traços e contador
            _buildEtapas(),

            const SizedBox(height: 80),

            // Botão STOP
            Center(
              child: FloatingActionButton(
                heroTag: "stopButton",
                backgroundColor: Colors.red.shade700,
                elevation: 4,
                onPressed: _interromperTratamento,
                child: const Icon(Icons.stop, color: Colors.white, size: 34),
              ),
            ),

            const SizedBox(height: 60),

            // Temperatura
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  _temperatura,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: cs.onSecondaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }




}

class FocoTerapPage extends StatelessWidget {
  const FocoTerapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LedCareAppBar(),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),

            Text(
              "Pretende ajustar manualmente o foco terapêutico da matriz?",
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 10),

            RichText(
              text: TextSpan(
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Colors.black.withOpacity(0.65),
                  height: 1.35,
                ),
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(
                        Icons.info_outline,
                        size: 16,
                        color: Colors.black.withOpacity(0.65),
                      ),
                    ),
                  ),
                  const TextSpan(
                    text:
                    "Por defeito, o protótipo utiliza uma configuração recomendada do foco terapêutico, definida com base na anatomia da patologia.",
                  ),
                ],
              ),
            ),


            const SizedBox(height: 100),

            // NÃO (recomendado) — vermelho
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Não, manter a recomendação"),
              ),
            ),

            const SizedBox(height: 12),

            // SIM — secundário
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Sim, ajustar manualmente"),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}



class HistoricoPage extends StatelessWidget {
  const HistoricoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final box = Hive.box<HistoricoItem>('historico');

    return Scaffold(
      appBar: LedCareAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever),
            tooltip: 'Apagar histórico',
            onPressed: () async {
              final confirmar = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Confirmar'),
                  content: const Text('Queres apagar todo o histórico?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Apagar'),
                    ),
                  ],
                ),
              );

              if (confirmar == true) {
                await box.clear();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Histórico apagado com sucesso.')),
                );
              }
            },
          ),
        ],
      ),

      body: ValueListenableBuilder(
        valueListenable: box.listenable(),
        builder: (context, Box<HistoricoItem> box, _) {
          if (box.isEmpty) {
            return const Center(
              child: Text(
                'Nenhum tratamento realizado ainda.',
                style: TextStyle(fontSize: 16),
              ),
            );
          }

          final historico = box.values.toList().reversed.toList();

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ======= TÍTULO =======
                Text(
                  "Histórico",
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),

                // ======= SUBTÍTULO COM ÍCONE =======
                Row(
                  children: [
                    const Icon(Icons.history, size: 18, color: Colors.black54),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        "Consulte o histórico dos tratamentos efetuados",
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ======= LISTA DE TRATAMENTOS =======
                Expanded(
                  child: ListView.separated(
                    itemCount: historico.length,
                    separatorBuilder: (_, __) => const Divider(height: 0),
                    itemBuilder: (_, i) {
                      final item = historico[i];
                      final dataFormatada =
                          "${item.dataHora.day.toString().padLeft(2, '0')}/"
                          "${item.dataHora.month.toString().padLeft(2, '0')}/"
                          "${item.dataHora.year}  "
                          "${item.dataHora.hour.toString().padLeft(2, '0')}:"
                          "${item.dataHora.minute.toString().padLeft(2, '0')}";

                      // Capitaliza primeira letra
                      String nomeCapitalizado = item.nomeTratamento[0].toUpperCase() + item.nomeTratamento.substring(1);

                      return ListTile(
                        leading: const Icon(
                          Icons.history,
                          color: Color(0xFFA31B14),
                        ),
                        title: Text(
                          nomeCapitalizado,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        subtitle: Text(
                          dataFormatada,
                          style: TextStyle(
                            color: Colors.black.withOpacity(0.6),
                            fontSize: 13,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}