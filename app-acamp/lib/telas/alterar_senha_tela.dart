import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/cliente_api.dart';
import '../componentes/botoes.dart';
import '../componentes/campos.dart';
import '../regras/senha.dart';
import '../servicos/usuario_servico.dart';
import '../tema.dart';

/// "Alterar senha", aberta pelo Perfil (= front-acamp/.../perfil/senha).
/// Pede a senha de hoje e a nova. Quem entrou com a senha provisória não
/// passa por aqui: fica na tela "Crie sua senha" (criar_senha_tela.dart).
class AlterarSenhaTela extends StatefulWidget {
  const AlterarSenhaTela({super.key});

  @override
  State<AlterarSenhaTela> createState() => _AlterarSenhaTelaState();
}

class _AlterarSenhaTelaState extends State<AlterarSenhaTela> {
  final _atual = TextEditingController();
  final _nova = TextEditingController();
  final _confirmar = TextEditingController();
  bool _salvando = false;
  bool _trocada = false;
  String? _erro;

  @override
  void dispose() {
    _atual.dispose();
    _nova.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  bool get _preenchida =>
      _atual.text.isNotEmpty &&
      _nova.text.isNotEmpty &&
      _confirmar.text.isNotEmpty;

  void _mexeu(String _) => setState(() => _erro = null);

  Future<void> _trocar() async {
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
    String? erroDaApi;
    try {
      erroDaApi = await UsuarioServico.trocarSenha(_atual.text, _nova.text);
    } on SemConexao {
      erroDaApi = SemConexao.mensagem;
    }
    if (!mounted) return;
    setState(() {
      _salvando = false;
      _erro = erroDaApi;
      if (erroDaApi == null) {
        _trocada = true;
        _atual.clear();
        _nova.clear();
        _confirmar.clear();
      }
    });
  }

  void _voltar() => context.canPop() ? context.pop() : context.go('/perfil');

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _salvando ? null : _voltar,
            icon: const Icon(Icons.arrow_back, size: 20),
            label: const Text('Meu cadastro'),
            style: TextButton.styleFrom(
              foregroundColor: Cores.azul,
              textStyle: const TextStyle(
                fontFamily: Fontes.texto,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
          decoration: BoxDecoration(
            color: Cores.pergaminho,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Cores.bordaSuave),
          ),
          child: _trocada ? _sucesso() : _formulario(),
        ),
      ],
    );
  }

  Widget _formulario() {
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Alterar senha', style: estiloTitulo(30)),
          const SizedBox(height: 4),
          const Text(
            'Informe a senha que você usa hoje e escolha a nova, com pelo '
            'menos 6 caracteres e sem espaços.',
            style: TextStyle(fontSize: 15.5, height: 1.4, color: Cores.tinta3),
          ),
          const SizedBox(height: 18),
          if (_erro != null) ...[CaixaErro(_erro!), const SizedBox(height: 16)],
          CampoTexto(
            rotulo: 'Senha atual',
            controle: _atual,
            senha: true,
            autofill: const [AutofillHints.password],
            aoMudar: _mexeu,
          ),
          const SizedBox(height: 16),
          CampoTexto(
            rotulo: 'Nova senha',
            controle: _nova,
            senha: true,
            autofill: const [AutofillHints.newPassword],
            ajuda: 'Pelo menos 6 caracteres, sem espaços.',
            aoMudar: _mexeu,
          ),
          const SizedBox(height: 16),
          CampoTexto(
            rotulo: 'Confirme a nova senha',
            controle: _confirmar,
            senha: true,
            acao: TextInputAction.done,
            aoMudar: _mexeu,
            aoConfirmar: (_) => _preenchida ? _trocar() : null,
          ),
          const SizedBox(height: 22),
          BotaoPrincipal(
            texto: 'Alterar senha',
            textoCarregando: 'Salvando...',
            carregando: _salvando,
            aoTocar: _preenchida ? _trocar : null,
          ),
        ],
      ),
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
        Text('Senha alterada', style: estiloTitulo(30)),
        const SizedBox(height: 6),
        const Text(
          'Use a nova senha no próximo login.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, color: Cores.tinta3),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: BotaoPrincipal(
            texto: 'Voltar para o perfil',
            aoTocar: _voltar,
          ),
        ),
      ],
    );
  }
}
