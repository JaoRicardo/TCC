import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../regras/navegacao.dart';
import '../tema.dart';
import 'botoes.dart';

/// O que o visitante vê numa aba que precisa de conta (Minhas inscrições,
/// Perfil): o convite para entrar ou criar a conta.
class PedirLogin extends StatelessWidget {
  const PedirLogin({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.voltar,
  });

  final IconData icone;
  final String titulo;
  final String texto;

  /// Para onde voltar depois de entrar (a própria aba).
  final String voltar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Cores.douradoSuave,
                shape: BoxShape.circle,
                border: Border.all(color: Cores.bordaSuave),
              ),
              child: Icon(icone, size: 36, color: Cores.ouroTexto),
            ),
            const SizedBox(height: 16),
            Text(titulo, textAlign: TextAlign.center, style: estiloTitulo(30)),
            const SizedBox(height: 8),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                height: 1.4,
                color: Cores.tinta3,
              ),
            ),
            const SizedBox(height: 24),
            BotaoPrincipal(
              texto: 'Entrar',
              aoTocar: () => context.push(comVoltar(telaEntrar, voltar)),
            ),
            const SizedBox(height: 10),
            BotaoSecundario(
              texto: 'Criar conta',
              aoTocar: () => context.push(comVoltar(telaCadastro, voltar)),
            ),
          ],
        ),
      ),
    );
  }
}
