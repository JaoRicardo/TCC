// A lista do Início. Mesmas regras de front-acamp/src/routes/dashboard/+page.svelte.

import '../modelos/atividade.dart';
import 'fase_atividade.dart';

enum FiltroInicio { todos, acampamentos, eventos }

const nomeDoFiltro = {
  FiltroInicio.todos: 'Todos',
  FiltroInicio.acampamentos: 'Acampamentos',
  FiltroInicio.eventos: 'Eventos',
};

/// Esconde só as atividades que já aconteceram (as de inscrições encerradas
/// continuam: é pelo cartão que se acompanha o sorteio, o formulário e o
/// pagamento). Ordem: da criada mais recente para a mais antiga (decisão do
/// usuário em 2026-11-21).
List<Atividade> atividadesDoInicio(List<Atividade> todas, DateTime agora) {
  final lista = todas.where((a) => !jaTerminou(a.datas, agora)).toList();
  int criada(Atividade a) => a.criadaEm?.millisecondsSinceEpoch ?? 0;
  lista.sort((a, b) {
    final porData = criada(b).compareTo(criada(a));
    return porData != 0 ? porData : b.id.compareTo(a.id);
  });
  return lista;
}

List<Atividade> doFiltro(FiltroInicio filtro, List<Atividade> lista) =>
    switch (filtro) {
      FiltroInicio.todos => lista,
      FiltroInicio.acampamentos => lista.where((a) => a.acampamento).toList(),
      FiltroInicio.eventos => lista.where((a) => a.evento).toList(),
    };
