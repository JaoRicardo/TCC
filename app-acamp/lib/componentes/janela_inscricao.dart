import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modelos/atividade.dart';
import '../regras/bloco_inscricao.dart';
import '../regras/datas.dart';
import '../regras/detalhes_atividade.dart';
import '../regras/mascaras.dart';
import '../servicos/inscricao_servico.dart';
import '../sessao.dart';
import '../tema.dart';
import 'botoes.dart';
import 'campos.dart';

/// Abre "Confirmar inscrição" e devolve o aviso a mostrar se a pessoa se
/// inscreveu (null = cancelou).
Future<String?> abrirJanelaDeInscricao(
  BuildContext context, {
  required Atividade atividade,
  required Trilha trilha,
}) {
  return showModalBottomSheet<String>(
    context: context,
    // Por cima da barra de abas (senão ela tapa o botão "Confirmar").
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Cores.pergaminho,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) =>
        _JanelaDeInscricao(atividade: atividade, trilha: trilha),
  );
}

class _JanelaDeInscricao extends StatefulWidget {
  const _JanelaDeInscricao({required this.atividade, required this.trilha});

  final Atividade atividade;
  final Trilha trilha;

  @override
  State<_JanelaDeInscricao> createState() => _JanelaDeInscricaoState();
}

class _JanelaDeInscricaoState extends State<_JanelaDeInscricao> {
  final _cpf = TextEditingController();
  final _cep = TextEditingController();
  final _cidade = TextEditingController();
  bool _enviando = false;
  String? _erro;

  @override
  void dispose() {
    _cpf.dispose();
    _cep.dispose();
    _cidade.dispose();
    super.dispose();
  }

  PedidosDaJanela get _pedidos {
    final usuario = context.read<Sessao>().usuario;
    return pedidosDaJanela(
      atividade: widget.atividade,
      trilha: widget.trilha,
      estadoCivil: usuario?.estadoCivil,
      temCidade: (usuario?.cidade ?? '').isNotEmpty,
    );
  }

  bool get _completo {
    final p = _pedidos;
    if (p.conjuge && soDigitos(_cpf.text).length != 11) return false;
    if (p.endereco &&
        (_cidade.text.trim().isEmpty || soDigitos(_cep.text).length != 8)) {
      return false;
    }
    return true;
  }

  Future<void> _confirmar() async {
    if (!_completo || _enviando) return;
    final p = _pedidos;
    final sessao = context.read<Sessao>();
    final navegador = Navigator.of(context);
    setState(() {
      _enviando = true;
      _erro = null;
    });
    final resultado = await InscricaoServico.inscrever(
      widget.atividade.id,
      widget.trilha,
      cpfConjuge: p.conjuge ? soDigitos(_cpf.text) : null,
      cidade: p.endereco ? _cidade.text.trim() : null,
      cep: p.endereco ? soDigitos(_cep.text) : null,
    );
    if (!mounted) return;
    if (!resultado.ok) {
      setState(() {
        _enviando = false;
        _erro = resultado.erro;
      });
      return;
    }
    // A cidade nova fica no cadastro: a próxima inscrição não pede de novo.
    if (p.endereco) await sessao.recarregarUsuario();
    navegador.pop(
      avisoDepoisDeInscrever(resultado.status, evento: widget.atividade.evento),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.atividade;
    final p = _pedidos;
    final casais = a.soCasais || a.publicoAlvo == 'Casais';
    final datas = a.inicio == null
        ? ''
        : periodoPorExtenso(a.inicio!, a.fim ?? a.inicio!);
    final erroNoCpf =
        _erro != null &&
        p.conjuge &&
        RegExp('cpf|cônjuge', caseSensitive: false).hasMatch(_erro!);

    return Padding(
      // Sobe junto com o teclado.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Cores.borda,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Confirmar inscrição', style: estiloTitulo(30)),
            const SizedBox(height: 12),
            if (_erro != null) ...[
              CaixaErro('Não foi possível confirmar a inscrição. $_erro'),
              const SizedBox(height: 12),
            ],
            // A atividade e como a pessoa vai participar.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Cores.douradoSuave,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Cores.bordaSuave),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.nome,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Cores.tinta,
                          ),
                        ),
                        Text(
                          [
                            datas,
                            a.local ?? '',
                          ].where((s) => s.isNotEmpty).join(' · '),
                          style: const TextStyle(
                            fontSize: 14.5,
                            color: Cores.tinta3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Cores.azul,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      nomeDaTrilha(widget.trilha),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.trilha == Trilha.servo) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6EBF5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFC4CFE6)),
                ),
                child: const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'O que é servir: ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text:
                            'fazer parte da equipe que prepara e cuida do '
                            'acampamento, em setores como cozinha, música e apoio. '
                            'A coordenação define o setor de cada servo(a).',
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    color: Color(0xFF21376A),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              fraseDaJanela(a, widget.trilha),
              style: const TextStyle(
                fontSize: 16.5,
                height: 1.4,
                color: Color(0xFF2B3045),
              ),
            ),
            if (p.conjuge) ...[
              const SizedBox(height: 16),
              CampoTexto(
                rotulo: 'CPF do cônjuge',
                controle: _cpf,
                dica: '000.000.000-00',
                teclado: TextInputType.number,
                mascara: mascaraCpf,
                comErro: erroNoCpf,
                acao: p.endereco ? TextInputAction.next : TextInputAction.done,
                aoMudar: (_) => setState(() {}),
                ajuda: casais && widget.trilha != Trilha.servo
                    ? 'No acampamento de Casais, vocês se inscrevem juntos: '
                          'seu cônjuge recebe um aviso para confirmar. '
                          'Seu cônjuge precisa ter uma conta.'
                    : 'Como você é casado(a) ou vive em união estável, '
                          'informe o CPF do cônjuge. '
                          'Seu cônjuge precisa ter uma conta.',
              ),
            ],
            if (p.endereco) ...[
              const SizedBox(height: 18),
              const Text(
                'Onde você mora',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Cores.azul,
                ),
              ),
              const Text(
                'A cidade e o CEP ficam salvos no seu cadastro.',
                style: TextStyle(fontSize: 14.5, color: Cores.tinta3),
              ),
              const SizedBox(height: 10),
              CampoTexto(
                rotulo: 'CEP',
                controle: _cep,
                dica: '00000-000',
                teclado: TextInputType.number,
                mascara: mascaraCep,
                autofill: const [AutofillHints.postalCode],
                aoMudar: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              CampoTexto(
                rotulo: 'Cidade',
                controle: _cidade,
                maiusculas: TextCapitalization.sentences,
                autofill: const [AutofillHints.addressCity],
                acao: TextInputAction.done,
                aoMudar: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 22),
            BotaoPrincipal(
              texto: 'Confirmar inscrição',
              textoCarregando: 'Processando…',
              carregando: _enviando,
              aoTocar: _completo ? _confirmar : null,
            ),
            const SizedBox(height: 10),
            BotaoSecundario(
              texto: 'Cancelar',
              aoTocar: _enviando ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
