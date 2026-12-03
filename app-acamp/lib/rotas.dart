import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'regras/navegacao.dart';
import 'sessao.dart';
import 'telas/alterar_senha_tela.dart';
import 'telas/atividade_tela.dart';
import 'telas/cadastro_tela.dart';
import 'telas/criar_senha_tela.dart';
import 'telas/entrar_tela.dart';
import 'telas/estrutura_abas.dart';
import 'telas/formulario_tela.dart';
import 'telas/inicio_tela.dart';
import 'telas/minhas_inscricoes_tela.dart';
import 'telas/perfil_tela.dart';
import 'telas/privacidade_tela.dart';

/// Todas as telas do app e seus endereços.
///
/// O redirect roda a cada navegação e decide, pela sessão, se a tela pedida
/// pode abrir (regras/navegacao.dart). O roteador também "escuta" a sessão
/// (refreshListenable) para refazer essa conta quando ela muda.
GoRouter criarRotas(Sessao sessao) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: sessao,
    redirect: (context, estado) => redirecionar(
      local: estado.uri.toString(),
      logado: sessao.logado,
      precisaCriarSenha: sessao.precisaCriarSenha,
    ),
    routes: [
      // As três abas, cada uma com a sua pilha de telas.
      StatefulShellRoute.indexedStack(
        builder: (context, estado, abas) => EstruturaAbas(abas: abas),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, estado) => const InicioTela(),
                routes: [
                  // /atividade/3 — dentro da aba Início (o "voltar" volta à lista).
                  GoRoute(
                    path: 'atividade/:id',
                    builder: (context, estado) {
                      final id =
                          int.tryParse(estado.pathParameters['id']!) ?? 0;
                      return AtividadeTela(
                        key: ValueKey(id),
                        id: id,
                        inscrever:
                            estado.uri.queryParameters['inscrever'] == '1',
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/inscricoes',
                builder: (context, estado) => const MinhasInscricoesTela(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/perfil',
                builder: (context, estado) => const PerfilTela(),
                routes: [
                  // /perfil/senha — dentro da aba Perfil (só com login).
                  GoRoute(
                    path: 'senha',
                    builder: (context, estado) => const AlterarSenhaTela(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Responder o formulário de uma inscrição (tela cheia; só com login).
      GoRoute(
        path: '/formulario/:id',
        builder: (context, estado) => FormularioTela(
          inscricaoId: int.tryParse(estado.pathParameters['id']!) ?? 0,
        ),
      ),

      // Telas de acesso (tela cheia, sem as abas).
      GoRoute(
        path: telaEntrar,
        builder: (context, estado) =>
            EntrarTela(voltar: estado.uri.queryParameters['voltar']),
      ),
      GoRoute(
        path: telaCadastro,
        builder: (context, estado) =>
            CadastroTela(voltar: estado.uri.queryParameters['voltar']),
      ),
      // Aviso de Privacidade (LGPD), aberto a visitantes também.
      GoRoute(
        path: telaPrivacidade,
        builder: (context, estado) => const PrivacidadeTela(),
      ),
      GoRoute(
        path: telaCriarSenha,
        builder: (context, estado) =>
            CriarSenhaTela(voltar: estado.uri.queryParameters['voltar']),
      ),
    ],
  );
}
