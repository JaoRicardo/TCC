import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema.dart';

/// Aplica uma máscara (ex.: mascaraCpf) enquanto a pessoa digita.
class FormatadorMascara extends TextInputFormatter {
  FormatadorMascara(this.mascara);

  final String Function(String) mascara;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    final texto = mascara(novo.text);
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// Campo com o rótulo em cima, como nos formulários do site.
/// Com [senha], esconde o texto e mostra o botão "Mostrar"/"Ocultar".
class CampoTexto extends StatefulWidget {
  const CampoTexto({
    super.key,
    required this.rotulo,
    required this.controle,
    this.dica,
    this.ajuda,
    this.comErro = false,
    this.teclado,
    this.mascara,
    this.senha = false,
    this.autofill,
    this.acao = TextInputAction.next,
    this.aoMudar,
    this.aoConfirmar,
    this.habilitado = true,
    this.maiusculas = TextCapitalization.none,
  });

  final String rotulo;
  final TextEditingController controle;

  /// Texto cinza dentro do campo vazio (ex.: 000.000.000-00).
  final String? dica;

  /// Texto pequeno embaixo do campo (ex.: "Pelo menos 6 caracteres").
  final String? ajuda;
  final bool comErro;
  final TextInputType? teclado;
  final String Function(String)? mascara;
  final bool senha;
  final Iterable<String>? autofill;
  final TextInputAction acao;
  final ValueChanged<String>? aoMudar;
  final ValueChanged<String>? aoConfirmar;
  final bool habilitado;
  final TextCapitalization maiusculas;

  @override
  State<CampoTexto> createState() => _CampoTextoState();
}

class _CampoTextoState extends State<CampoTexto> {
  bool _mostrar = false;

  @override
  Widget build(BuildContext context) {
    final escondido = widget.senha && !_mostrar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Rotulo(widget.rotulo),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controle,
          enabled: widget.habilitado,
          obscureText: escondido,
          enableSuggestions: !widget.senha,
          autocorrect: !widget.senha,
          keyboardType: widget.teclado,
          textInputAction: widget.acao,
          textCapitalization: widget.maiusculas,
          autofillHints: widget.autofill,
          inputFormatters: [
            if (widget.mascara != null) FormatadorMascara(widget.mascara!),
          ],
          onChanged: widget.aoMudar,
          onSubmitted: widget.aoConfirmar,
          style: const TextStyle(fontSize: 18, color: Cores.tinta),
          decoration: InputDecoration(
            hintText: widget.dica,
            // errorText vazio só pinta a borda de vermelho; a mensagem fica na CaixaErro.
            errorText: widget.comErro ? '' : null,
            errorStyle: const TextStyle(height: 0, fontSize: 0),
            suffixIcon: widget.senha
                ? Padding(
                    padding: const EdgeInsets.only(right: 6),
                    // Fora da ordem de foco: o "próximo" do teclado vai para o
                    // campo seguinte, não para este botão.
                    child: ExcludeFocus(
                      child: TextButton(
                        onPressed: () => setState(() => _mostrar = !_mostrar),
                        style: TextButton.styleFrom(
                          backgroundColor: Cores.botaoMostrar,
                          foregroundColor: Cores.azul,
                          textStyle: const TextStyle(
                            fontFamily: Fontes.texto,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(_mostrar ? 'Ocultar' : 'Mostrar'),
                      ),
                    ),
                  )
                : null,
          ),
        ),
        if (widget.ajuda != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.ajuda!,
            // Com erro, o texto de ajuda é a explicação do erro: em vermelho.
            style: TextStyle(
              fontSize: 14,
              color: widget.comErro ? Cores.erroTexto : Cores.dica,
            ),
          ),
        ],
      ],
    );
  }
}

class Rotulo extends StatelessWidget {
  const Rotulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: Cores.tinta,
    ),
  );
}

/// Caixa vermelha com o "!" — a mensagem de erro da tela.
class CaixaErro extends StatelessWidget {
  const CaixaErro(this.mensagem, {super.key});

  final String mensagem;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Cores.erroFundo,
          border: Border.all(color: Cores.erroBorda),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Cores.erroTexto,
                shape: BoxShape.circle,
              ),
              child: const Text(
                '!',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(
                  color: Cores.erroTexto,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opções lado a lado (ex.: Masculino / Feminino), como os botões do site.
class OpcoesLadoALado extends StatelessWidget {
  const OpcoesLadoALado({
    super.key,
    required this.opcoes,
    required this.selecionada,
    required this.aoEscolher,
    this.comErro = false,
  });

  /// valor → rótulo
  final Map<String, String> opcoes;
  final String? selecionada;
  final ValueChanged<String> aoEscolher;
  final bool comErro;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final opcao in opcoes.entries) ...[
          if (opcao.key != opcoes.keys.first) const SizedBox(width: 10),
          Expanded(
            child: _Opcao(
              rotulo: opcao.value,
              marcada: opcao.key == selecionada,
              comErro: comErro,
              aoTocar: () => aoEscolher(opcao.key),
            ),
          ),
        ],
      ],
    );
  }
}

class _Opcao extends StatelessWidget {
  const _Opcao({
    required this.rotulo,
    required this.marcada,
    required this.comErro,
    required this.aoTocar,
  });

  final String rotulo;
  final bool marcada;
  final bool comErro;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: marcada,
      button: true,
      child: Material(
        color: marcada ? Cores.azul : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: marcada
                ? Cores.azul
                : (comErro ? Cores.vermelho : Cores.campoBorda),
            width: comErro && !marcada ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: aoTocar,
          child: SizedBox(
            height: 54,
            child: Center(
              child: Text(
                rotulo,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: marcada ? Colors.white : Cores.tinta,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
