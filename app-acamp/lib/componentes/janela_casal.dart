import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../casal.dart';
import '../regras/datas.dart';
import '../regras/estado_civil.dart';
import '../regras/mascaras.dart';
import '../sessao.dart';
import '../tema.dart';
import 'botoes.dart';
import 'campos.dart';

/// Janela do casal (acampamento de Casais), por cima de qualquer tela do app.
///
/// - Para o cônjuge: confirmar que está ciente da inscrição feita pelo outro
///   (sem isso, o casal não concorre ao sorteio).
/// - Para quem inscreveu: o aviso de que o cônjuge recusou.
///
/// Não dá para deixar para depois: a janela só fecha com uma resposta
/// (decisão do usuário em 2026-11-26).
class JanelaCasal extends StatefulWidget {
  const JanelaCasal({super.key});

  @override
  State<JanelaCasal> createState() => _JanelaCasalState();
}

enum _Etapa { pergunta, certeza }

/// O que a pessoa acabou de responder (a lista já foi recarregada).
class _Respondida {
  const _Respondida(
    this.confirmou,
    this.atividade,
    this.conjuge,
    this.estadoCivil,
  );

  final bool confirmou;
  final String atividade;
  final String conjuge;
  final String? estadoCivil;
}

class _JanelaCasalState extends State<JanelaCasal> {
  _Etapa _etapa = _Etapa.pergunta;
  bool _enviando = false;
  String? _erro;
  Map<String, String> _errosDeCampo = {};
  final _cidade = TextEditingController();
  final _cep = TextEditingController();
  _Respondida? _respondida;

  @override
  void dispose() {
    _cidade.dispose();
    _cep.dispose();
    super.dispose();
  }

  Future<void> _responder(
    CasalPendente pendente, {
    required bool confirmar,
  }) async {
    if (_enviando) return;
    final erros = <String, String>{};
    if (confirmar && pendente.precisaEndereco) {
      if (_cidade.text.trim().isEmpty) erros['city'] = 'Informe a cidade.';
      final cep = soDigitos(_cep.text);
      if (cep.length != 8) {
        erros['cep'] = cep.isEmpty ? 'Informe o CEP.' : 'O CEP tem 8 números.';
      }
    }
    setState(() {
      _erro = null;
      _errosDeCampo = erros;
    });
    if (erros.isNotEmpty) return;

    final casal = context.read<CasalControle>();
    final sessao = context.read<Sessao>();
    setState(() => _enviando = true);
    final endereco = confirmar && pendente.precisaEndereco;
    final r = await casal.responder(
      pendente.id,
      confirmar: confirmar,
      cidade: endereco ? _cidade.text.trim() : null,
      cep: endereco ? soDigitos(_cep.text) : null,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _enviando = false;
        _erro = r.erro;
        _errosDeCampo = r.errosDeCampo;
      });
      return;
    }
    // Estado civil e endereço podem ter mudado no cadastro.
    if (confirmar) await sessao.recarregarUsuario();
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _respondida = _Respondida(
        confirmar,
        pendente.atividade,
        pendente.conjuge,
        r.estadoCivil,
      );
    });
  }

  void _fecharResposta() => setState(() {
    _respondida = null;
    _etapa = _Etapa.pergunta;
    _erro = null;
    _errosDeCampo = {};
    _cidade.clear();
    _cep.clear();
  });

  @override
  Widget build(BuildContext context) {
    final sessao = context.watch<Sessao>();
    final casal = context.watch<CasalControle>();
    if (!sessao.logado || sessao.precisaCriarSenha) {
      return const SizedBox.shrink();
    }

    final pendente = casal.pendentes.firstOrNull;
    final recusa = pendente == null ? casal.recusas.firstOrNull : null;
    if (_respondida == null && pendente == null && recusa == null) {
      return const SizedBox.shrink();
    }
    // O estado civil no gênero de quem lê ("Casada" para uma mulher).
    String noGenero(String titulo) =>
        estadoCivilNoGenero(titulo, sessao.usuario?.sexo);

    final Widget conteudo;
    final r = _respondida;
    if (r != null && r.confirmou) {
      conteudo = _Conteudo(
        titulo: 'Inscrição confirmada!',
        filhos: [
          _Paragrafo([
            'Você e ',
            _Forte(r.conjuge),
            ' estão inscritos como casal no ',
            _Forte(r.atividade),
            ' e já concorrem ao sorteio.',
          ]),
          if (r.estadoCivil != null)
            _Paragrafo([
              'Seu estado civil no cadastro agora é ',
              _Forte(noGenero(r.estadoCivil!)),
              '.',
            ], nota: true),
        ],
        botoes: [BotaoPrincipal(texto: 'Fechar', aoTocar: _fecharResposta)],
      );
    } else if (r != null) {
      conteudo = _Conteudo(
        titulo: 'Inscrição cancelada',
        filhos: [
          _Paragrafo([
            'A inscrição do casal no ',
            _Forte(r.atividade),
            ' foi cancelada. ',
            _Forte(r.conjuge),
            ' vai ver um aviso quando entrar no app ou no site.',
          ]),
        ],
        botoes: [BotaoSecundario(texto: 'Fechar', aoTocar: _fecharResposta)],
      );
    } else if (pendente != null && _etapa == _Etapa.certeza) {
      conteudo = _Conteudo(
        titulo: 'Cancelar a inscrição do casal?',
        filhos: [
          _Paragrafo([
            'A inscrição de vocês dois no ',
            _Forte(pendente.atividade),
            ' será cancelada, e ',
            _Forte(pendente.conjuge),
            ' será avisado(a).',
          ]),
          if (_erro != null) CaixaErro(_erro!),
        ],
        botoes: [
          _BotaoPerigo(
            texto: _enviando ? 'Cancelando…' : 'Sim, cancelar a inscrição',
            aoTocar: _enviando
                ? null
                : () => _responder(pendente, confirmar: false),
          ),
          BotaoSecundario(
            texto: 'Voltar',
            aoTocar: _enviando
                ? null
                : () => setState(() => _etapa = _Etapa.pergunta),
          ),
        ],
      );
    } else if (pendente != null) {
      final periodo = pendente.inicio == null
          ? ''
          : ' (${periodoPorExtenso(pendente.inicio!, pendente.fim ?? pendente.inicio!)})';
      conteudo = _Conteudo(
        sobretitulo: 'Acampamento de Casais',
        titulo: 'Confirme a inscrição do casal',
        filhos: [
          _Paragrafo([
            _Forte(pendente.conjuge),
            ' inscreveu vocês dois como casal no ',
            _Forte(pendente.atividade),
            '$periodo.',
          ]),
          const _Paragrafo([
            'Para a inscrição valer, você precisa confirmar que está ciente. '
                'Enquanto você não confirmar, o casal não concorre ao sorteio.',
          ]),
          if (pendente.estadoCivilNovo != null)
            _Paragrafo([
              'Seu cadastro está como ',
              _Forte(
                pendente.estadoCivilAtual != null
                    ? noGenero(pendente.estadoCivilAtual!)
                    : 'sem estado civil',
              ),
              '. Ao confirmar, ele passa a ser ',
              _Forte(noGenero(pendente.estadoCivilNovo!)),
              '.',
            ], nota: true),
          if (pendente.precisaEndereco) ...[
            const _Paragrafo([
              'Falta a sua cidade no cadastro (o sorteio é só para quem mora '
                  'em Primavera do Leste ou Poxoréu):',
            ]),
            CampoTexto(
              rotulo: 'CEP',
              controle: _cep,
              dica: '00000-000',
              teclado: TextInputType.number,
              mascara: mascaraCep,
              comErro: _errosDeCampo.containsKey('cep'),
              ajuda: _errosDeCampo['cep'],
              // A marca de erro some quando a pessoa volta a digitar.
              aoMudar: (_) => setState(() => _errosDeCampo.remove('cep')),
            ),
            CampoTexto(
              rotulo: 'Cidade',
              controle: _cidade,
              maiusculas: TextCapitalization.sentences,
              acao: TextInputAction.done,
              comErro: _errosDeCampo.containsKey('city'),
              ajuda: _errosDeCampo['city'],
              aoMudar: (_) => setState(() => _errosDeCampo.remove('city')),
            ),
          ],
          if (_erro != null) CaixaErro(_erro!),
        ],
        botoes: [
          BotaoPrincipal(
            texto: 'Sim, estou ciente',
            textoCarregando: 'Confirmando…',
            carregando: _enviando,
            aoTocar: () => _responder(pendente, confirmar: true),
          ),
          BotaoSecundario(
            texto: 'Não estou ciente',
            aoTocar: _enviando
                ? null
                : () => setState(() => _etapa = _Etapa.certeza),
          ),
        ],
      );
    } else {
      conteudo = _Conteudo(
        sobretitulo: 'Acampamento de Casais',
        titulo: 'A inscrição do casal foi cancelada',
        filhos: [
          _Paragrafo([
            _Forte(recusa!.conjuge ?? 'Seu cônjuge'),
            ' disse que não está ciente da inscrição de vocês no ',
            _Forte(recusa.atividade),
            '. Por isso, as duas inscrições foram canceladas.',
          ]),
          const _Paragrafo([
            'Se foi um engano (por exemplo, o CPF errado), você pode se inscrever de novo.',
          ], nota: true),
        ],
        botoes: [
          BotaoSecundario(
            texto: 'Entendi',
            aoTocar: () => context.read<CasalControle>().recusaVista(recusa.id),
          ),
        ],
      );
    }

    // Fundo escuro por cima do app inteiro: nada por baixo responde até a
    // pessoa responder.
    return Material(
      color: const Color(0x8C111D3A),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: conteudo,
          ),
        ),
      ),
    );
  }
}

class _Conteudo extends StatelessWidget {
  const _Conteudo({
    required this.titulo,
    required this.filhos,
    required this.botoes,
    this.sobretitulo,
  });

  final String? sobretitulo;
  final String titulo;
  final List<Widget> filhos;
  final List<Widget> botoes;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Cores.pergaminho,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Cores.borda),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 6,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Cores.azul,
                  Color(0xFF1F6B6E),
                  Cores.ouro,
                  Cores.vermelho,
                ],
                stops: [0, 0.4, 0.7, 1],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sobretitulo != null) ...[
                  Text(
                    sobretitulo!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 13,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w700,
                      color: Cores.ouroTexto,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(titulo, style: estiloTitulo(28)),
                for (final f in filhos) ...[const SizedBox(height: 12), f],
                const SizedBox(height: 8),
                for (final b in botoes) ...[const SizedBox(height: 10), b],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Um trecho em negrito dentro de um parágrafo.
class _Forte {
  const _Forte(this.texto);

  final String texto;
}

/// Parágrafo com trechos normais (String) e em negrito (_Forte).
class _Paragrafo extends StatelessWidget {
  const _Paragrafo(this.partes, {this.nota = false});

  final List<Object> partes;

  /// Texto menor e cinza.
  final bool nota;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          for (final p in partes)
            p is _Forte
                ? TextSpan(
                    text: p.texto,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  )
                : TextSpan(text: '$p'),
        ],
      ),
      style: TextStyle(
        fontSize: nota ? 15 : 16.5,
        height: 1.45,
        color: nota ? Cores.tinta3 : const Color(0xFF2B3045),
      ),
    );
  }
}

class _BotaoPerigo extends StatelessWidget {
  const _BotaoPerigo({required this.texto, required this.aoTocar});

  final String texto;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: FilledButton(
        onPressed: aoTocar,
        style: FilledButton.styleFrom(
          backgroundColor: Cores.vermelho,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: Fontes.texto,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(texto),
      ),
    );
  }
}
