import 'package:flutter/material.dart';

import '../modelos/atividade.dart';
import '../regras/datas.dart';
import '../regras/faixa_etaria.dart';
import '../regras/fase_atividade.dart';
import '../regras/minhas_inscricoes.dart';
import '../tema.dart';
import 'imagem_em_arco.dart';
import 'moldura_acesso.dart';
import 'selos.dart';
import 'tons.dart';

/// Cartão de uma atividade no Início: capa em arco, tipo e fase, nome,
/// "Acontece…", público/idade/local e os botões.
class CartaoAtividade extends StatelessWidget {
  const CartaoAtividade({
    super.key,
    required this.atividade,
    required this.agora,
    required this.aoAbrir,
    required this.aoInscrever,
    this.aviso,
  });

  final Atividade atividade;

  /// A situação da inscrição da pessoa nesta atividade (null = não inscrita).
  final AvisoDoCartao? aviso;
  final DateTime agora;
  final VoidCallback aoAbrir;
  final VoidCallback aoInscrever;

  @override
  Widget build(BuildContext context) {
    final a = atividade;
    final fase = faseDaAtividade(a.datas, agora);
    final servosAte = servosAbertosAte(a.datas, fase, agora);
    final idade = a.evento ? textoDaFaixa(a.idadeMinima, a.idadeMaxima) : '';
    final dados = <(String, String)>[
      if (a.publico != null) ('Público', a.publico!),
      if (idade.isNotEmpty) ('Idade', idade),
      if (a.local != null) ('Local', a.local!),
    ];

    return Material(
      color: Cores.pergaminho,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Cores.bordaSuave),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoAbrir,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ImagemEmArco(
                caminho: a.imagem,
                // Quebra a linha quando o tipo e o selo não cabem lado a lado.
                sobreposto: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    a.acampamento
                        ? const Etiqueta.acampamento()
                        : const Etiqueta.evento(),
                    SeloFase(fase),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.nome,
                      style: estiloTitulo(
                        25,
                        cor: Cores.tinta,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Filete(),
                    const SizedBox(height: 10),
                    Text(
                      fraseAcontece(a.datas, fase, agora),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Cores.azul,
                      ),
                    ),
                    for (final (rotulo, valor) in dados) ...[
                      const SizedBox(height: 8),
                      _Dado(rotulo, valor),
                    ],
                    if (servosAte != null) ...[
                      const SizedBox(height: 10),
                      LinhaServos(servosAte),
                    ],
                    if (aviso != null) ...[
                      const SizedBox(height: 12),
                      FaixaDeAviso(
                        tom: aviso!.tom,
                        antes: aviso!.antes,
                        forte: aviso!.forte,
                        depois: aviso!.depois,
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _BotaoPilula(
                            texto: 'Ver detalhes',
                            ouro: false,
                            aoTocar: aoAbrir,
                          ),
                        ),
                        // Segue as datas, não o selo: o servo pode estar
                        // aberto com o selo em outra fase.
                        if (algumaInscricaoAberta(a.datas, agora) &&
                            aviso == null) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: _BotaoPilula(
                              texto: 'Inscrever-se',
                              ouro: true,
                              aoTocar: aoInscrever,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Inscrições para servos abertas até 20/12", com o losango dourado.
class LinhaServos extends StatelessWidget {
  const LinhaServos(this.ate, {super.key, this.claro = false});

  final DateTime ate;

  /// Texto claro (sobre o vitral azul).
  final bool claro;

  @override
  Widget build(BuildContext context) {
    final cor = claro ? Cores.pergaminho : const Color(0xFF2B3045);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 8),
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(width: 7, height: 7, color: Cores.ouro),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'Inscrições para servos abertas até ',
              children: [
                TextSpan(
                  text: diaMes(ate),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: TextStyle(fontSize: 15, height: 1.35, color: cor),
          ),
        ),
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 70,
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              rotulo.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: Cores.ouroTexto,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            valor,
            style: const TextStyle(fontSize: 16, color: Color(0xFF2B3045)),
          ),
        ),
      ],
    );
  }
}

/// Botões redondos do cartão: "Ver detalhes" (contorno azul) e
/// "Inscrever-se" (dourado).
class _BotaoPilula extends StatelessWidget {
  const _BotaoPilula({
    required this.texto,
    required this.ouro,
    required this.aoTocar,
  });

  final String texto;
  final bool ouro;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
      side: ouro
          ? const BorderSide(color: Cores.ouroBorda)
          : const BorderSide(color: Cores.azul, width: 1.5),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: forma,
        gradient: ouro
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Cores.ouroClaro, Cores.ouro],
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        shape: forma,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: SizedBox(
            height: 46,
            child: Center(
              child: Text(
                texto,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: ouro ? FontWeight.w700 : FontWeight.w600,
                  color: ouro ? Cores.azulNoite : Cores.azul,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
