import 'package:flutter/material.dart';

import '../tema.dart';

/// Moldura das telas de acesso (entrar, criar conta, criar senha): o vitral
/// azul com o logo em cima e o cartão com o formulário embaixo — a versão de
/// celular do AcessoLayout do site.
class MolduraAcesso extends StatelessWidget {
  const MolduraAcesso({
    super.key,
    required this.filho,
    this.aoVoltar,
    this.textoVoltar = 'Voltar',
  });

  final Widget filho;

  /// null = sem botão de voltar (ex.: criar a senha é obrigatório).
  final VoidCallback? aoVoltar;
  final String textoVoltar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            _Vitral(aoVoltar: aoVoltar, textoVoltar: textoVoltar),
            Transform.translate(
              // O cartão sobe um pouco por cima do vitral.
              offset: const Offset(0, -28),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                  decoration: BoxDecoration(
                    color: Cores.pergaminho,
                    border: Border.all(color: Cores.borda),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x221B2F5E),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: filho,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Vitral extends StatelessWidget {
  const _Vitral({required this.aoVoltar, required this.textoVoltar});

  final VoidCallback? aoVoltar;
  final String textoVoltar;

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(8, topo + 4, 8, 48),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Cores.azulClaro, Cores.azul, Cores.azulNoite],
          stops: [0, 0.48, 1],
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: aoVoltar == null
                  ? null
                  : TextButton.icon(
                      onPressed: aoVoltar,
                      icon: const Icon(Icons.arrow_back, size: 20),
                      label: Text(textoVoltar),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFE2CE8A),
                        textStyle: const TextStyle(
                          fontFamily: Fontes.texto,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),
          ),
          // O arco com o logo, como no painel de vitral do site.
          Container(
            width: 170,
            height: 190,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xCCE2CE8A)),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(85),
                bottom: Radius.circular(8),
              ),
              gradient: const RadialGradient(
                colors: [Color(0x40E2CE8A), Color(0x8C0F1D3D)],
                stops: [0, 0.72],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 4),
            child: Image.asset(
              'assets/imagens/logo-asas.png',
              semanticLabel:
                  'Comunidade São Miguel Arcanjo — Primavera do Leste',
            ),
          ),
        ],
      ),
    );
  }
}

/// Título das telas de acesso, com o filete dourado embaixo.
class TitulosAcesso extends StatelessWidget {
  const TitulosAcesso({
    super.key,
    required this.titulo,
    required this.subtitulo,
    this.sobretitulo,
  });

  final String titulo;
  final String subtitulo;
  final String? sobretitulo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sobretitulo != null) ...[
          Text(
            sobretitulo!.toUpperCase(),
            style: const TextStyle(
              fontSize: 13,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: Cores.ouroTexto,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          titulo,
          style: estiloTitulo(38).copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          subtitulo,
          style: const TextStyle(
            fontSize: 17,
            height: 1.45,
            color: Cores.tinta3,
          ),
        ),
        const SizedBox(height: 10),
        const Filete(),
      ],
    );
  }
}

/// Linha dourada com o losango (o "filete" do site).
class Filete extends StatelessWidget {
  const Filete({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 28, height: 1, color: Cores.ouro),
        const SizedBox(width: 8),
        Transform.rotate(
          angle: 0.785398, // 45°
          child: Container(width: 6, height: 6, color: Cores.ouro),
        ),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: Cores.bordaSuave)),
      ],
    );
  }
}
