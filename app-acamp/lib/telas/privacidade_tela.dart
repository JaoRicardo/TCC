import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/cliente_api.dart';
import '../componentes/estados.dart';
import '../tema.dart';

/// Uma seção do Aviso de Privacidade.
class SecaoDoAviso {
  const SecaoDoAviso(this.titulo, this.paragrafos);

  final String titulo;
  final List<String> paragrafos;
}

/// Aviso de Privacidade (LGPD), aberto pelo cadastro, pelo formulário e pelo
/// Perfil. O texto vem do servidor (`GET /privacidade`), o mesmo do site.
class PrivacidadeTela extends StatefulWidget {
  const PrivacidadeTela({super.key});

  @override
  State<PrivacidadeTela> createState() => _PrivacidadeTelaState();
}

class _PrivacidadeTelaState extends State<PrivacidadeTela> {
  List<SecaoDoAviso>? _secoes;
  String _atualizadoEm = '';
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _falhou = false);
    try {
      final resposta = await api.get('/privacidade');
      final dados = resposta.mapa['data'];
      if (!resposta.ok || dados is! Map) throw const SemConexao();
      if (!mounted) return;
      setState(() {
        _atualizadoEm = '${dados['atualizado_em'] ?? ''}';
        _secoes = [
          for (final s in (dados['secoes'] as List? ?? []))
            if (s is Map)
              SecaoDoAviso('${s['titulo']}', [
                for (final p in (s['paragrafos'] as List? ?? [])) '$p',
              ]),
        ];
      });
    } on SemConexao {
      if (mounted) setState(() => _falhou = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secoes = _secoes;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aviso de Privacidade'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2),
          child: SizedBox(
            height: 2,
            width: double.infinity,
            child: ColoredBox(color: Cores.ouro),
          ),
        ),
      ),
      body: secoes == null
          ? (_falhou
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Aviso(
                        titulo: 'Não foi possível carregar',
                        texto: SemConexao.mensagem,
                        botao: 'Tentar de novo',
                        aoTocar: _carregar,
                      ),
                    ],
                  )
                : const Center(child: Carregando('Carregando...')))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                const Text(
                  'Como o sistema do acampamento usa e protege os seus '
                  'dados, conforme a LGPD (Lei nº 13.709/2018).',
                  style: TextStyle(fontSize: 16, color: Cores.tinta3),
                ),
                for (final s in secoes) ...[
                  const SizedBox(height: 20),
                  Text(s.titulo, style: estiloTitulo(22)),
                  for (final p in s.paragrafos)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        p,
                        style: const TextStyle(fontSize: 16, height: 1.45),
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                Text(
                  'Atualizado em ${_atualizadoEm.split('-').reversed.join('/')}.',
                  style: const TextStyle(fontSize: 14, color: Cores.tinta3),
                ),
              ],
            ),
    );
  }
}
