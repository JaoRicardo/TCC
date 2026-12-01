import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../componentes/cabecalho.dart';

/// Moldura das três abas principais, com a barra de navegação embaixo.
/// Cada aba guarda a própria pilha de telas (StatefulShellRoute em rotas.dart).
class EstruturaAbas extends StatelessWidget {
  const EstruturaAbas({super.key, required this.abas});

  final StatefulNavigationShell abas;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Cabecalho(),
      body: abas,
      bottomNavigationBar: NavigationBar(
        selectedIndex: abas.currentIndex,
        // Tocar de novo na aba atual volta para o começo dela.
        onDestinationSelected: (indice) =>
            abas.goBranch(indice, initialLocation: indice == abas.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Minhas inscrições',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
