import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../componentes/botoes.dart';
import '../componentes/campos.dart';
import '../componentes/moldura_acesso.dart';
import '../regras/mascaras.dart';
import '../regras/navegacao.dart';
import '../sessao.dart';

/// Entrar com CPF e senha (`POST /auth/login`).
///
/// Depois de entrar, volta para [voltar] ou vai para o Início.
class EntrarTela extends StatefulWidget {
  const EntrarTela({super.key, this.voltar});

  /// Tela de onde a pessoa veio (ex.: a atividade em que tocou "Inscrever-se").
  final String? voltar;

  @override
  State<EntrarTela> createState() => _EntrarTelaState();
}

class _EntrarTelaState extends State<EntrarTela> {
  final _cpf = TextEditingController();
  final _senha = TextEditingController();
  bool _carregando = false;
  String? _erro;

  @override
  void dispose() {
    _cpf.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    final cpf = soDigitos(_cpf.text);
    if (cpf.isEmpty || _senha.text.isEmpty) {
      setState(() => _erro = 'Preencha o CPF e a senha.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final erro = await context.read<Sessao>().entrar(cpf, _senha.text);
    if (!mounted) return;
    if (erro == null) {
      // Volta para onde ia. Se entrou com a senha provisória, o redirect do
      // roteador desvia para "Crie sua senha" (guardando este destino).
      context.go(destinoSeguro(widget.voltar) ?? '/');
      return;
    }
    setState(() {
      _carregando = false;
      _erro = erro;
    });
  }

  /// O erro some quando a pessoa volta a digitar.
  void _digitou(String _) {
    if (_erro != null) setState(() => _erro = null);
  }

  @override
  Widget build(BuildContext context) {
    return MolduraAcesso(
      aoVoltar: () => context.canPop() ? context.pop() : context.go('/'),
      filho: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TitulosAcesso(
              titulo: 'Bem-vindo(a)',
              subtitulo: 'Entre com seu CPF e sua senha.',
            ),
            const SizedBox(height: 20),
            if (_erro != null) ...[
              CaixaErro(_erro!),
              const SizedBox(height: 16),
            ],
            CampoTexto(
              rotulo: 'CPF',
              controle: _cpf,
              dica: '000.000.000-00',
              teclado: TextInputType.number,
              mascara: mascaraCpf,
              autofill: const [AutofillHints.username],
              comErro: _erro != null,
              habilitado: !_carregando,
              aoMudar: _digitou,
            ),
            const SizedBox(height: 16),
            CampoTexto(
              rotulo: 'Senha',
              controle: _senha,
              dica: 'Sua senha',
              senha: true,
              autofill: const [AutofillHints.password],
              acao: TextInputAction.done,
              comErro: _erro != null,
              habilitado: !_carregando,
              aoMudar: _digitou,
              aoConfirmar: (_) => _entrar(),
            ),
            const SizedBox(height: 22),
            BotaoPrincipal(
              texto: 'Entrar',
              carregando: _carregando,
              aoTocar: _entrar,
            ),
            const SizedBox(height: 14),
            TextoComLink(
              texto: 'Ainda não tem conta?',
              link: 'Registre-se aqui',
              aoTocar: () => context.pushReplacement(
                comVoltar(telaCadastro, widget.voltar),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
