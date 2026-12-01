import 'package:flutter/material.dart';

import '../tema.dart';
import 'botoes.dart';

/// Carregando: o círculo dourado com um texto.
class Carregando extends StatelessWidget {
  const Carregando(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3, color: Cores.ouro),
          ),
          const SizedBox(height: 14),
          Text(
            texto,
            style: const TextStyle(fontSize: 16, color: Cores.tinta3),
          ),
        ],
      ),
    );
  }
}

/// Mensagem no meio da tela (lista vazia, erro), com o logo no arco e,
/// opcionalmente, um botão.
class Aviso extends StatelessWidget {
  const Aviso({
    super.key,
    required this.titulo,
    required this.texto,
    this.botao,
    this.aoTocar,
  });

  final String titulo;
  final String texto;
  final String? botao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 110,
              height: 120,
              padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(55),
                  bottom: Radius.circular(6),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Cores.azulClaro, Cores.azulNoite],
                ),
              ),
              child: Image.asset('assets/imagens/logo-asas.png'),
            ),
          ),
          const SizedBox(height: 16),
          Text(titulo, textAlign: TextAlign.center, style: estiloTitulo(26)),
          const SizedBox(height: 6),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.4,
              color: Cores.tinta3,
            ),
          ),
          if (botao != null) ...[
            const SizedBox(height: 18),
            BotaoSecundario(texto: botao!, aoTocar: aoTocar),
          ],
        ],
      ),
    );
  }
}
