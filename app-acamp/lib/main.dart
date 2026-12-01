import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'casal.dart';
import 'componentes/janela_casal.dart';
import 'rotas.dart';
import 'sessao.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Datas em português ("12 de dezembro").
  await initializeDateFormatting('pt_BR');
  Intl.defaultLocale = 'pt_BR';

  final sessao = Sessao();
  final casal = CasalControle();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sessao),
        ChangeNotifierProvider.value(value: casal),
      ],
      child: AppAcamp(sessao: sessao, casal: casal),
    ),
  );
  // Confere o login guardado no aparelho enquanto mostra a abertura.
  sessao.iniciar();
}

class AppAcamp extends StatefulWidget {
  const AppAcamp({super.key, required this.sessao, required this.casal});

  final Sessao sessao;
  final CasalControle casal;

  @override
  State<AppAcamp> createState() => _AppAcampState();
}

class _AppAcampState extends State<AppAcamp> with WidgetsBindingObserver {
  late final GoRouter _rotas = criarRotas(widget.sessao);

  /// De quem são as pendências do casal carregadas.
  int? _casalDe;

  @override
  void initState() {
    super.initState();
    widget.sessao.addListener(_sessaoMudou);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    widget.sessao.removeListener(_sessaoMudou);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Entrou: busca as pendências do casal. Saiu: esquece.
  void _sessaoMudou() {
    final id = widget.sessao.usuario?.id;
    if (id == _casalDe) return;
    _casalDe = id;
    if (id == null) {
      widget.casal.limpar();
    } else {
      widget.casal.carregar();
    }
  }

  /// Voltou para o app (o cônjuge pode ter se inscrito enquanto isso).
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed && widget.sessao.logado) {
      widget.casal.carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final carregando = context.select<Sessao, bool>((s) => s.carregando);
    if (carregando) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: criarTema(),
        home: const _Abertura(),
      );
    }
    return MaterialApp.router(
      title: 'São Miguel Arcanjo',
      debugShowCheckedModeBanner: false,
      theme: criarTema(),
      routerConfig: _rotas,
      // A janela do casal fica por cima de todas as telas (com o próprio
      // Overlay, para os campos de texto funcionarem).
      builder: (context, tela) => Stack(
        children: [
          tela!,
          Overlay(
            initialEntries: [
              OverlayEntry(builder: (context) => const JanelaCasal()),
            ],
          ),
        ],
      ),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

/// Tela azul com o logo enquanto o app confere o login guardado. Continua a
/// abertura nativa (flutter_native_splash.yaml): mesma cor e o logo no mesmo
/// lugar e tamanho, para a troca não aparecer.
class _Abertura extends StatelessWidget {
  const _Abertura();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.azul,
      body: Stack(
        alignment: Alignment.center,
        children: [
          // A abertura do Android 12+ mostra frente.png a 288dp, com o logo a 2/3.
          Image.asset('assets/imagens/logo-asas.png', width: 192),
          const Align(
            alignment: Alignment(0, 0.35),
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Cores.ouroClaro,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
