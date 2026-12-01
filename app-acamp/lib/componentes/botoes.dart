import 'package:flutter/material.dart';

import '../tema.dart';

/// Botão dourado das ações principais ("Entrar", "Finalizar").
class BotaoPrincipal extends StatelessWidget {
  const BotaoPrincipal({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.carregando = false,
    this.textoCarregando = 'Carregando...',
  });

  final String texto;
  final VoidCallback? aoTocar;
  final bool carregando;
  final String textoCarregando;

  @override
  Widget build(BuildContext context) {
    final ativo = aoTocar != null && !carregando;
    return Opacity(
      opacity: ativo || carregando ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Cores.ouroClaro, Cores.ouro],
          ),
          border: Border.all(color: Cores.ouroBorda),
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(
              color: Color(0x667A6528),
              offset: Offset(0, 6),
              blurRadius: 16,
              spreadRadius: -8,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: ativo ? aoTocar : null,
            child: SizedBox(
              height: 56,
              child: Center(
                child: carregando
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Cores.azulNoite,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(textoCarregando, style: _estilo),
                        ],
                      )
                    : Text(texto, style: _estilo),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _estilo = TextStyle(
    fontFamily: Fontes.texto,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: Cores.azulNoite,
  );
}

/// Botão claro das ações de apoio ("← Voltar", "Cancelar").
class BotaoSecundario extends StatelessWidget {
  const BotaoSecundario({
    super.key,
    required this.texto,
    required this.aoTocar,
  });

  final String texto;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: OutlinedButton(
        onPressed: aoTocar,
        style: OutlinedButton.styleFrom(
          foregroundColor: Cores.azul,
          backgroundColor: Cores.pergaminho,
          side: const BorderSide(color: Cores.borda),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: Fontes.texto,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Text(texto),
      ),
    );
  }
}

/// Texto com um link no fim ("Ainda não tem conta? Registre-se aqui").
class TextoComLink extends StatelessWidget {
  const TextoComLink({
    super.key,
    required this.texto,
    required this.link,
    required this.aoTocar,
  });

  final String texto;
  final String link;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$texto ',
          style: const TextStyle(fontSize: 16, color: Cores.tinta3),
        ),
        InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              link,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Cores.azul,
                decoration: TextDecoration.underline,
                decorationColor: Cores.ouro,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
