// Em que fase uma atividade está: o selo do cartão do Início e do topo da
// página de detalhes. Mesmas regras de front-acamp/src/lib/faseAtividade.ts.
//
// Tudo sai das datas que a API já manda. As regras do período de inscrição
// espelham as do servidor (InscricoesController::foraDoPeriodoDeInscricao):
// sem fim, não abriu; sem início, vale desde já. No evento, sem fim, vale até
// o evento começar.

import 'datas.dart';

enum Fase {
  emBreve,
  abertas,
  aguardandoSorteio,
  inscricoesEncerradas,
  acontecendo,

  /// Já terminou: não aparece no Início, só na página aberta direto.
  encerrado,
}

const textoDaFase = {
  Fase.emBreve: 'Em breve',
  Fase.abertas: 'Inscrições abertas',
  Fase.aguardandoSorteio: 'Aguardando sorteio',
  Fase.inscricoesEncerradas: 'Inscrições encerradas',
  Fase.acontecendo: 'Acontecendo agora',
  Fase.encerrado: 'Encerrado',
};

class Periodo {
  const Periodo({this.de, this.ate});

  final DateTime? de;
  final DateTime? ate;
}

class DatasDaAtividade {
  const DatasDaAtividade({
    required this.acampamento,
    this.inicio,
    this.fim,
    required this.inscricao,
    this.inscricaoServo,
    this.sorteio,
    this.sorteioRealizado = false,
  });

  final bool acampamento;
  final DateTime? inicio;

  /// Último dia (início + duração em dias).
  final DateTime? fim;

  /// Inscrição de campista (acampamento) ou de participante (evento).
  final Periodo inscricao;

  /// Inscrição de servo (só acampamento).
  final Periodo? inscricaoServo;

  /// Data prevista do sorteio de campistas (só acampamento).
  final DateTime? sorteio;

  /// O sorteio de campistas já foi feito. O sorteio é só manual: a data
  /// prevista não muda a fase, só o sorteio feito tira o "Aguardando sorteio".
  final bool sorteioRealizado;
}

/// Monta as datas a partir da atividade como a API manda (`/activities`).
DatasDaAtividade datasDaAtividade(Map<String, dynamic> api) {
  final acampamento = api['tipo'] == 'Acampamento';
  final inicio = dataDaApi(api['inicioEvento']);
  return DatasDaAtividade(
    acampamento: acampamento,
    inicio: inicio,
    fim: dataDaApi(api['fimEvento']) ?? inicio,
    inscricao: Periodo(
      de: dataDaApi(api['inicioInscricoes']),
      ate: dataDaApi(api['fimInscricoes']) ?? (acampamento ? null : inicio),
    ),
    inscricaoServo: acampamento
        ? Periodo(
            de: dataDaApi(api['inicioInscricoesServos']),
            ate: dataDaApi(api['fimInscricoesServos']),
          )
        : null,
    sorteio: acampamento ? dataDaApi(api['inicioSorteio']) : null,
    sorteioRealizado: verdadeiro(api['sorteioCampistasRealizado']),
  );
}

bool inscricaoAberta(Periodo? p, DateTime agora) {
  final ate = p?.ate;
  if (ate == null) return false;
  final de = p!.de;
  return (de == null || !de.isAfter(agora)) && !agora.isAfter(ate);
}

/// Já passou o último dia da atividade.
bool jaTerminou(DatasDaAtividade d, DateTime agora) =>
    d.fim != null && agora.isAfter(fimDoDia(d.fim!));

/// O selo segue a inscrição de campista (no evento, a de participante).
Fase faseDaAtividade(DatasDaAtividade d, DateTime agora) {
  if (jaTerminou(d, agora)) return Fase.encerrado;
  if (d.inicio != null && !agora.isBefore(inicioDoDia(d.inicio!))) {
    return Fase.acontecendo;
  }
  final c = d.inscricao;
  if (c.ate == null || (c.de != null && agora.isBefore(c.de!))) {
    return Fase.emBreve;
  }
  if (!agora.isAfter(c.ate!)) return Fase.abertas;
  if (d.acampamento && !d.sorteioRealizado) return Fase.aguardandoSorteio;
  return Fase.inscricoesEncerradas;
}

/// Alguma inscrição aberta agora (campista/participante ou servo): decide o
/// botão "Inscrever-se".
bool algumaInscricaoAberta(DatasDaAtividade d, DateTime agora) =>
    inscricaoAberta(d.inscricao, agora) ||
    inscricaoAberta(d.inscricaoServo, agora);

/// Fim das inscrições de servo, quando elas estão abertas e o selo não diz
/// isso ("Inscrições para servos abertas até dd/mm"). null = a linha não aparece.
DateTime? servosAbertosAte(DatasDaAtividade d, Fase fase, DateTime agora) {
  if (!d.acampamento || fase == Fase.abertas || fase == Fase.acontecendo) {
    return null;
  }
  return inscricaoAberta(d.inscricaoServo, agora)
      ? d.inscricaoServo!.ate
      : null;
}

/// "Acontece em 29/11", "Acontece de 12/12 a 14/12", "Acontece até 14/12",
/// "Acontece hoje".
String fraseAcontece(DatasDaAtividade d, Fase fase, DateTime agora) {
  final inicio = d.inicio;
  if (inicio == null) return 'Data a definir';
  final fim = d.fim ?? inicio;
  final outroAno = inicio.year != agora.year || fim.year != agora.year;
  final ultima = outroAno ? dataCompleta(fim) : diaMes(fim);
  final umDia = mesmoDia(inicio, fim);
  if (fase == Fase.acontecendo) {
    return umDia ? 'Acontece hoje' : 'Acontece até $ultima';
  }
  if (umDia) return 'Acontece em $ultima';
  return 'Acontece de ${diaMes(inicio)} a $ultima';
}
