import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../componentes/botoes.dart';
import '../componentes/cartao_atividade.dart';
import '../componentes/estados.dart';
import '../componentes/imagem_em_arco.dart';
import '../componentes/janela_inscricao.dart';
import '../componentes/selos.dart';
import '../componentes/tons.dart';
import '../config.dart';
import '../modelos/atividade.dart';
import '../modelos/inscricao.dart';
import '../regras/bloco_inscricao.dart';
import '../regras/datas.dart';
import '../regras/detalhes_atividade.dart';
import '../regras/faixa_etaria.dart';
import '../regras/fase_atividade.dart';
import '../regras/navegacao.dart';
import '../servicos/atividade_servico.dart';
import '../servicos/inscricao_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Detalhes de um acampamento ou evento ("Ver detalhes" no Início). Pública:
/// o visitante vê tudo e só entra na conta na hora de se inscrever.
///
/// Ordem: topo em vitral, "Sua inscrição", sobre, cronograma, valores e
/// documentos.
class AtividadeTela extends StatefulWidget {
  const AtividadeTela({super.key, required this.id, this.inscrever = false});

  final int id;

  /// Veio do "Inscrever-se" (a escolha de como participar abre sozinha).
  final bool inscrever;

  @override
  State<AtividadeTela> createState() => _AtividadeTelaState();
}

class _AtividadeTelaState extends State<AtividadeTela> {
  Atividade? _atividade;
  String? _erro;
  DateTime _hoje = DateTime.now();
  Timer? _relogio;

  /// A inscrição da pessoa nesta atividade (null = não se inscreveu).
  MinhaInscricao? _inscricao;
  Map<Trilha, Elegibilidade>? _elegibilidade;

  /// Logado: ainda buscando a inscrição e a elegibilidade.
  bool _carregandoPessoa = false;

  /// Para quem é a inscrição/elegibilidade carregada (muda ao entrar/sair).
  int? _pessoaCarregada;

  /// O "?inscrever=1" já abriu a janela uma vez.
  bool _janelaJaAbriu = false;

  @override
  void initState() {
    super.initState();
    _carregar();
    // A linha do tempo e o "agora" mudam com a hora.
    _relogio = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => _hoje = DateTime.now()),
    );
    // Uma resposta na janela do casal muda a inscrição mostrada aqui.
    InscricaoServico.mudou.addListener(_carregarPessoa);
  }

  @override
  void dispose() {
    _relogio?.cancel();
    InscricaoServico.mudou.removeListener(_carregarPessoa);
    super.dispose();
  }

  /// Entrou ou saiu da conta (com a página aberta): a parte da pessoa é outra.
  void _conferirPessoa(int? id) {
    if (id == _pessoaCarregada) return;
    _pessoaCarregada = id;
    _inscricao = null;
    _elegibilidade = null;
    if (id != null && _atividade != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _carregarPessoa());
    }
  }

  Future<void> _carregar() async {
    try {
      final atividade = await AtividadeServico.buscar(widget.id);
      if (!mounted) return;
      setState(() {
        _atividade = atividade;
        _erro = null;
        _hoje = DateTime.now();
      });
      await _carregarPessoa();
    } on ErroAoCarregar catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    }
  }

  /// A inscrição e a elegibilidade de quem está logado.
  Future<void> _carregarPessoa() async {
    if (!mounted || !context.read<Sessao>().logado || _atividade == null) {
      return;
    }
    setState(() => _carregandoPessoa = true);
    try {
      final resultados = await Future.wait([
        InscricaoServico.minhas(),
        InscricaoServico.elegibilidade(widget.id),
      ]);
      if (!mounted) return;
      final minhas = resultados[0] as List<MinhaInscricao>;
      setState(() {
        _inscricao = minhas
            .where((i) => i.atividadeId == widget.id)
            .firstOrNull;
        _elegibilidade = resultados[1] as Map<Trilha, Elegibilidade>?;
      });
      _abrirSeVeioDoInscreverSe();
    } on ErroAoCarregar {
      // Fica o bloco de quem não se inscreveu; puxar para baixo tenta de novo.
    } finally {
      if (mounted) setState(() => _carregandoPessoa = false);
    }
  }

  /// Veio do "Inscrever-se" (cartão do Início ou volta do login): abre a
  /// janela da primeira opção possível.
  void _abrirSeVeioDoInscreverSe() {
    if (!widget.inscrever || _janelaJaAbriu || _inscricao != null) return;
    _janelaJaAbriu = true;
    final opcoes = _suaInscricao?.opcoes ?? [];
    final escolha = opcoes.where((o) => o.pode).firstOrNull;
    if (escolha != null) _inscrever(escolha.trilha);
  }

  SuaInscricao? get _suaInscricao {
    final a = _atividade;
    if (a == null) return null;
    return SuaInscricao(
      atividade: a,
      inscricao: _inscricao,
      elegibilidade: _elegibilidade,
      logado: context.read<Sessao>().logado,
      hoje: _hoje,
    );
  }

  Future<void> _inscrever(Trilha trilha) async {
    final avisos = ScaffoldMessenger.of(context);
    final aviso = await abrirJanelaDeInscricao(
      context,
      atividade: _atividade!,
      trilha: trilha,
    );
    if (aviso == null || !mounted) return;
    avisos.showSnackBar(SnackBar(content: Text(aviso)));
    await _carregarPessoa();
  }

  void _voltar() => context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) {
    final a = _atividade;
    final usuario = context.watch<Sessao>().usuario;
    _conferirPessoa(usuario?.id);
    final logado = usuario != null;
    final s = _suaInscricao;
    return RefreshIndicator(
      color: Cores.azul,
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _voltar,
              icon: const Icon(Icons.arrow_back, size: 20),
              label: const Text('Acampamentos e eventos'),
              style: TextButton.styleFrom(
                foregroundColor: Cores.azul,
                textStyle: const TextStyle(
                  fontFamily: Fontes.texto,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (a == null && _erro == null)
            const Carregando('Carregando informações…')
          else if (a == null)
            Aviso(
              titulo: 'Não foi possível abrir',
              texto: _erro!,
              botao: 'Tentar de novo',
              aoTocar: () {
                setState(() => _erro = null);
                _carregar();
              },
            )
          else ...[
            _Topo(atividade: a, hoje: _hoje),
            const SizedBox(height: 16),
            if (logado &&
                (_carregandoPessoa &&
                    _inscricao == null &&
                    _elegibilidade == null))
              const _Secao(
                filhos: [Text('Carregando a sua inscrição…', style: _ajuda)],
              )
            else
              _BlocoSuaInscricao(sua: s!, aoInscrever: _inscrever),
            if (a.sobre != null) ...[
              const SizedBox(height: 16),
              _Secao(
                titulo: a.evento ? 'Sobre o evento' : 'Sobre o acampamento',
                filhos: [
                  Text(
                    a.sobre!.trim(),
                    style: const TextStyle(
                      fontSize: 16.5,
                      height: 1.5,
                      color: Color(0xFF2B3045),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            _Cronograma(sua: s!),
            const SizedBox(height: 16),
            _Valores(sua: s),
            if (documentosDa(a).isNotEmpty) ...[
              const SizedBox(height: 16),
              _Documentos(documentos: documentosDa(a)),
            ],
          ],
        ],
      ),
    );
  }
}

// ─── Topo ──────────────────────────────────────────────────────────────────

class _Topo extends StatelessWidget {
  const _Topo({required this.atividade, required this.hoje});

  final Atividade atividade;
  final DateTime hoje;

  @override
  Widget build(BuildContext context) {
    final a = atividade;
    final fase = faseDaAtividade(a.datas, hoje);
    final servosAte = servosAbertosAte(a.datas, fase, hoje);
    final idade = a.evento ? textoDaFaixa(a.idadeMinima, a.idadeMaxima) : '';
    final vagas = textoDasVagas(a);
    final datas = a.inicio == null
        ? 'A combinar'
        : periodoPorExtenso(a.inicio!, a.fim ?? a.inicio!);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22397A), Cores.azul, Cores.azulNoite],
          stops: [0, 0.45, 1],
        ),
        border: Border.all(color: const Color(0xBFB69E55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sem foto, o vitral com o logo pode ser mais baixo.
          ImagemEmArco(
            caminho: a.imagem,
            altura: a.imagem == null ? 150 : 200,
            alturaDoArco: a.imagem == null ? 75 : 100,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (a.evento)
                      const Etiqueta.evento()
                    else ...[
                      const Etiqueta.acampamento(),
                      if (a.categoria != null) Etiqueta.categoria(a.categoria!),
                    ],
                    SeloFase(fase),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  a.nome,
                  style: estiloTitulo(
                    36,
                    cor: Cores.pergaminho,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                if (servosAte != null) ...[
                  const SizedBox(height: 10),
                  LinhaServos(servosAte, claro: true),
                ],
                const SizedBox(height: 14),
                _DadoDoTopo('Local', a.local ?? 'A definir'),
                _DadoDoTopo('Datas', datas),
                if (idade.isNotEmpty) _DadoDoTopo('Idade', idade),
                if (vagas.isNotEmpty) _DadoDoTopo('Vagas', vagas),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DadoDoTopo extends StatelessWidget {
  const _DadoDoTopo(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: Color(0xFFE2CE8A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            valor,
            style: const TextStyle(fontSize: 17.5, color: Cores.pergaminho),
          ),
        ],
      ),
    );
  }
}

// ─── Cartões das seções ────────────────────────────────────────────────────

/// Cartão de pergaminho com título (Cormorant) e conteúdo.
class _Secao extends StatelessWidget {
  const _Secao({required this.filhos, this.titulo, this.apoio, this.faixa});

  final String? titulo;
  final String? apoio;
  final List<Widget> filhos;

  /// Faixa colorida no alto (bloco "Sua inscrição").
  final Gradient? faixa;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Cores.pergaminho,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.bordaSuave),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (faixa != null)
            Container(height: 6, decoration: BoxDecoration(gradient: faixa)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (titulo != null) ...[
                  Text(titulo!, style: estiloTitulo(26)),
                  if (apoio != null) ...[
                    const SizedBox(height: 2),
                    Text(apoio!, style: _ajuda),
                  ],
                  const SizedBox(height: 14),
                ],
                ...filhos,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _ajuda = TextStyle(fontSize: 15, height: 1.4, color: Cores.tinta3);

const _rotulo = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  letterSpacing: 1,
  color: Cores.ouroTexto,
);

// ─── Sua inscrição ─────────────────────────────────────────────────────────

/// O bloco "Sua inscrição": a situação da pessoa nesta atividade, com o
/// próximo passo e o botão certo (regras/bloco_inscricao.dart).
class _BlocoSuaInscricao extends StatelessWidget {
  const _BlocoSuaInscricao({required this.sua, required this.aoInscrever});

  final SuaInscricao sua;
  final ValueChanged<Trilha> aoInscrever;

  void _seguir(BuildContext context, Acao acao) {
    // Entrar/criar conta abre por cima (o "voltar" volta para cá).
    if (acao.destino.startsWith(telaEntrar) ||
        acao.destino.startsWith(telaCadastro) ||
        acao.destino.startsWith('/formulario/')) {
      context.push(acao.destino);
    } else {
      context.go(acao.destino);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = sua.bloco;
    final cores = CoresDoTom.de(b.tom);
    final destino = telaDaAtividade(sua.atividade.id, inscrever: true);

    return _Secao(
      faixa: cores.faixa,
      filhos: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('SUA INSCRIÇÃO${sua.comoTexto.toUpperCase()}', style: _rotulo),
            if (b.selo.isNotEmpty) Pilula(b.selo, b.tom),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          b.titulo,
          style: estiloTitulo(27).copyWith(fontWeight: FontWeight.w600),
        ),
        if (b.texto.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(b.texto, style: _textoDoBloco),
        ],
        if (b.motivo != null) ...[
          const SizedBox(height: 14),
          _CaixaDoMotivo(b.motivo!),
        ],
        if (b.passo != null) ...[
          const SizedBox(height: 14),
          _CaixaDoPasso(b.passo!),
        ],
        if (b.pagamento) ...[
          const SizedBox(height: 14),
          _CaixaDoPagamento(sua.caixaPagamento),
        ],
        if (b.opcoes != null)
          for (final o in b.opcoes!) ...[
            const SizedBox(height: 14),
            _CartaoDeOpcao(o, aoInscrever: () => aoInscrever(o.trilha)),
          ],
        for (final acao in b.acoes) ...[
          const SizedBox(height: 14),
          acao.ouro
              ? BotaoPrincipal(
                  texto: acao.rotulo,
                  aoTocar: () => _seguir(context, acao),
                )
              : BotaoSecundario(
                  texto: acao.rotulo,
                  aoTocar: () => _seguir(context, acao),
                ),
        ],
        if (b.criarConta) ...[
          const SizedBox(height: 6),
          TextoComLink(
            texto: 'Ainda não tem conta?',
            link: 'Criar conta',
            aoTocar: () => context.push(comVoltar(telaCadastro, destino)),
          ),
        ],
      ],
    );
  }
}

const _textoDoBloco = TextStyle(
  fontSize: 16.5,
  height: 1.45,
  color: Color(0xFF2B3045),
);

/// "Motivo" escrito pela organização, entre aspas.
class _CaixaDoMotivo extends StatelessWidget {
  const _CaixaDoMotivo(this.motivo);

  final Motivo motivo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8F5EC),
        border: Border(left: BorderSide(color: Cores.ouro, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MOTIVO', style: _rotulo.copyWith(color: Cores.tinta3)),
          const SizedBox(height: 4),
          Text(
            '“${motivo.texto}”',
            style: const TextStyle(
              fontSize: 16.5,
              height: 1.4,
              fontStyle: FontStyle.italic,
              color: Cores.tinta,
            ),
          ),
          if (motivo.rodape.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(motivo.rodape, style: _ajuda),
          ],
        ],
      ),
    );
  }
}

/// A data do próximo passo ("Prazo do formulário · 05/01/2027 · em 8 dias").
class _CaixaDoPasso extends StatelessWidget {
  const _CaixaDoPasso(this.passo);

  final Passo passo;

  @override
  Widget build(BuildContext context) {
    final alerta = passo.alerta;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alerta ? const Color(0xFFFBF0D6) : Cores.douradoSuave,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: alerta ? const Color(0xFFEBD39C) : Cores.bordaSuave,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(passo.rotulo.toUpperCase(), style: _rotulo),
                const SizedBox(height: 2),
                Text(
                  passo.data,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Cores.tinta,
                  ),
                ),
                if (passo.aviso.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    passo.aviso,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      color: alerta ? const Color(0xFF6A480C) : Cores.tinta3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (passo.relativo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 2),
              child: Text(
                passo.relativo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Cores.azul,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CaixaDoPagamento extends StatelessWidget {
  const _CaixaDoPagamento(this.caixa);

  final CaixaPagamento caixa;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.bordaSuave),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('PAGAMENTO', style: _rotulo)),
              Pilula(caixa.selo, caixa.tom),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            caixa.valor,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Cores.tinta,
            ),
          ),
          const SizedBox(height: 4),
          Text(caixa.linha, style: _ajuda),
        ],
      ),
    );
  }
}

/// Cartão de escolha: "Campista", "Servo(a)" ou "Participante".
class _CartaoDeOpcao extends StatelessWidget {
  const _CartaoDeOpcao(this.opcao, {required this.aoInscrever});

  final Opcao opcao;
  final VoidCallback aoInscrever;

  @override
  Widget build(BuildContext context) {
    final o = opcao;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: o.pode ? Colors.white : const Color(0xFFF8F5EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: o.pode ? Cores.borda : Cores.bordaSuave),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            o.nome,
            style: estiloTitulo(24, cor: o.pode ? Cores.azul : Cores.tinta3),
          ),
          const SizedBox(height: 4),
          Text(o.descricao, style: _textoDoBloco.copyWith(fontSize: 15.5)),
          const SizedBox(height: 12),
          if (o.pode) ...[
            if (o.prazo.isNotEmpty) ...[
              Text(o.prazo, style: _ajuda),
              const SizedBox(height: 10),
            ],
            BotaoPrincipal(texto: o.botao, aoTocar: aoInscrever),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2, right: 8),
                  child: Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Cores.tinta3,
                  ),
                ),
                Expanded(child: Text(o.porque, style: _ajuda)),
              ],
            ),
        ],
      ),
    );
  }
}

// ─── Cronograma ────────────────────────────────────────────────────────────

class _Cronograma extends StatefulWidget {
  const _Cronograma({required this.sua});

  final SuaInscricao sua;

  @override
  State<_Cronograma> createState() => _CronogramaState();
}

class _CronogramaState extends State<_Cronograma> {
  bool _outraAberta = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.sua;
    final a = s.atividade;
    // A linha do tempo da inscrição (ou da trilha que a pessoa pode escolher);
    // a outra trilha do acampamento fica resumida embaixo.
    final principal = s.trilhaPrincipal;
    final itens = s.cronograma;
    final outra = a.evento
        ? null
        : principal == Trilha.campista
        ? Trilha.servo
        : Trilha.campista;
    final resumo = outra == null
        ? <LinhaResumo>[]
        : resumoDaTrilha(a, outra, s.hoje);
    if (itens.isEmpty && resumo.isEmpty) return const SizedBox.shrink();

    return _Secao(
      titulo: 'Cronograma',
      apoio: a.evento
          ? 'As etapas do evento.'
          : principal == Trilha.servo
          ? 'As etapas para quem vai servir.'
          : 'As etapas para campistas.',
      filhos: [
        for (final item in itens) _ItemDaLinha(item),
        if (outra != null && resumo.isNotEmpty) ...[
          const Divider(height: 24, color: Color(0xFFEFE7D3)),
          InkWell(
            onTap: () => setState(() => _outraAberta = !_outraAberta),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: _outraAberta ? 0.25 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: const Icon(Icons.chevron_right, color: Cores.azul),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${_outraAberta ? 'Esconder' : 'Ver também'} o cronograma '
                      '${outra == Trilha.servo ? 'dos servos' : 'dos campistas'}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Cores.azul,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_outraAberta)
            for (final linha in resumo)
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 6),
                child: Opacity(
                  opacity: linha.passou ? 0.6 : 1,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(linha.quando, style: _ajuda),
                      ),
                      Expanded(
                        child: Text(
                          linha.titulo,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Cores.tinta,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
          else
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Text(frasePeriodoDaTrilha(a, outra), style: _ajuda),
            ),
        ],
      ],
    );
  }
}

/// Uma etapa: a data à esquerda, o trilho com o ponto e a caixa com o texto.
class _ItemDaLinha extends StatelessWidget {
  const _ItemDaLinha(this.item);

  final ItemCronograma item;

  @override
  Widget build(BuildContext context) {
    final passou = item.estado == EstadoMarco.passou;
    final agora = item.estado == EstadoMarco.agora;
    final pessoal = item.marco.pessoal;
    final corApagada = const Color(0xFF5E6272);

    final Widget ponto = agora
        ? Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: Cores.ouro,
              shape: BoxShape.circle,
              border: Border.all(color: Cores.ouroBorda, width: 2),
              boxShadow: const [
                BoxShadow(color: Color(0x47B69E55), spreadRadius: 5),
              ],
            ),
          )
        : Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: passou ? Cores.azul : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: passou || item.proximo ? Cores.azul : Cores.campoBorda,
                width: item.proximo ? 3 : 2,
              ),
            ),
          );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Data
          SizedBox(
            width: 72,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // Período em duas linhas: "20 nov" / "– 20 dez".
                    item.dia.replaceAll(' – ', '\n– '),
                    style: TextStyle(
                      fontFamily: Fontes.titulo,
                      fontSize: 19,
                      height: 1.05,
                      fontWeight: FontWeight.w600,
                      color: passou ? corApagada : Cores.tinta,
                    ),
                  ),
                  Text(
                    item.ano,
                    style: const TextStyle(fontSize: 13, color: Cores.tinta3),
                  ),
                ],
              ),
            ),
          ),
          // Trilho
          SizedBox(
            width: 28,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!item.ultimo)
                  Positioned(
                    top: 18,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: passou ? Cores.azul : Cores.bordaSuave,
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.only(top: agora ? 10 : 13),
                  child: ponto,
                ),
              ],
            ),
          ),
          // Caixa
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 10, left: 4),
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
              decoration: BoxDecoration(
                color: !item.destaque
                    ? null
                    : pessoal
                    ? const Color(0xFFFFF8E6)
                    : Cores.douradoSuave,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: !item.destaque
                      ? Colors.transparent
                      : pessoal
                      ? const Color(0xFFEBD39C)
                      : Cores.bordaSuave,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.marco.titulo,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: passou ? Cores.tinta3 : Cores.tinta,
                        ),
                      ),
                      if (item.etiqueta.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: pessoal
                                ? const Color(0xFFF6E3B5)
                                : agora
                                ? const Color(0xFFE2CE8A)
                                : const Color(0xFFE6EBF5),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.etiqueta.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: pessoal
                                  ? const Color(0xFF6A480C)
                                  : agora
                                  ? Cores.azulNoite
                                  : Cores.azul,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (item.descricao.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.descricao,
                      style: TextStyle(
                        fontSize: 15.5,
                        height: 1.4,
                        color: passou ? corApagada : const Color(0xFF2B3045),
                      ),
                    ),
                  ],
                  if (item.relativo.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.relativo,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Cores.azul,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Valores e documentos ──────────────────────────────────────────────────

class _Valores extends StatelessWidget {
  const _Valores({required this.sua});

  final SuaInscricao sua;

  @override
  Widget build(BuildContext context) {
    final a = sua.atividade;
    final prazo = sua.prazoDosValoresDaPessoa;
    final nota = sua.notaDosValores;
    final pago = sua.seloPagoDosValores;
    final trilhas = trilhasDa(a);
    final linhas = valoresDa(a);
    return _Secao(
      titulo: 'Valores',
      filhos: [
        for (var i = 0; i < linhas.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFEFE7D3))),
            ),
            child: Row(
              children: [
                Text(
                  linhas[i].quem,
                  style: const TextStyle(fontSize: 16.5, color: Cores.tinta3),
                ),
                // A linha da trilha em que a pessoa se inscreveu.
                if (sua.trilhaInscrita == trilhas[i]) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Cores.azul,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Você',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  linhas[i].valor,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Cores.tinta,
                  ),
                ),
              ],
            ),
          ),
        if (prazo.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              text: 'Pagamento até ',
              children: [
                TextSpan(
                  text: prazo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            style: _ajuda,
          ),
        ],
        if (pago.isNotEmpty) ...[
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: Pilula(pago, Tom.ok)),
        ],
        if (nota.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(nota, style: _ajuda),
        ],
      ],
    );
  }
}

class _Documentos extends StatelessWidget {
  const _Documentos({required this.documentos});

  final List<Documento> documentos;

  Future<void> _abrir(BuildContext context, Documento d) async {
    final avisos = ScaffoldMessenger.of(context);
    final url = urlDoArquivo(d.caminho);
    final abriu =
        url != null &&
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!abriu) {
      avisos.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o arquivo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Secao(
      titulo: 'Documentos',
      filhos: [
        for (final d in documentos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Cores.bordaSuave),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _abrir(context, d),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: d.tipo == 'PDF' ? Cores.vermelho : Cores.azul,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          d.tipo,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.nome,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Cores.tinta,
                              ),
                            ),
                            if (d.info.isNotEmpty) Text(d.info, style: _ajuda),
                          ],
                        ),
                      ),
                      const Text(
                        'Abrir',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Cores.azul,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
