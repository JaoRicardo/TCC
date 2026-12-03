import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../modelos/formulario.dart';
import '../regras/datas.dart';
import '../regras/formulario.dart';
import '../tema.dart';
import 'botoes.dart';

/// Um arquivo escolhido no aparelho (foto da câmera/galeria ou PDF).
class ArquivoEscolhido {
  const ArquivoEscolhido(this.caminho, this.nome, this.tamanho);

  final String caminho;
  final String nome;
  final int tamanho;
}

/// Envio de arquivo em andamento, ou que deu erro.
class EnvioDeArquivo {
  EnvioDeArquivo.enviando(this.arquivo)
    : enviando = true,
      mensagem = null,
      podeRepetir = false;

  EnvioDeArquivo.erro(this.arquivo, this.mensagem, {this.podeRepetir = false})
    : enviando = false;

  final ArquivoEscolhido arquivo;
  final bool enviando;
  final String? mensagem;

  /// Falhou por conexão: "Tentar de novo" manda o mesmo arquivo.
  final bool podeRepetir;
}

/// Uma pergunta do formulário, com o campo certo para o tipo dela.
class PerguntaCampo extends StatefulWidget {
  const PerguntaCampo({
    super.key,
    required this.pergunta,
    required this.valor,
    required this.aoResponder,
    required this.aoEscolherArquivo,
    required this.aoRemoverArquivo,
    this.filha = false,
    this.comErro = false,
    this.corrigir = false,
    this.atualizada = false,
    this.arquivo,
    this.envio,
    this.arquivoEnviadoAgora = false,
  });

  final Pergunta pergunta;
  final String valor;
  final ValueChanged<String> aoResponder;
  final ValueChanged<ArquivoEscolhido> aoEscolherArquivo;
  final VoidCallback aoRemoverArquivo;

  /// Condicional: aparece recuada, com a linha dourada.
  final bool filha;
  final bool comErro;

  /// Marcada pela organização para corrigir…
  final bool corrigir;

  /// …e a pessoa já mudou a resposta.
  final bool atualizada;
  final ArquivoEnviado? arquivo;
  final EnvioDeArquivo? envio;
  final bool arquivoEnviadoAgora;

  @override
  State<PerguntaCampo> createState() => _PerguntaCampoState();
}

class _PerguntaCampoState extends State<PerguntaCampo> {
  late final _texto = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Pergunta get q => widget.pergunta;

  @override
  Widget build(BuildContext context) {
    final conteudo = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.corrigir) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: widget.atualizada
                    ? const Color(0xFFE4F1E8)
                    : const Color(0xFFF6E3B5),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                widget.atualizada
                    ? '✓ Resposta atualizada'
                    : 'Corrigir esta resposta',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: widget.atualizada
                      ? const Color(0xFF1B5236)
                      : const Color(0xFF6A480C),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Text.rich(
          TextSpan(
            text: q.texto,
            children: [
              if (!q.obrigatoria)
                const TextSpan(
                  text: ' (opcional)',
                  style: TextStyle(
                    fontWeight: FontWeight.w400,
                    color: Cores.tinta3,
                  ),
                ),
              // LGPD: a resposta só é guardada com autorização (pedida na Revisão).
              if (q.sensivel)
                const TextSpan(
                  text: '  · Dado sensível',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Cores.ouroTexto,
                  ),
                ),
            ],
          ),
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            color: Cores.tinta,
          ),
        ),
        const SizedBox(height: 8),
        _campo(context),
        if (widget.comErro) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.error, size: 18, color: Cores.erroTexto),
              const SizedBox(width: 6),
              Text(
                mensagemDeErro(q),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Cores.erroTexto,
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final destaque = widget.corrigir && !widget.atualizada;
    return Container(
      margin: EdgeInsets.only(left: widget.filha ? 12 : 0),
      padding: widget.filha || widget.corrigir
          ? const EdgeInsets.fromLTRB(12, 10, 10, 12)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: destaque ? const Color(0xFFFFF8E6) : null,
        borderRadius: widget.corrigir ? BorderRadius.circular(10) : null,
        border: widget.corrigir
            ? Border.all(
                color: destaque
                    ? const Color(0xFFEBD39C)
                    : const Color(0xFFB9D9C4),
              )
            : widget.filha
            ? const Border(left: BorderSide(color: Cores.ouro, width: 3))
            : null,
      ),
      child: conteudo,
    );
  }

  Widget _campo(BuildContext context) {
    switch (q.tipo) {
      case 'arquivo':
        return _CampoDeArquivo(
          arquivo: widget.arquivo,
          envio: widget.envio,
          enviadoAgora: widget.arquivoEnviadoAgora,
          obrigatoria: q.obrigatoria,
          comErro: widget.comErro,
          corrigir: widget.corrigir,
          aoEscolher: widget.aoEscolherArquivo,
          aoRemover: widget.aoRemoverArquivo,
        );
      case 'sim_nao':
        return _Pilulas(q, widget.valor, widget.comErro, widget.aoResponder);
      case 'unica_escolha':
      case 'multipla_escolha':
        return _Linhas(q, widget.valor, widget.comErro, widget.aoResponder);
      case 'lista_suspensa':
        return DropdownButtonFormField<String>(
          initialValue: q.opcoes.any((o) => '${o.id}' == widget.valor)
              ? widget.valor
              : null,
          hint: const Text('Escolha uma opção'),
          isExpanded: true,
          dropdownColor: Cores.pergaminho,
          style: const TextStyle(
            fontSize: 17,
            color: Cores.tinta,
            fontFamily: Fontes.texto,
          ),
          decoration: _decoracao(),
          items: [
            for (final o in q.opcoes)
              DropdownMenuItem(value: '${o.id}', child: Text(o.texto)),
          ],
          onChanged: (v) => widget.aoResponder(v ?? ''),
        );
      case 'data':
        return _CampoDeData(
          valor: widget.valor,
          comErro: widget.comErro,
          aoEscolher: widget.aoResponder,
        );
      default:
        final longo = q.tipo == 'texto';
        final numero = q.tipo == 'numero';
        final telefone = RegExp(
          'telefone|celular|whats',
          caseSensitive: false,
        ).hasMatch(q.texto);
        return TextField(
          controller: _texto,
          minLines: longo ? 3 : 1,
          maxLines: longo ? 6 : 1,
          maxLength: longo ? 2000 : null,
          keyboardType: numero
              ? const TextInputType.numberWithOptions(decimal: true)
              : telefone
              ? TextInputType.phone
              : longo
              ? TextInputType.multiline
              : TextInputType.text,
          inputFormatters: numero
              ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))]
              : null,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(fontSize: 17, color: Cores.tinta),
          decoration: _decoracao(),
          onChanged: widget.aoResponder,
        );
    }
  }

  InputDecoration _decoracao() => InputDecoration(
    errorText: widget.comErro ? '' : null,
    errorStyle: const TextStyle(height: 0, fontSize: 0),
    counterText: '',
  );
}

/// Sim / Não lado a lado.
class _Pilulas extends StatelessWidget {
  const _Pilulas(this.q, this.valor, this.comErro, this.aoResponder);

  final Pergunta q;
  final String valor;
  final bool comErro;
  final ValueChanged<String> aoResponder;

  @override
  Widget build(BuildContext context) {
    final marcada = marcadas(valor);
    return Row(
      children: [
        for (final o in q.opcoes) ...[
          if (o != q.opcoes.first) const SizedBox(width: 10),
          Expanded(
            child: _Opcao(
              texto: o.texto,
              marcada: marcada.contains(o.id),
              comErro: comErro,
              aoTocar: () => aoResponder('${o.id}'),
              centralizado: true,
            ),
          ),
        ],
      ],
    );
  }
}

/// Única ou múltipla escolha, uma opção por linha.
class _Linhas extends StatelessWidget {
  const _Linhas(this.q, this.valor, this.comErro, this.aoResponder);

  final Pergunta q;
  final String valor;
  final bool comErro;
  final ValueChanged<String> aoResponder;

  @override
  Widget build(BuildContext context) {
    final multipla = q.tipo == 'multipla_escolha';
    final marcada = marcadas(valor);
    return Column(
      children: [
        for (final o in q.opcoes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Opcao(
              texto: o.texto,
              marcada: marcada.contains(o.id),
              comErro: comErro,
              caixa: multipla,
              aoTocar: () => aoResponder(
                multipla ? alternarOpcao(valor, o.id) : '${o.id}',
              ),
            ),
          ),
      ],
    );
  }
}

class _Opcao extends StatelessWidget {
  const _Opcao({
    required this.texto,
    required this.marcada,
    required this.comErro,
    required this.aoTocar,
    this.caixa = false,
    this.centralizado = false,
  });

  final String texto;
  final bool marcada;
  final bool comErro;
  final VoidCallback aoTocar;

  /// Múltipla escolha: quadradinho com ✓ (senão, bolinha).
  final bool caixa;
  final bool centralizado;

  @override
  Widget build(BuildContext context) {
    final marca = Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: caixa ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: caixa ? BorderRadius.circular(5) : null,
        color: marcada ? Cores.azul : Colors.white,
        border: Border.all(
          color: marcada ? Cores.azul : Cores.campoBorda,
          width: 2,
        ),
      ),
      child: marcada
          ? Icon(
              caixa ? Icons.check : Icons.circle,
              size: caixa ? 16 : 8,
              color: Colors.white,
            )
          : null,
    );
    return Semantics(
      selected: marcada,
      button: true,
      child: Material(
        color: marcada ? Cores.douradoSuave : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: marcada
                ? Cores.azul
                : (comErro ? Cores.vermelho : Cores.campoBorda),
            width: marcada || comErro ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              mainAxisAlignment: centralizado
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                marca,
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: marcada ? FontWeight.w700 : FontWeight.w500,
                      color: Cores.tinta,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Data: abre o calendário; guarda aaaa-mm-dd (o formato do site).
class _CampoDeData extends StatelessWidget {
  const _CampoDeData({
    required this.valor,
    required this.comErro,
    required this.aoEscolher,
  });

  final String valor;
  final bool comErro;
  final ValueChanged<String> aoEscolher;

  Future<void> _escolher(BuildContext context) async {
    final atual = DateTime.tryParse(valor);
    final escolhida = await showDatePicker(
      context: context,
      initialDate: atual ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (escolhida == null) return;
    String p2(int x) => x.toString().padLeft(2, '0');
    aoEscolher('${escolhida.year}-${p2(escolhida.month)}-${p2(escolhida.day)}');
  }

  @override
  Widget build(BuildContext context) {
    final data = DateTime.tryParse(valor);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: comErro ? Cores.vermelho : Cores.campoBorda),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _escolher(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  data == null ? 'Escolher a data' : dataCompleta(data),
                  style: TextStyle(
                    fontSize: 17,
                    color: data == null ? const Color(0xFF8A8C99) : Cores.tinta,
                  ),
                ),
              ),
              const Icon(Icons.calendar_month, color: Cores.azul),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pergunta de arquivo: o arquivo sobe assim que é escolhido.
class _CampoDeArquivo extends StatelessWidget {
  const _CampoDeArquivo({
    required this.arquivo,
    required this.envio,
    required this.enviadoAgora,
    required this.obrigatoria,
    required this.comErro,
    required this.corrigir,
    required this.aoEscolher,
    required this.aoRemover,
  });

  final ArquivoEnviado? arquivo;
  final EnvioDeArquivo? envio;
  final bool enviadoAgora;
  final bool obrigatoria;
  final bool comErro;
  final bool corrigir;
  final ValueChanged<ArquivoEscolhido> aoEscolher;
  final VoidCallback aoRemover;

  /// Pergunta de onde vem o arquivo: câmera, galeria ou PDF.
  Future<void> _escolher(BuildContext context) async {
    final origem = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Cores.pergaminho,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Enviar foto ou PDF', style: estiloTitulo(24)),
              const SizedBox(height: 8),
              for (final (valor, icone, texto) in const [
                ('camera', Icons.photo_camera, 'Tirar foto'),
                ('galeria', Icons.photo_library, 'Escolher da galeria'),
                ('pdf', Icons.picture_as_pdf, 'Escolher um PDF'),
              ])
                ListTile(
                  leading: Icon(icone, color: Cores.azul),
                  title: Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.of(context).pop(valor),
                ),
            ],
          ),
        ),
      ),
    );
    if (origem == null) return;
    final escolhido = await _pegarArquivo(origem);
    if (escolhido != null) aoEscolher(escolhido);
  }

  Future<ArquivoEscolhido?> _pegarArquivo(String origem) async {
    if (origem == 'pdf') {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (f == null) return null;
      var caminho = f.path;
      if (caminho == null) {
        // Sem caminho de arquivo (só o conteúdo): guarda uma cópia temporária.
        final copia = File('${Directory.systemTemp.path}/${f.name}');
        await copia.writeAsBytes(await f.readAsBytes());
        caminho = copia.path;
      }
      return ArquivoEscolhido(caminho, f.name, await File(caminho).length());
    }
    // Foto: reduzida e comprimida, para caber no limite de 5 MB.
    final foto = await ImagePicker().pickImage(
      source: origem == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 85,
    );
    if (foto == null) return null;
    return ArquivoEscolhido(
      foto.path,
      foto.name,
      await File(foto.path).length(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = envio;
    final Widget corpo;
    if (e != null && e.enviando) {
      corpo = _Caixa(
        filhos: [
          Text(
            e.arquivo.nome,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const LinearProgressIndicator(
            color: Cores.ouro,
            backgroundColor: Cores.bordaSuave,
          ),
          const SizedBox(height: 6),
          const Text('Enviando…', style: TextStyle(color: Cores.tinta3)),
        ],
      );
    } else if (e != null) {
      corpo = _Caixa(
        cor: Cores.erroFundo,
        borda: Cores.erroBorda,
        filhos: [
          Text(
            e.mensagem ?? '',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Cores.erroTexto,
            ),
          ),
          const SizedBox(height: 10),
          BotaoSecundario(
            texto: e.podeRepetir ? 'Tentar de novo' : 'Escolher outro arquivo',
            aoTocar: e.podeRepetir
                ? () => aoEscolher(e.arquivo)
                : () => _escolher(context),
          ),
        ],
      );
    } else if (arquivo != null) {
      final a = arquivo!;
      final tamanho = tamanhoDeArquivo(a.tamanho);
      final quando = a.enviadoEm == null
          ? ''
          : ' · enviado em ${diaMes(a.enviadoEm!)} às ${a.enviadoEm!.hour.toString().padLeft(2, '0')}:${a.enviadoEm!.minute.toString().padLeft(2, '0')}';
      corpo = _Caixa(
        cor: const Color(0xFFE4F1E8),
        borda: const Color(0xFFB9D9C4),
        filhos: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: a.pdf ? Cores.vermelho : Cores.azul,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  a.pdf ? 'PDF' : 'FOTO',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.nome,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$tamanho$quando',
                      style: const TextStyle(fontSize: 14, color: Cores.tinta3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!enviadoAgora) ...[
            const SizedBox(height: 8),
            const Text(
              '✓ Este arquivo já está guardado no sistema. Não precisa enviar de novo.',
              style: TextStyle(fontSize: 14.5, color: Color(0xFF1B5236)),
            ),
          ],
          const SizedBox(height: 10),
          corrigir
              ? BotaoPrincipal(
                  texto: 'Trocar arquivo',
                  aoTocar: () => _escolher(context),
                )
              : BotaoSecundario(
                  texto: 'Trocar arquivo',
                  aoTocar: () => _escolher(context),
                ),
          if (!obrigatoria)
            TextButton(
              onPressed: aoRemover,
              style: TextButton.styleFrom(foregroundColor: Cores.vermelho),
              child: const Text('Remover'),
            ),
        ],
      );
    } else {
      corpo = Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: comErro ? Cores.vermelho : Cores.campoBorda,
            width: comErro ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _escolher(context),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                Icon(Icons.upload_file, size: 32, color: Cores.azul),
                SizedBox(height: 4),
                Text(
                  'Enviar foto ou PDF',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Cores.azul,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        corpo,
        const SizedBox(height: 6),
        const Text(
          'Foto (JPG, PNG ou WebP) ou PDF, até 5 MB.',
          style: TextStyle(fontSize: 13.5, color: Cores.tinta3),
        ),
      ],
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.filhos,
    this.cor = Cores.douradoSuave,
    this.borda = Cores.bordaSuave,
  });

  final List<Widget> filhos;
  final Color cor;
  final Color borda;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: filhos,
      ),
    );
  }
}
