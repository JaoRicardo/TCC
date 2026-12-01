import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../componentes/botoes.dart';
import '../componentes/cabecalho.dart';
import '../componentes/estados.dart';
import '../componentes/pedir_login.dart';
import '../componentes/tons.dart';
import '../modelos/inscricao.dart';
import '../regras/bloco_inscricao.dart';
import '../regras/minhas_inscricoes.dart';
import '../regras/navegacao.dart';
import '../servicos/atividade_servico.dart';
import '../servicos/inscricao_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// As inscrições da pessoa, com o que falta fazer em cada uma (a versão de
/// celular de "Meus formulários" do site, com todas as inscrições).
class MinhasInscricoesTela extends StatefulWidget {
  const MinhasInscricoesTela({super.key});

  @override
  State<MinhasInscricoesTela> createState() => _MinhasInscricoesTelaState();
}

class _MinhasInscricoesTelaState extends State<MinhasInscricoesTela> {
  List<MinhaInscricao>? _lista;
  String? _erro;
  int? _listaDe;

  @override
  void initState() {
    super.initState();
    InscricaoServico.mudou.addListener(_carregar);
  }

  @override
  void dispose() {
    InscricaoServico.mudou.removeListener(_carregar);
    super.dispose();
  }

  Future<void> _carregar() async {
    if (!mounted || !context.read<Sessao>().logado) return;
    try {
      final lista = await InscricaoServico.minhas();
      if (mounted) {
        setState(() {
          _lista = lista;
          _erro = null;
        });
      }
    } on ErroAoCarregar catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    }
  }

  /// Entrou ou saiu da conta: a lista é de outra pessoa.
  void _conferirPessoa(int? id) {
    if (id == _listaDe) return;
    _listaDe = id;
    _lista = null;
    _erro = null;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _carregar());
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<Sessao>().usuario;
    _conferirPessoa(usuario?.id);
    if (usuario == null) {
      return const PedirLogin(
        icone: Icons.assignment_outlined,
        titulo: 'Suas inscrições',
        texto:
            'Entre na sua conta para acompanhar suas inscrições, '
            'responder os formulários e ver os prazos.',
        voltar: '/inscricoes',
      );
    }

    final lista = _lista;
    final hoje = DateTime.now();
    final grupos = lista == null ? null : agruparInscricoes(lista);

    return RefreshIndicator(
      color: Cores.azul,
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          const TituloDaTela(
            'Minhas inscrições',
            apoio:
                'O formulário de cada atividade em que você foi sorteado ou '
                'indicado, e a situação das outras inscrições.',
          ),
          const SizedBox(height: 16),
          if (lista == null && _erro == null)
            const Carregando('Carregando suas inscrições...')
          else if (lista == null)
            Aviso(
              titulo: 'Não foi possível carregar',
              texto: _erro!,
              botao: 'Tentar de novo',
              aoTocar: () {
                setState(() => _erro = null);
                _carregar();
              },
            )
          else if (grupos!.vazio)
            Aviso(
              titulo: 'Nenhuma inscrição por enquanto.',
              texto:
                  'Quando você se inscrever em um acampamento ou evento, '
                  'ele aparece aqui com o que falta fazer.',
              botao: 'Ver as atividades',
              aoTocar: () => context.go('/'),
            )
          else ...[
            if (grupos.paraResponder.isNotEmpty) ...[
              _TituloDoGrupo('Para responder', grupos.paraResponder.length),
              for (final i in grupos.paraResponder)
                _CartaoParaResponder(i, hoje: hoje),
            ],
            if (grupos.enviados.isNotEmpty) ...[
              _TituloDoGrupo('Já enviados', grupos.enviados.length),
              for (final i in grupos.enviados) _CartaoEnviado(i),
            ],
            if (grupos.outras.isNotEmpty) ...[
              _TituloDoGrupo(
                // Sem formulário nenhum, "Outras" não tem com o que comparar.
                grupos.paraResponder.isEmpty && grupos.enviados.isEmpty
                    ? 'Suas inscrições'
                    : 'Outras inscrições',
                grupos.outras.length,
              ),
              for (final i in grupos.outras) _CartaoOutra(i),
            ],
          ],
        ],
      ),
    );
  }
}

class _TituloDoGrupo extends StatelessWidget {
  const _TituloDoGrupo(this.titulo, this.quantos);

  final String titulo;
  final int quantos;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
      child: Row(
        children: [
          Text(titulo, style: estiloTitulo(24)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: Cores.douradoSuave,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Cores.bordaSuave),
            ),
            child: Text(
              '$quantos',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Cores.ouroTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Moldura comum dos cartões: nome, categoria e etiqueta em cima; o resto embaixo.
class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.inscricao,
    required this.etiqueta,
    required this.filhos,
    this.destaque = false,
  });

  final MinhaInscricao inscricao;
  final Widget etiqueta;
  final List<Widget> filhos;

  /// Prazo urgente: borda dourada mais forte.
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final i = inscricao;
    final sub = [
      i.atividadeTipo ?? '',
      i.atividadeCategoria ?? '',
      if (i.tipo.isNotEmpty) i.tipo,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Cores.pergaminho,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: destaque ? Cores.ouro : Cores.bordaSuave,
          width: destaque ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            i.atividadeNome ?? 'Atividade',
            style: estiloTitulo(
              23,
              cor: Cores.tinta,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          if (sub.isNotEmpty)
            Text(
              sub,
              style: const TextStyle(fontSize: 14.5, color: Cores.tinta3),
            ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: etiqueta),
          for (final f in filhos) ...[const SizedBox(height: 10), f],
        ],
      ),
    );
  }
}

const _linha = TextStyle(
  fontSize: 15.5,
  height: 1.35,
  color: Color(0xFF2B3045),
);

class _CartaoParaResponder extends StatelessWidget {
  const _CartaoParaResponder(this.inscricao, {required this.hoje});

  final MinhaInscricao inscricao;
  final DateTime hoje;

  @override
  Widget build(BuildContext context) {
    final i = inscricao;
    final correcao = correcaoPedida(i);
    final urgente = prazoUrgente(i, hoje);
    return _Cartao(
      inscricao: i,
      destaque: urgente,
      etiqueta: Pilula(i.status, correcao ? Tom.espera : Tom.ok),
      filhos: [
        Text(
          textoDoPrazo(i, hoje),
          style: _linha.copyWith(
            fontWeight: FontWeight.w700,
            color: urgente ? const Color(0xFF842424) : Cores.azul,
          ),
        ),
        if (correcao && i.motivoOrganizacao != null)
          Text('A organização pediu: “${i.motivoOrganizacao}”', style: _linha),
        BotaoPrincipal(
          texto: correcao ? 'Corrigir respostas' : 'Responder',
          aoTocar: () => context.push('/formulario/${i.id}'),
        ),
      ],
    );
  }
}

class _CartaoEnviado extends StatelessWidget {
  const _CartaoEnviado(this.inscricao);

  final MinhaInscricao inscricao;

  @override
  Widget build(BuildContext context) {
    final i = inscricao;
    final aviso = avisoDoCartao(i);
    return _Cartao(
      inscricao: i,
      etiqueta: const Pilula('Enviado', Tom.ok),
      filhos: [
        FaixaDeAviso(
          tom: aviso.tom,
          antes: aviso.antes,
          forte: aviso.forte,
          depois: aviso.depois,
        ),
        BotaoSecundario(
          texto: 'Ver respostas',
          aoTocar: () => context.push('/formulario/${i.id}'),
        ),
      ],
    );
  }
}

class _CartaoOutra extends StatelessWidget {
  const _CartaoOutra(this.inscricao);

  final MinhaInscricao inscricao;

  @override
  Widget build(BuildContext context) {
    final i = inscricao;
    final aviso = avisoDoCartao(i);
    return _Cartao(
      inscricao: i,
      etiqueta: Pilula(i.naoSorteado ? 'Não sorteado' : i.status, aviso.tom),
      filhos: [
        FaixaDeAviso(
          tom: aviso.tom,
          antes: aviso.antes,
          forte: aviso.forte,
          depois: aviso.depois,
        ),
        if (i.atividadeId != null)
          BotaoSecundario(
            texto: 'Ver a atividade',
            aoTocar: () => context.go(telaDaAtividade(i.atividadeId!)),
          ),
      ],
    );
  }
}
