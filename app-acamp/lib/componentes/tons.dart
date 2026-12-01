import 'package:flutter/material.dart';

import '../regras/bloco_inscricao.dart';
import '../tema.dart';

/// As cores de cada tom (classes t-ok, t-espera… do site).
class CoresDoTom {
  const CoresDoTom(this.texto, this.fundo, this.borda, this.ponto, this.faixa);

  final Color texto;
  final Color fundo;
  final Color borda;
  final Color ponto;

  /// A faixa no alto do bloco "Sua inscrição".
  final Gradient faixa;

  static CoresDoTom de(Tom tom) => switch (tom) {
    Tom.ok => const CoresDoTom(
      Color(0xFF1B5236),
      Color(0xFFE4F1E8),
      Color(0xFFB9D9C4),
      Color(0xFF2E7D4F),
      LinearGradient(colors: [Color(0xFF2E7D4F), Color(0xFF2E7D4F)]),
    ),
    Tom.espera => const CoresDoTom(
      Color(0xFF6A480C),
      Color(0xFFFBF0D6),
      Color(0xFFEBD39C),
      Color(0xFFC08A1E),
      LinearGradient(colors: [Color(0xFFC08A1E), Color(0xFFC08A1E)]),
    ),
    Tom.cancel => const CoresDoTom(
      Color(0xFF842424),
      Color(0xFFF6E2DF),
      Color(0xFFE6BDB6),
      Color(0xFFB33A3A),
      LinearGradient(colors: [Cores.vermelho, Cores.vermelho]),
    ),
    Tom.pend => const CoresDoTom(
      Color(0xFF21376A),
      Color(0xFFE6EBF5),
      Color(0xFFC4CFE6),
      Color(0xFF3C5AA0),
      LinearGradient(colors: [Color(0xFF3C5AA0), Color(0xFF3C5AA0)]),
    ),
    Tom.cinza => const CoresDoTom(
      Cores.tinta3,
      Color(0xFFEFEBE1),
      Cores.bordaSuave,
      Color(0xFF8A8C99),
      LinearGradient(colors: [Color(0xFF8A8C99), Color(0xFF8A8C99)]),
    ),
    Tom.neutro => const CoresDoTom(
      Cores.azul,
      Cores.douradoSuave,
      Cores.bordaSuave,
      Cores.ouro,
      LinearGradient(
        colors: [Cores.azul, Color(0xFF1F6B6E), Cores.ouro, Cores.vermelho],
        stops: [0, 0.4, 0.7, 1],
      ),
    ),
  };
}

/// Pílula com o ponto colorido ("● Sorteado(a)", "● Não pago").
class Pilula extends StatelessWidget {
  const Pilula(this.texto, this.tom, {super.key});

  final String texto;
  final Tom tom;

  @override
  Widget build(BuildContext context) {
    final c = CoresDoTom.de(tom);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.fundo,
        border: Border.all(color: c.borda),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c.ponto, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: c.texto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A faixa colorida com o aviso da inscrição (cartão do Início, Minhas inscrições).
class FaixaDeAviso extends StatelessWidget {
  const FaixaDeAviso({
    super.key,
    required this.tom,
    required this.forte,
    this.antes = '',
    this.depois = '',
  });

  final Tom tom;
  final String antes;
  final String forte;
  final String depois;

  @override
  Widget build(BuildContext context) {
    final c = CoresDoTom.de(tom);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: c.fundo,
        border: Border.all(color: c.borda),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c.ponto, shape: BoxShape.circle),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: antes,
                children: [
                  TextSpan(
                    text: forte,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: depois),
                ],
              ),
              style: TextStyle(fontSize: 15, height: 1.3, color: c.texto),
            ),
          ),
        ],
      ),
    );
  }
}
