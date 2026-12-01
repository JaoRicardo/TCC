import 'package:flutter/material.dart';

import '../tema.dart';

/// Cabeçalho das abas: o banner da comunidade (como o CabecalhoSite do site)
/// com o filete dourado embaixo.
class Cabecalho extends StatelessWidget implements PreferredSizeWidget {
  const Cabecalho({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      title: Image.asset(
        'assets/imagens/banner.png',
        height: 46,
        semanticLabel: 'Comunidade São Miguel Arcanjo',
      ),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(2),
        child: SizedBox(
          height: 2,
          width: double.infinity,
          child: ColoredBox(color: Cores.ouro),
        ),
      ),
    );
  }
}

/// Título de uma tela/aba (Cormorant), com um texto de apoio opcional.
class TituloDaTela extends StatelessWidget {
  const TituloDaTela(this.titulo, {super.key, this.apoio});

  final String titulo;
  final String? apoio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: estiloTitulo(32)),
        if (apoio != null) ...[
          const SizedBox(height: 4),
          Text(
            apoio!,
            style: const TextStyle(fontSize: 16, color: Cores.tinta3),
          ),
        ],
      ],
    );
  }
}
