import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../componentes/botoes.dart';
import '../componentes/cartao_atividade.dart';
import '../componentes/estados.dart';
import '../modelos/atividade.dart';
import '../modelos/inscricao.dart';
import '../regras/inicio.dart';
import '../regras/minhas_inscricoes.dart';
import '../regras/navegacao.dart';
import '../servicos/atividade_servico.dart';
import '../servicos/inscricao_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Lista de acampamentos e eventos (aberta a visitantes).
class InicioTela extends StatefulWidget {
  const InicioTela({super.key});

  @override
  State<InicioTela> createState() => _InicioTelaState();
}

class _InicioTelaState extends State<InicioTela> {
  List<Atividade>? _atividades;
  String? _erro;
  FiltroInicio _filtro = FiltroInicio.todos;

  /// O selo e a frase "Acontece…" mudam com a hora: atualiza a cada minuto.
  DateTime _agora = DateTime.now();
  Timer? _relogio;

  /// As inscrições da pessoa, pelo id da atividade (o aviso de cada cartão).
  Map<int, MinhaInscricao> _minhas = {};

  /// De quem são as inscrições carregadas (muda ao entrar/sair).
  int? _minhasDe;

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => _agora = DateTime.now()),
    );
    // Inscreveu-se em outra tela: o cartão passa a mostrar a situação.
    InscricaoServico.mudou.addListener(_carregarMinhas);
  }

  @override
  void dispose() {
    _relogio?.cancel();
    InscricaoServico.mudou.removeListener(_carregarMinhas);
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final lista = await AtividadeServico.listar();
      if (!mounted) return;
      setState(() {
        _atividades = lista;
        _erro = null;
        _agora = DateTime.now();
      });
      await _carregarMinhas();
    } on ErroAoCarregar catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    }
  }

  Future<void> _carregarMinhas() async {
    if (!mounted || !context.read<Sessao>().logado) return;
    try {
      final lista = await InscricaoServico.minhas();
      if (!mounted) return;
      setState(() {
        _minhas = {
          for (final i in lista)
            if (i.atividadeId != null) i.atividadeId!: i,
        };
      });
    } on ErroAoCarregar {
      // Os cartões ficam sem o aviso; puxar para baixo tenta de novo.
    }
  }

  /// Entrou ou saiu da conta: os avisos dos cartões são de outra pessoa.
  void _conferirPessoa(int? id) {
    if (id == _minhasDe) return;
    _minhasDe = id;
    _minhas = {};
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _carregarMinhas());
    }
  }

  void _inscrever(Atividade a) {
    final destino = telaDaAtividade(a.id, inscrever: true);
    if (context.read<Sessao>().logado) {
      context.go(destino);
    } else {
      context.push(comVoltar(telaEntrar, destino));
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<Sessao>().usuario;
    _conferirPessoa(usuario?.id);
    final logado = usuario != null;
    final ativas = atividadesDoInicio(_atividades ?? [], _agora);
    final visiveis = doFiltro(_filtro, ativas);

    return RefreshIndicator(
      color: Cores.azul,
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const _TopoVitral(),
          const SizedBox(height: 14),
          _Filtros(
            atual: _filtro,
            contar: (f) => doFiltro(f, ativas).length,
            aoEscolher: (f) => setState(() => _filtro = f),
          ),
          if (!logado) ...[
            const SizedBox(height: 14),
            _AvisoVisitante(aoEntrar: () => context.push(telaEntrar)),
          ],
          const SizedBox(height: 16),
          if (_atividades == null && _erro == null)
            const Carregando('Buscando atividades...')
          else if (_atividades == null)
            Aviso(
              titulo: 'Não foi possível carregar',
              texto: _erro!,
              botao: 'Tentar de novo',
              aoTocar: () {
                setState(() => _erro = null);
                _carregar();
              },
            )
          else if (visiveis.isEmpty)
            const Aviso(
              titulo: 'Nenhuma atividade encontrada.',
              texto: 'Tente outro filtro ou volte em breve.',
            )
          else
            for (final a in visiveis)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: CartaoAtividade(
                  atividade: a,
                  agora: _agora,
                  aoAbrir: () => context.go(telaDaAtividade(a.id)),
                  aoInscrever: () => _inscrever(a),
                  aviso: _minhas[a.id] == null
                      ? null
                      : avisoDoCartao(_minhas[a.id]!),
                ),
              ),
        ],
      ),
    );
  }
}

/// Topo em vitral: "Acampamentos e Eventos".
class _TopoVitral extends StatelessWidget {
  const _TopoVitral();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22397A), Cores.azul, Cores.azulNoite],
          stops: [0, 0.45, 1],
        ),
        border: Border.all(color: const Color(0xBFB69E55)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(width: 18, height: 1, color: Cores.ouroClaro),
                    const SizedBox(width: 8),
                    const Text(
                      'PRIMAVERA DO LESTE · MT',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE2CE8A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Acampamentos e Eventos',
                  style: estiloTitulo(30, cor: Cores.pergaminho),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Confira os próximos eventos da comunidade.',
                  style: TextStyle(fontSize: 15.5, color: Color(0xE6FFFDF8)),
                ),
              ],
            ),
          ),
          Image.asset('assets/imagens/logo-asas.png', width: 84),
        ],
      ),
    );
  }
}

class _Filtros extends StatelessWidget {
  const _Filtros({
    required this.atual,
    required this.contar,
    required this.aoEscolher,
  });

  final FiltroInicio atual;
  final int Function(FiltroInicio) contar;
  final ValueChanged<FiltroInicio> aoEscolher;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in FiltroInicio.values) ...[
            if (f != FiltroInicio.values.first) const SizedBox(width: 8),
            _Filtro(
              rotulo: nomeDoFiltro[f]!,
              quantos: contar(f),
              ativo: f == atual,
              aoTocar: () => aoEscolher(f),
            ),
          ],
        ],
      ),
    );
  }
}

class _Filtro extends StatelessWidget {
  const _Filtro({
    required this.rotulo,
    required this.quantos,
    required this.ativo,
    required this.aoTocar,
  });

  final String rotulo;
  final int quantos;
  final bool ativo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: ativo,
      button: true,
      child: Material(
        color: ativo ? Cores.azul : Cores.pergaminho,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: ativo ? Cores.azul : Cores.borda),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 8, 8),
            child: Row(
              children: [
                Text(
                  rotulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ativo ? Colors.white : Cores.azul,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: ativo ? const Color(0x33FFFFFF) : Cores.douradoSuave,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$quantos',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ativo ? Colors.white : Cores.ouroTexto,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Quer participar?" — só para o visitante.
class _AvisoVisitante extends StatelessWidget {
  const _AvisoVisitante({required this.aoEntrar});

  final VoidCallback aoEntrar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Cores.douradoSuave,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2CE8A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Quer participar?',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Cores.azul,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Para se inscrever em um acampamento ou evento, entre na sua conta ou crie uma.',
            style: TextStyle(fontSize: 15.5, height: 1.35, color: Cores.tinta3),
          ),
          const SizedBox(height: 12),
          BotaoPrincipal(texto: 'Entrar ou criar conta', aoTocar: aoEntrar),
        ],
      ),
    );
  }
}
