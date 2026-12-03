import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../componentes/botoes.dart';
import '../componentes/estados.dart';
import '../componentes/pergunta_campo.dart';
import '../componentes/tons.dart';
import '../modelos/formulario.dart';
import '../regras/bloco_inscricao.dart';
import '../regras/datas.dart';
import '../regras/estado_civil.dart';
import '../regras/formulario.dart';
import '../regras/mascaras.dart';
import '../servicos/atividade_servico.dart';
import '../servicos/formulario_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Responder o formulário de uma inscrição, uma etapa por vez: "Seus dados"
/// (do cadastro), uma etapa por seção e a Revisão. As respostas ficam
/// guardadas no aparelho (rascunho) a cada mudança: dá para fechar o app e
/// continuar depois, e um envio que falha não perde nada. O servidor valida
/// tudo de novo no envio.
///
/// Pergunta de arquivo: o arquivo sobe na hora em que é escolhido, e a
/// resposta guarda só o id que o servidor devolveu.
///
/// Correção pedida pela organização: o formulário inteiro fica editável, abre
/// na primeira seção e as perguntas marcadas aparecem em destaque.
class FormularioTela extends StatefulWidget {
  const FormularioTela({super.key, required this.inscricaoId});

  final int inscricaoId;

  @override
  State<FormularioTela> createState() => _FormularioTelaState();
}

enum _Modo { preenchendo, enviado, encerrado }

class _FormularioTelaState extends State<FormularioTela> {
  Formulario? _f;
  String? _erroCarregar;
  Respostas _respostas = {};

  /// Como estavam no servidor (correção: mostra o que a pessoa já atualizou).
  Respostas _originais = {};

  /// O arquivo guardado no sistema para cada pergunta de arquivo.
  Map<int, ArquivoEnviado?> _arquivos = {};

  /// Envio de arquivo em andamento ou com erro, por pergunta.
  final Map<int, EnvioDeArquivo> _envios = {};

  /// Perguntas cujo arquivo foi enviado agora (as outras dizem "já está guardado").
  final Set<int> _enviadosAgora = {};

  _Modo _modo = _Modo.preenchendo;
  int _etapa = 0;
  bool _mostrarErros = false;
  bool _enviando = false;

  /// null = sem erro; '' = falha de conexão; texto = o que o servidor disse.
  String? _erroEnvio;
  bool _correcaoEnviada = false;
  String _rascunhoAs = '';

  /// Autorização das respostas sensíveis (LGPD, art. 11).
  bool _autorizou = false;
  bool _erroAutorizacao = false;
  final _caixaAutorizacao = GlobalKey();
  final _rolagem = ScrollController();

  /// O resumo "Faltam N respostas": a tela rola até ele.
  final _resumoDeErros = GlobalKey();

  int get _usuarioId => context.read<Sessao>().usuario?.id ?? 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _erroCarregar = null);
    try {
      final f = await FormularioServico.buscar(widget.inscricaoId);
      final rascunho = await FormularioServico.lerRascunho(
        _usuarioId,
        widget.inscricaoId,
      );
      if (mounted) setState(() => _aplicar(f, rascunho));
    } on ErroAoCarregar catch (e) {
      if (mounted) setState(() => _erroCarregar = e.mensagem);
    }
  }

  /// Monta a tela com o que veio do servidor (e o rascunho, se for mais novo).
  void _aplicar(Formulario f, Rascunho? rascunho) {
    _f = f;
    _respostas = respostasDoServidor(f);
    _originais = Map.of(_respostas);
    _arquivos = {
      for (final q in f.todasAsPerguntas)
        if (q.tipo == 'arquivo') q.id: q.arquivo,
    };
    _envios.clear();
    _mostrarErros = false;
    _autorizou = f.consentimentoEm != null;
    _erroAutorizacao = false;
    if (!f.disponivel) return;
    if (!f.editavel) {
      _modo = _Modo.encerrado;
      return;
    }
    // Rascunho mais novo que o último envio (ou sem envio): continua de onde parou.
    if (rascunho != null &&
        (f.enviadoEm == null || rascunho.salvoEm.isAfter(f.enviadoEm!))) {
      for (final e in rascunho.respostas.entries) {
        // O arquivo não fica no aparelho: vale o que o sistema guardou.
        if (_arquivos.containsKey(e.key)) continue;
        _respostas[e.key] = e.value;
      }
      _etapa = rascunho.etapa.clamp(0, f.secoes.length + 1);
      _rascunhoAs = _hora(rascunho.salvoEm);
      _modo = _Modo.preenchendo;
      return;
    }
    // Correção pedida: abre já na primeira seção, com as respostas preenchidas.
    if (f.correcao != null) {
      _modo = _Modo.preenchendo;
      _etapa = f.secoes.isEmpty ? 0 : 1;
      return;
    }
    _modo = f.respondido ? _Modo.enviado : _Modo.preenchendo;
    _etapa = 0;
  }

  String _hora(DateTime x) =>
      '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  void _guardarRascunho() {
    if (!(_f?.editavel ?? false)) return;
    FormularioServico.guardarRascunho(
      _usuarioId,
      widget.inscricaoId,
      _respostas,
      _etapa,
    );
    setState(() => _rascunhoAs = _hora(DateTime.now()));
  }

  void _responder(int perguntaId, String valor) {
    setState(() => _respostas[perguntaId] = valor);
    _guardarRascunho();
  }

  // ─── Etapas ───────────────────────────────────────────────────────────

  List<Secao> get _secoes => _f?.secoes ?? [];
  bool get _revisao => _etapa == _secoes.length + 1;
  Secao? get _secaoAtual =>
      _etapa >= 1 && _etapa <= _secoes.length ? _secoes[_etapa - 1] : null;
  Map<int, Pergunta> get _donos => donoDasOpcoes(_f!);

  List<Pergunta> get _faltando {
    final s = _secaoAtual;
    return s == null ? [] : faltandoNa(s, _respostas, _donos);
  }

  String get _nomeDaEtapa {
    if (_etapa == 0) {
      return _f!.peloResponsavel ? 'Dados da criança' : 'Seus dados';
    }
    if (_revisao) return 'Revisão';
    return _secaoAtual?.titulo ?? '';
  }

  void _irPara(int etapa) {
    setState(() {
      _etapa = etapa;
      _mostrarErros = false;
    });
    _guardarRascunho();
    // Volta ao topo, como ao trocar de página.
    if (_rolagem.hasClients) {
      _rolagem.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _proxima() async {
    if (_secaoAtual != null && _faltando.isNotEmpty) {
      setState(() => _mostrarErros = true);
      // Mostra o resumo do que falta (ele fica no alto da etapa).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final alvo = _resumoDeErros.currentContext;
        if (alvo != null) {
          Scrollable.ensureVisible(
            alvo,
            duration: const Duration(milliseconds: 250),
            alignment: 0.1,
          );
        }
      });
      return;
    }
    if (_revisao) {
      await _enviar();
      return;
    }
    _irPara(_etapa + 1);
  }

  bool get _algumArquivoSubindo => _envios.values.any((e) => e.enviando);

  Future<void> _enviar() async {
    final f = _f;
    if (f == null || _algumArquivoSubindo) return;
    // Nenhuma etapa pode ficar com obrigatória em branco (ex.: rascunho antigo).
    final comFalta = _secoes.indexWhere(
      (s) => faltandoNa(s, _respostas, _donos).isNotEmpty,
    );
    if (comFalta >= 0) {
      _irPara(comFalta + 1);
      setState(() => _mostrarErros = true);
      return;
    }
    final temSensivel = sensiveisRespondidas(f, _respostas).isNotEmpty;
    if (temSensivel && !_autorizou) {
      setState(() => _erroAutorizacao = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final alvo = _caixaAutorizacao.currentContext;
        if (alvo != null) {
          Scrollable.ensureVisible(
            alvo,
            duration: const Duration(milliseconds: 250),
            alignment: 0.3,
          );
        }
      });
      return;
    }
    setState(() {
      _enviando = true;
      _erroEnvio = null;
    });
    final r = await FormularioServico.enviar(
      widget.inscricaoId,
      respostasParaEnviar(f, _respostas),
      consentimentoDadosSensiveis: temSensivel && _autorizou,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _enviando = false;
        _erroEnvio = r.semConexao ? '' : r.erro;
      });
      return;
    }
    await FormularioServico.apagarRascunho(_usuarioId, widget.inscricaoId);
    try {
      final novo = await FormularioServico.buscar(widget.inscricaoId);
      if (mounted) setState(() => _aplicar(novo, null));
    } on ErroAoCarregar {
      // Fica o que já estava na tela; o envio deu certo.
    }
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _correcaoEnviada = r.dado ?? false;
      _modo = _Modo.enviado;
      _rascunhoAs = '';
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
  }

  // ─── Arquivo ──────────────────────────────────────────────────────────

  Future<void> _enviarArquivo(Pergunta q, ArquivoEscolhido escolhido) async {
    final erro = conferirArquivo(escolhido.nome, escolhido.tamanho);
    if (erro != null) {
      setState(() => _envios[q.id] = EnvioDeArquivo.erro(escolhido, erro));
      return;
    }
    setState(() => _envios[q.id] = EnvioDeArquivo.enviando(escolhido));
    final r = await FormularioServico.enviarArquivo(
      widget.inscricaoId,
      q.id,
      escolhido.caminho,
    );
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _envios.remove(q.id);
        _arquivos[q.id] = r.dado;
        _enviadosAgora.add(q.id);
        _respostas[q.id] = '${r.dado!.id}';
      } else {
        _envios[q.id] = EnvioDeArquivo.erro(
          escolhido,
          r.semConexao
              ? 'Não foi possível enviar o arquivo. Verifique a internet e tente de novo.'
              : r.erro!,
          podeRepetir: r.semConexao,
        );
      }
    });
    if (r.ok) _guardarRascunho();
  }

  void _removerArquivo(Pergunta q) {
    setState(() => _arquivos[q.id] = null);
    _responder(q.id, '');
  }

  // ─── Tela ─────────────────────────────────────────────────────────────

  void _sair() => context.canPop() ? context.pop() : context.go('/inscricoes');

  @override
  Widget build(BuildContext context) {
    final f = _f;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          f?.ehEvento ?? false ? 'Inscrição no evento' : 'Formulário',
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: _sair,
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2),
          child: SizedBox(
            height: 2,
            width: double.infinity,
            child: ColoredBox(color: Cores.ouro),
          ),
        ),
      ),
      body: f == null
          ? (_erroCarregar == null
                ? const Center(child: Carregando('Carregando o formulário...'))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Aviso(
                        titulo: 'Não foi possível abrir o formulário',
                        texto: _erroCarregar!,
                        botao: 'Tentar de novo',
                        aoTocar: _carregar,
                      ),
                    ],
                  ))
          : RefreshIndicator(
              color: Cores.azul,
              // Puxar para baixo recarrega (o rascunho continua guardado).
              onRefresh: _carregar,
              child: ListView(
                controller: _rolagem,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _Topo(f),
                  const SizedBox(height: 14),
                  ..._conteudo(f),
                ],
              ),
            ),
    );
  }

  List<Widget> _conteudo(Formulario f) {
    if (!f.disponivel) return [_Indisponivel(f)];
    final correcao = f.correcao;
    return [
      if (f.prazo != null) ...[
        _FaixaDoPrazo(textoDoPrazo(f), vencido: f.prazoVencido),
        const SizedBox(height: 12),
      ],
      if (correcao != null && _modo == _Modo.preenchendo) ...[
        _AvisoDeCorrecao(
          correcao: correcao,
          marcadas: [
            for (final q in f.todasAsPerguntas)
              if (correcao.perguntas.contains(q.id)) q.texto,
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (f.peloResponsavel && _modo == _Modo.preenchendo) ...[
        const _Quadro(
          cor: Color(0xFFE6EBF5),
          borda: Color(0xFFC4CFE6),
          filho: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Pai, mãe ou responsável: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      'o formulário é preenchido por vocês, aqui na conta da '
                      'criança. As perguntas são sobre a criança.',
                ),
              ],
            ),
            style: TextStyle(
              fontSize: 15.5,
              height: 1.4,
              color: Color(0xFF21376A),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      ...switch (_modo) {
        _Modo.enviado => _telaEnviado(f),
        _Modo.encerrado => _telaEncerrado(f),
        _Modo.preenchendo => _telaPreenchendo(f),
      },
      if (f.pagamento?.necessario ?? false) ...[
        const SizedBox(height: 14),
        _CartaoDoPagamento(f),
      ],
    ];
  }

  List<Widget> _telaEnviado(Formulario f) {
    final enviadoEm = f.enviadoEm;
    final String texto;
    if (_correcaoEnviada) {
      texto =
          'Recebemos o formulário corrigido. Sua situação voltou a '
          'Formulário Enviado${f.editavel && f.prazo != null ? ', e você ainda pode alterar até ${diaEHora(f.prazo!)}' : ''}.';
    } else {
      final recebido = enviadoEm != null
          ? 'Recebemos as respostas em ${diaEHora(enviadoEm)}.'
          : 'Recebemos as respostas.';
      final alterar = f.editavel && f.prazo != null
          ? ' Dá para alterar até ${diaEHora(f.prazo!)}${f.ehEvento ? ', quando as inscrições fecham' : ''}.'
          : '';
      texto = '$recebido$alterar';
    }
    return [
      _Cartao(
        centro: true,
        filhos: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFE4F1E8),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 36, color: Color(0xFF2E7D4F)),
          ),
          const SizedBox(height: 12),
          Text(
            _correcaoEnviada
                ? 'Correção enviada!'
                : f.ehEvento
                ? 'Inscrição concluída!'
                : 'Formulário enviado!',
            textAlign: TextAlign.center,
            style: estiloTitulo(30),
          ),
          const SizedBox(height: 8),
          Text(texto, textAlign: TextAlign.center, style: _nota),
          const SizedBox(height: 12),
          Pilula(f.ehEvento ? 'Inscrito(a)' : 'Formulário Enviado', Tom.ok),
          const SizedBox(height: 18),
          if (f.editavel) ...[
            SizedBox(
              width: double.infinity,
              child: BotaoSecundario(
                texto: 'Ver ou alterar respostas',
                aoTocar: () => setState(() {
                  _modo = _Modo.preenchendo;
                  _etapa = _secoes.length + 1;
                }),
              ),
            ),
            const SizedBox(height: 10),
          ],
          BotaoPrincipal(
            texto: 'Voltar para Minhas inscrições',
            aoTocar: () => context.go('/inscricoes'),
          ),
        ],
      ),
    ];
  }

  List<Widget> _telaEncerrado(Formulario f) {
    if (!f.respondido) {
      // Evento: as inscrições terminaram sem o formulário enviado.
      return [
        _Cartao(
          centro: true,
          filhos: [
            Text(
              f.prazo != null
                  ? 'As inscrições terminaram em ${diaMes(f.prazo!)}.'
                  : 'As inscrições terminaram.',
              textAlign: TextAlign.center,
              style: estiloTitulo(26),
            ),
            if (f.motivoIndisponivel != null) ...[
              const SizedBox(height: 8),
              Text(
                f.motivoIndisponivel!,
                textAlign: TextAlign.center,
                style: _nota,
              ),
            ],
            const SizedBox(height: 12),
            const Pilula('Inscrição não concluída', Tom.cancel),
          ],
        ),
      ];
    }
    // Prazo encerrado depois de enviar: só leitura.
    return [
      _Cartao(
        filhos: [
          Text(
            f.peloResponsavel ? 'Respostas sobre a criança' : 'Suas respostas',
            style: estiloTitulo(26),
          ),
          const SizedBox(height: 4),
          Text(
            f.enviadoEm != null
                ? 'Enviadas em ${diaEHora(f.enviadoEm!)}.'
                : 'O prazo terminou e as respostas não podem mais ser alteradas.',
            style: _nota,
          ),
          const SizedBox(height: 10),
          ..._revisaoDasRespostas(f, podeEditar: false),
        ],
      ),
    ];
  }

  List<Widget> _telaPreenchendo(Formulario f) {
    final total = _secoes.length + 2;
    final secao = _secaoAtual;
    final faltando = _mostrarErros ? _faltando : <Pergunta>[];
    final comErro = {for (final q in faltando) q.id};

    return [
      // Progresso
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Etapa ${_etapa + 1} de $total',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: ' · $_nomeDaEtapa'),
          ],
        ),
        style: const TextStyle(fontSize: 15.5, color: Cores.tinta),
      ),
      if (_rascunhoAs.isNotEmpty)
        Text(
          'Rascunho guardado às $_rascunhoAs',
          style: const TextStyle(fontSize: 13.5, color: Cores.tinta3),
        ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i == total - 1 ? 0 : 4),
                decoration: BoxDecoration(
                  color: i <= _etapa ? Cores.ouro : Cores.bordaSuave,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      _Cartao(
        filhos: [
          if (_etapa == 0)
            ..._seusDados(f)
          else if (secao != null) ...[
            Text(secao.titulo, style: estiloTitulo(26)),
            const SizedBox(height: 2),
            const Text(
              'Todas as perguntas são obrigatórias, menos as marcadas “opcional”.',
              style: _nota,
            ),
            if (faltando.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Quadro(
                key: _resumoDeErros,
                cor: Cores.erroFundo,
                borda: Cores.erroBorda,
                filho: Text(
                  '${faltando.length == 1 ? 'Falta 1 resposta nesta etapa' : 'Faltam ${faltando.length} respostas nesta etapa'}: '
                  '${faltando.map((q) => q.texto).join(', ')}.',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Cores.erroTexto,
                  ),
                ),
              ),
            ],
            for (final q in visiveisDa(secao, _respostas, _donos)) ...[
              const SizedBox(height: 18),
              PerguntaCampo(
                // Ao voltar a esta etapa, o campo é criado de novo e relê a resposta.
                key: ValueKey('q-${q.id}'),
                pergunta: q,
                valor: _respostas[q.id] ?? '',
                filha: ehFilha(q, _donos),
                comErro: comErro.contains(q.id),
                corrigir: f.correcao?.perguntas.contains(q.id) ?? false,
                atualizada:
                    (_respostas[q.id] ?? '').trim() !=
                    (_originais[q.id] ?? '').trim(),
                arquivo: _arquivos[q.id],
                envio: _envios[q.id],
                arquivoEnviadoAgora: _enviadosAgora.contains(q.id),
                aoResponder: (v) => _responder(q.id, v),
                aoEscolherArquivo: (a) => _enviarArquivo(q, a),
                aoRemoverArquivo: () => _removerArquivo(q),
              ),
            ],
            if (visiveisDa(secao, _respostas, _donos).isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Nenhuma pergunta nesta etapa.', style: _nota),
              ),
          ] else ...[
            Text('Revise antes de enviar', style: estiloTitulo(26)),
            const SizedBox(height: 4),
            const Text(
              'Confira as respostas. Toque em “Editar” para mudar uma etapa.',
              style: _nota,
            ),
            if (_erroEnvio != null) ...[
              const SizedBox(height: 12),
              _Quadro(
                cor: Cores.erroFundo,
                borda: Cores.erroBorda,
                filho: Text(
                  'Não foi possível enviar. ${_erroEnvio!.isEmpty ? 'Suas respostas continuam guardadas neste aparelho. Confira a internet e toque em “Tentar de novo”.' : _erroEnvio!}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Cores.erroTexto,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            ..._revisaoDasRespostas(f, podeEditar: true),
            ..._autorizacao(f),
          ],
        ],
      ),
      const SizedBox(height: 16),
      BotaoPrincipal(
        texto: rotuloDoBotao(
          f,
          primeiraEtapa: _etapa == 0,
          revisao: _revisao,
          deuErro: _erroEnvio != null,
        ),
        textoCarregando: 'Enviando...',
        carregando: _enviando,
        aoTocar: _revisao && _algumArquivoSubindo ? null : _proxima,
      ),
      if (_etapa > 0) ...[
        const SizedBox(height: 10),
        BotaoSecundario(
          texto: '← Voltar',
          aoTocar: _enviando ? null : () => _irPara(_etapa - 1),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        _revisao
            ? 'As respostas ficam guardadas neste aparelho até o envio.'
            : 'Rascunho guardado neste aparelho. Pode parar e continuar depois.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, color: Cores.tinta3),
      ),
    ];
  }

  /// LGPD (art. 11): com resposta sensível (saúde, religião…), a pessoa ou o
  /// responsável autoriza antes de enviar. O servidor confere.
  List<Widget> _autorizacao(Formulario f) {
    final sensiveis = sensiveisRespondidas(f, _respostas);
    if (sensiveis.isEmpty) return [];
    final uma = sensiveis.length == 1;
    return [
      const SizedBox(height: 14),
      Container(
        key: _caixaAutorizacao,
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _erroAutorizacao
              ? const Color(0xFFFDF5F4)
              : Cores.douradoSuave,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _erroAutorizacao ? const Color(0xFFC9827A) : Cores.ouro,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dados sensíveis', style: estiloTitulo(22)),
            const SizedBox(height: 4),
            Text(
              '${uma ? 'Esta resposta é' : 'Estas respostas são'} sobre saúde '
              'ou religião e só ${uma ? 'é guardada' : 'são guardadas'} com '
              'a sua autorização:',
              style: _nota,
            ),
            const SizedBox(height: 6),
            for (final q in sensiveis)
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 2),
                child: Text(
                  '• ${q.texto}',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            const SizedBox(height: 4),
            CheckboxListTile(
              value: _autorizou,
              onChanged: (v) => setState(() {
                _autorizou = v ?? false;
                _erroAutorizacao = false;
              }),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: Cores.azul,
              title: Text(
                textoDaAutorizacao(f.peloResponsavel),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: Cores.tinta,
                ),
              ),
            ),
            if (_erroAutorizacao)
              const Text(
                'Para enviar, marque a autorização.',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Cores.erroTexto,
                ),
              ),
            TextButton(
              onPressed: () => context.push('/privacidade'),
              style: TextButton.styleFrom(
                foregroundColor: Cores.azul,
                padding: EdgeInsets.zero,
              ),
              child: const Text('Aviso de Privacidade'),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _seusDados(Formulario f) {
    final p = f.perfil;
    final crianca = f.peloResponsavel;
    final nascimento = p.nascimento;
    return [
      Text(
        crianca ? 'Confira os dados da criança' : 'Confira seus dados',
        style: estiloTitulo(26),
      ),
      const SizedBox(height: 2),
      Text(
        crianca
            ? 'Eles vêm do cadastro da criança, então não precisa digitar de novo.'
            : 'Eles vêm do seu cadastro, então não precisa digitar de novo.',
        style: _nota,
      ),
      const SizedBox(height: 10),
      _Dado('Nome', p.nome),
      _Dado('CPF', mascaraCpf(p.cpf)),
      _Dado(
        'Telefone',
        p.telefone == null ? '—' : mascaraTelefoneOuFixo(p.telefone!),
      ),
      _Dado('E-mail', p.email ?? '—'),
      _Dado(
        'Nascimento',
        nascimento == null
            ? '—'
            : '${dataCompleta(nascimento)} · ${idadeEm(nascimento, DateTime.now())} anos',
      ),
      _Dado('Sexo', p.sexo == 'M' ? 'Masculino' : 'Feminino'),
      _Dado(
        'Estado civil',
        p.estadoCivil == null
            ? '—'
            : estadoCivilNoGenero(p.estadoCivil!, p.sexo),
      ),
      if (p.cidade != null) _Dado('Cidade', p.cidade!),
      const SizedBox(height: 8),
      const Text(
        'Algo errado ou mudou? Corrija na aba Perfil. As respostas ficam guardadas.',
        style: _nota,
      ),
    ];
  }

  List<Widget> _revisaoDasRespostas(Formulario f, {required bool podeEditar}) {
    final donos = _donos;
    return [
      for (var i = 0; i < _secoes.length; i++)
        if (visiveisDa(_secoes[i], _respostas, donos).isNotEmpty) ...[
          const Divider(height: 24, color: Color(0xFFEFE7D3)),
          Row(
            children: [
              Expanded(
                child: Text(
                  _secoes[i].titulo,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Cores.azul,
                  ),
                ),
              ),
              if (podeEditar)
                TextButton(
                  onPressed: () => _irPara(i + 1),
                  child: const Text('Editar'),
                ),
            ],
          ),
          for (final q in visiveisDa(_secoes[i], _respostas, donos))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ehFilha(q, donos) ? '↳ ' : ''}${q.texto}',
                    style: const TextStyle(fontSize: 14.5, color: Cores.tinta3),
                  ),
                  Builder(
                    builder: (context) {
                      final v = textoDaResposta(
                        q,
                        _respostas,
                        arquivo: _arquivos[q.id],
                      );
                      return Text(
                        v.isNotEmpty
                            ? v
                            : q.tipo == 'arquivo'
                            ? 'Não enviado'
                            : 'Não respondeu',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          fontStyle: v.isEmpty
                              ? FontStyle.italic
                              : FontStyle.normal,
                          color: v.isEmpty ? Cores.tinta3 : Cores.tinta,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
    ];
  }
}

const _nota = TextStyle(fontSize: 15, height: 1.4, color: Cores.tinta3);

// ─── Peças da tela ──────────────────────────────────────────────────────────

/// Topo em vitral: o nome da atividade, as datas e o local.
class _Topo extends StatelessWidget {
  const _Topo(this.f);

  final Formulario f;

  @override
  Widget build(BuildContext context) {
    final info = [
      if (f.inicio != null) periodoPorExtenso(f.inicio!, f.fim ?? f.inicio!),
      if (f.local != null) f.local!,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22397A), Cores.azul, Cores.azulNoite],
        ),
        border: Border.all(color: const Color(0xBFB69E55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (f.ehEvento ? 'Inscrição no evento' : 'Formulário de inscrição')
                .toUpperCase(),
            style: const TextStyle(
              fontSize: 12.5,
              letterSpacing: 1,
              fontWeight: FontWeight.w700,
              color: Color(0xFFE2CE8A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            f.atividadeNome ?? 'Formulário de inscrição',
            style: estiloTitulo(28, cor: Cores.pergaminho),
          ),
          if (info.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              info,
              style: const TextStyle(fontSize: 15, color: Color(0xE6FFFDF8)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({required this.filhos, this.centro = false});

  final List<Widget> filhos;
  final bool centro;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: Cores.pergaminho,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.bordaSuave),
      ),
      child: Column(
        crossAxisAlignment: centro
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        children: filhos,
      ),
    );
  }
}

class _Quadro extends StatelessWidget {
  const _Quadro({
    super.key,
    required this.cor,
    required this.borda,
    required this.filho,
  });

  final Color cor;
  final Color borda;
  final Widget filho;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borda),
      ),
      child: filho,
    );
  }
}

class _FaixaDoPrazo extends StatelessWidget {
  const _FaixaDoPrazo(this.texto, {required this.vencido});

  final String texto;
  final bool vencido;

  @override
  Widget build(BuildContext context) {
    return _Quadro(
      cor: vencido ? Cores.erroFundo : const Color(0xFFFBF0D6),
      borda: vencido ? Cores.erroBorda : const Color(0xFFEBD39C),
      filho: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            vencido ? Icons.event_busy : Icons.schedule,
            size: 20,
            color: vencido ? Cores.erroTexto : const Color(0xFF6A480C),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: vencido ? Cores.erroTexto : const Color(0xFF6A480C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoDeCorrecao extends StatelessWidget {
  const _AvisoDeCorrecao({required this.correcao, required this.marcadas});

  final Correcao correcao;
  final List<String> marcadas;

  @override
  Widget build(BuildContext context) {
    final pedida = correcao.pedidaEm != null
        ? ' em ${diaMes(correcao.pedidaEm!)}'
        : '';
    final prazo = correcao.prazo != null
        ? ' até ${diaMes(correcao.prazo!)}. Se não corrigir até lá, a inscrição é recusada'
        : '';
    return _Quadro(
      cor: const Color(0xFFFBF0D6),
      borda: const Color(0xFFEBD39C),
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A organização pediu uma correção$pedida',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF6A480C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '“${correcao.motivo}”',
            style: const TextStyle(
              fontSize: 16,
              fontStyle: FontStyle.italic,
              color: Cores.tinta,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Você pode mudar qualquer resposta.'
            '${marcadas.isEmpty ? '' : ' O que precisa de atenção: ${marcadas.join(', ')}.'}'
            ' Depois, envie de novo$prazo.',
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: Color(0xFF6A480C),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Cores.ouroTexto,
            ),
          ),
          Text(
            valor,
            style: const TextStyle(fontSize: 16.5, color: Cores.tinta),
          ),
        ],
      ),
    );
  }
}

/// Formulário indisponível: prazo perdido, sem vaga, cancelada, ainda não montado…
class _Indisponivel extends StatelessWidget {
  const _Indisponivel(this.f);

  final Formulario f;

  @override
  Widget build(BuildContext context) {
    final prazoPerdido = f.status == 'Prazo Perdido';
    final encerrada =
        prazoPerdido ||
        f.status == 'Cancelada pela organização' ||
        f.status == 'Recusada';
    return _Cartao(
      centro: true,
      filhos: [
        Text(
          prazoPerdido
              ? (f.prazo != null
                    ? 'O prazo terminou em ${diaMes(f.prazo!)}.'
                    : 'O prazo terminou.')
              : f.montado
              ? 'Formulário indisponível'
              : 'O formulário ainda não está pronto',
          textAlign: TextAlign.center,
          style: estiloTitulo(26),
        ),
        if (f.motivoIndisponivel != null) ...[
          const SizedBox(height: 8),
          Text(
            f.motivoIndisponivel!,
            textAlign: TextAlign.center,
            style: _nota,
          ),
        ],
        const SizedBox(height: 12),
        Pilula(f.status, encerrada ? Tom.cancel : Tom.espera),
        if (encerrada) ...[
          const SizedBox(height: 10),
          const Text(
            'Se acha que houve um engano, fale com a organização.',
            textAlign: TextAlign.center,
            style: _nota,
          ),
        ],
      ],
    );
  }
}

class _CartaoDoPagamento extends StatelessWidget {
  const _CartaoDoPagamento(this.f);

  final Formulario f;

  @override
  Widget build(BuildContext context) {
    final pg = f.pagamento!;
    final Widget situacao;
    if (pg.pago) {
      situacao = const Pilula(
        'Pagamento confirmado. A inscrição está completa!',
        Tom.ok,
      );
    } else if (pg.ehSuplente) {
      situacao = const Text(
        'Suplentes não pagam a taxa. Esse é o valor para quem tem vaga: se uma '
        'vaga for liberada, o pagamento aparece aqui.',
        style: _nota,
      );
    } else if (!f.respondido) {
      situacao = const Text(
        'Envie o formulário para liberar o pagamento.',
        style: _nota,
      );
    } else if (pg.prazoVencido) {
      situacao = Pilula(
        'O prazo para pagar terminou${pg.prazo != null ? ' em ${diaMes(pg.prazo!)}' : ''}. Procure a organização.',
        Tom.cancel,
      );
    } else {
      final ate = pg.prazo == null
          ? ''
          : ' até ${f.ehEvento ? diaMes(pg.prazo!) : diaEHora(pg.prazo!)}';
      situacao = Text(
        'Pague ${reais(pg.valor)} diretamente com a organização (dinheiro ou Pix)$ate. '
        'Quem não paga no prazo perde a vaga. Assim que a organização registrar, '
        'aparece aqui “Pagamento confirmado”.',
        style: _nota,
      );
    }
    return _Cartao(
      filhos: [
        Text('Pagamento da inscrição', style: estiloTitulo(24)),
        const SizedBox(height: 2),
        Text(
          reais(pg.valor),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Cores.tinta,
          ),
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: situacao),
      ],
    );
  }
}
