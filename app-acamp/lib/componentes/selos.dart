import 'package:flutter/material.dart';

import '../regras/fase_atividade.dart';
import '../tema.dart';

/// Selo da fase da atividade ("Inscrições abertas", "Em breve"…), com as
/// cores do SeloFase do site: fundo sólido e sombra, legível em foto ou vitral.
class SeloFase extends StatelessWidget {
  const SeloFase(this.fase, {super.key});

  final Fase fase;

  @override
  Widget build(BuildContext context) {
    final (fundo, texto, borda, ponto) = switch (fase) {
      Fase.emBreve => (
        Cores.pergaminho,
        Cores.azul,
        const Color(0xFFC9CFDE),
        null,
      ),
      Fase.abertas => (
        const Color(0xFFE2CE8A),
        Cores.azulNoite,
        const Color(0xFFFFF3C8),
        const Color(0xFF1F6B3F),
      ),
      Fase.aguardandoSorteio => (
        const Color(0xFFE6EBF5),
        const Color(0xFF21376A),
        const Color(0xFFAFBEDD),
        null,
      ),
      Fase.inscricoesEncerradas || Fase.encerrado => (
        const Color(0xFFF1ECE0),
        const Color(0xFF3D4152),
        const Color(0xFFCDBE92),
        null,
      ),
      Fase.acontecendo => (
        const Color(0xFF1F6B3F),
        Colors.white,
        const Color(0xFFA8D5B6),
        Colors.white,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fundo,
        border: Border.all(color: borda),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x590F1D3D),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ponto != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: ponto, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              textoDaFase[fase]!.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: texto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta pequena e arredondada ("ACAMPAMENTO", "EVENTO", categoria).
class Etiqueta extends StatelessWidget {
  const Etiqueta(
    this.texto, {
    super.key,
    required this.fundo,
    required this.borda,
  });

  /// Azul com borda dourada: acampamento.
  const Etiqueta.acampamento({super.key})
    : texto = 'Acampamento',
      fundo = Cores.azul,
      borda = Cores.ouro;

  /// Vermelho: evento.
  const Etiqueta.evento({super.key})
    : texto = 'Evento',
      fundo = Cores.vermelho,
      borda = const Color(0xFFD9A9A0);

  /// Categoria, transparente sobre o vitral.
  const Etiqueta.categoria(this.texto, {super.key})
    : fundo = const Color(0x1FFFFDF8),
      borda = const Color(0x99E2CE8A);

  final String texto;
  final Color fundo;
  final Color borda;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fundo,
        border: Border.all(color: borda),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: Cores.pergaminho,
        ),
      ),
    );
  }
}
