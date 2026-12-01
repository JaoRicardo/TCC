import 'package:flutter/material.dart';

import '../config.dart';
import '../tema.dart';

/// A capa da atividade recortada em arco (como as janelas de vitral do site).
/// Sem capa, ou se ela não carregar, mostra o vitral azul com o logo.
class ImagemEmArco extends StatelessWidget {
  const ImagemEmArco({
    super.key,
    required this.caminho,
    this.altura = 190,
    this.alturaDoArco = 90,
    this.sobreposto,
  });

  /// Caminho da imagem na API (/uploads/...), ou null.
  final String? caminho;
  final double altura;

  /// Quanto a curva do arco desce (o raio vertical).
  final double alturaDoArco;

  /// O que fica por cima, embaixo da imagem (etiquetas, selo).
  final Widget? sobreposto;

  @override
  Widget build(BuildContext context) {
    final url = urlDoArquivo(caminho);
    return LayoutBuilder(
      builder: (context, limites) {
        final raio = Radius.elliptical(limites.maxWidth / 2, alturaDoArco);
        return ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: raio,
            topRight: raio,
            bottomLeft: const Radius.circular(6),
            bottomRight: const Radius.circular(6),
          ),
          child: SizedBox(
            height: altura,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (url == null)
                  const _Vitral()
                else
                  Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (context, erro, pilha) => const _Vitral(),
                    loadingBuilder: (context, filho, progresso) =>
                        progresso == null ? filho : const _Vitral(),
                  ),
                // Moldura dourada fina por dentro do arco.
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.only(
                      topLeft: raio,
                      topRight: raio,
                    ),
                    border: Border.all(
                      color: const Color(0x99E2CE8A),
                      width: 1.5,
                    ),
                  ),
                ),
                if (sobreposto != null)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: sobreposto!,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Vitral extends StatelessWidget {
  const _Vitral();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Cores.azulClaro, Cores.azul, Cores.azulNoite],
          stops: [0, 0.48, 1],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(40, 24, 40, 40),
      child: Image.asset('assets/imagens/logo-asas.png', fit: BoxFit.contain),
    );
  }
}
