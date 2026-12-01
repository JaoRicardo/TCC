import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../componentes/botoes.dart';
import '../componentes/campos.dart';
import '../componentes/moldura_acesso.dart';
import '../regras/navegacao.dart';
import '../regras/senha.dart';
import '../servicos/usuario_servico.dart';
import '../sessao.dart';
import '../tema.dart';

/// Quem entrou com a senha provisória gerada pela organização fica aqui
/// (o roteador não deixa sair) até criar a própria senha. Não pede a senha
/// atual: a pessoa acabou de digitá-la para entrar.
class CriarSenhaTela extends StatefulWidget {
  const CriarSenhaTela({super.key, this.voltar});

  /// Para onde seguir depois (ex.: a atividade em que ia se inscrever).
  final String? voltar;

  @override
  State<CriarSenhaTela> createState() => _CriarSenhaTelaState();
}

class _CriarSenhaTelaState extends State<CriarSenhaTela> {
  final _nova = TextEditingController();
  final _confirmar = TextEditingController();
  bool _salvando = false;
  bool _criada = false;
  String? _erro;

  @override
  void dispose() {
    _nova.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    final erro = conferirNovaSenha(_nova.text, _confirmar.text);
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _salvando = true;
      _erro = null;
    });
    final sessao = context.read<Sessao>();
    String? erroDaApi;
    try {
      erroDaApi = await UsuarioServico.trocarSenha('', _nova.text);
    } on SemConexao {
      erroDaApi = SemConexao.mensagem;
    }
    if (erroDaApi == null) await sessao.recarregarUsuario();
    if (!mounted) return;
    setState(() {
      _salvando = false;
      _erro = erroDaApi;
      _criada = erroDaApi == null;
    });
  }

  Future<void> _entrarComOutraConta() async {
    await context.read<Sessao>().sair();
    if (mounted) context.go(telaEntrar);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Sem voltar enquanto a senha não foi criada.
      canPop: false,
      child: MolduraAcesso(filho: _criada ? _sucesso() : _formulario()),
    );
  }

  Widget _formulario() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TitulosAcesso(
          titulo: 'Crie sua senha',
          subtitulo:
              'Você entrou com uma senha provisória. Para continuar, '
              'crie uma senha só sua, com pelo menos 6 caracteres e sem espaços.',
        ),
        const SizedBox(height: 20),
        if (_erro != null) ...[CaixaErro(_erro!), const SizedBox(height: 16)],
        CampoTexto(
          rotulo: 'Nova senha',
          controle: _nova,
          senha: true,
          autofill: const [AutofillHints.newPassword],
          comErro: _erro != null,
          aoMudar: (_) => setState(() => _erro = null),
        ),
        const SizedBox(height: 16),
        CampoTexto(
          rotulo: 'Confirme a nova senha',
          controle: _confirmar,
          senha: true,
          acao: TextInputAction.done,
          comErro: _erro != null,
          aoMudar: (_) => setState(() => _erro = null),
          aoConfirmar: (_) => _criar(),
        ),
        const SizedBox(height: 22),
        BotaoPrincipal(
          texto: 'Criar senha',
          textoCarregando: 'Salvando...',
          carregando: _salvando,
          aoTocar: _nova.text.isEmpty || _confirmar.text.isEmpty
              ? null
              : _criar,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _salvando ? null : _entrarComOutraConta,
          child: const Text('Entrar com outra conta'),
        ),
      ],
    );
  }

  Widget _sucesso() {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Cores.douradoSuave,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, color: Cores.ouroTexto, size: 36),
        ),
        const SizedBox(height: 12),
        Text('Senha criada', style: estiloTitulo(32)),
        const SizedBox(height: 6),
        const Text(
          'A partir de agora, entre com o seu CPF e esta senha.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, color: Cores.tinta3),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: BotaoPrincipal(
            texto: 'Continuar',
            aoTocar: () => context.go(destinoSeguro(widget.voltar) ?? '/'),
          ),
        ),
      ],
    );
  }
}
