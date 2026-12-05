import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/projeto.dart';
import '../models/tarefa.dart';
import '../services/servico_notificacao.dart';

/// Uma ocorrência de tarefa num dia específico.
typedef Ocorrencia = ({Tarefa tarefa, DateTime dia});

typedef VisaoProjeto = ({
  List<Ocorrencia> aFazer,
  List<Ocorrencia> concluidas,
  List<Ocorrencia> naoConcluidas,
});

/// Fonte única de verdade das tarefas e projetos: guarda em memória, persiste
/// no SharedPreferences e mantém as notificações sincronizadas.
class RepositorioTarefas extends ChangeNotifier {
  static const _chave = 'minhas_tarefas';
  static const _chaveProjetos = 'meus_projetos';

  List<Tarefa> _tarefas = [];
  List<Projeto> _projetos = [];
  bool carregado = false;

  /// Itens salvos que não puderam ser lidos. São regravados como estão, para
  /// que um item com defeito não apague os dados no próximo salvamento.
  final List<Object?> _ilegiveis = [];

  /// Dia em que os lembretes foram agendados pela última vez.
  DateTime? _lembretesAgendadosEm;

  List<Tarefa> get tarefas => List.unmodifiable(_tarefas);

  /// Projetos em ordem alfabética.
  List<Projeto> get projetos => List.of(_projetos)
    ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));

  Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chave);
    if (bruto != null) {
      try {
        for (final e in json.decode(bruto) as List) {
          try {
            _tarefas.add(Tarefa.fromJson(Map<String, dynamic>.from(e)));
          } catch (erro) {
            debugPrint('Tarefa salva ilegível, mantida como está: $erro');
            _ilegiveis.add(e);
          }
        }
      } catch (e) {
        // O texto inteiro está corrompido: guarda uma cópia antes que o
        // próximo salvamento o substitua.
        debugPrint('Falha ao ler tarefas salvas: $e');
        await prefs.setString('${_chave}_backup', bruto);
      }
    }
    final brutoProjetos = prefs.getString(_chaveProjetos);
    if (brutoProjetos != null) {
      try {
        _projetos = (json.decode(brutoProjetos) as List)
            .map((e) => Projeto.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (e) {
        debugPrint('Falha ao ler projetos salvos: $e');
        await prefs.setString('${_chaveProjetos}_backup', brutoProjetos);
      }
    }
    // Projetos digitados à mão nas versões anteriores viram projetos salvos.
    var importou = false;
    for (final t in _tarefas) {
      if (t.projeto.isNotEmpty && projetoPorNome(t.projeto) == null) {
        _projetos.add(Projeto(nome: t.projeto, cor: t.cor));
        importou = true;
      }
    }
    if (importou) await _persistirProjetos();

    carregado = true;
    notifyListeners();
    _agendarLembretes();
  }

  // ---------------------------------------------------------------- projetos

  Projeto? projetoPorNome(String nome) {
    final chave = nome.trim().toLowerCase();
    for (final p in _projetos) {
      if (p.nome.toLowerCase() == chave) return p;
    }
    return null;
  }

  int quantidadeDeTarefas(String projeto) =>
      _tarefas.where((t) => t.projeto == projeto).length;

  /// Ocorrências das tarefas do projeto separadas por situação:
  /// - a fazer: dias passados sem status (até [diasAtrasados] dias atrás) e a
  ///   próxima ocorrência pendente de cada tarefa;
  /// - concluídas e não concluídas: tudo o que foi registrado.
  VisaoProjeto visaoDoProjeto(String projeto,
      {DateTime? agora, int diasAtrasados = 30}) {
    final hoje = soData(agora ?? DateTime.now());
    final limiteAtraso =
        DateTime(hoje.year, hoje.month, hoje.day - diasAtrasados);
    final aFazer = <Ocorrencia>[];
    final concluidas = <Ocorrencia>[];
    final naoConcluidas = <Ocorrencia>[];

    for (final t in _tarefas.where((t) => t.projeto == projeto)) {
      for (final e in t.registros.entries) {
        final dia = DateTime.parse(e.key);
        (e.value.status == StatusTarefa.concluida ? concluidas : naoConcluidas)
            .add((tarefa: t, dia: dia));
      }

      // Dias que já passaram e ficaram sem status.
      final desde = t.data.isAfter(limiteAtraso) ? t.data : limiteAtraso;
      final diasPassados = hoje.difference(desde).inDays - 1;
      if (diasPassados >= 0) {
        for (final dia in t.proximasDatas(desde,
            limite: diasAtrasados + 1, horizonteDias: diasPassados)) {
          if (!t.resolvidaEm(dia)) aFazer.add((tarefa: t, dia: dia));
        }
      }
      // Próxima ocorrência pendente, de hoje em diante.
      for (final dia in t.proximasDatas(hoje, limite: 20)) {
        if (!t.resolvidaEm(dia)) {
          aFazer.add((tarefa: t, dia: dia));
          break;
        }
      }
    }

    int porMomento(Ocorrencia a, Ocorrencia b) {
      final c = a.dia.compareTo(b.dia);
      return c != 0 ? c : a.tarefa.minutoDoDia.compareTo(b.tarefa.minutoDoDia);
    }

    aFazer.sort(porMomento);
    concluidas.sort((a, b) => porMomento(b, a));
    naoConcluidas.sort((a, b) => porMomento(b, a));
    return (
      aFazer: aFazer,
      concluidas: concluidas,
      naoConcluidas: naoConcluidas
    );
  }

  /// Cria ou atualiza um projeto. Ao renomear, as tarefas vinculadas passam a
  /// usar o novo nome. Retorna uma mensagem de erro se o nome já existir.
  Future<String?> salvarProjeto(Projeto projeto, {Projeto? anterior}) async {
    final nome = projeto.nome.trim();
    if (nome.isEmpty) return 'Dê um nome para o projeto';
    final existente = projetoPorNome(nome);
    if (existente != null && existente.nome != anterior?.nome) {
      return 'Já existe um projeto com esse nome';
    }
    final salvo = projeto.copyWith(nome: nome);

    if (anterior == null) {
      _projetos.add(salvo);
    } else {
      _projetos[_projetos.indexWhere((p) => p.nome == anterior.nome)] = salvo;
      if (anterior.nome != nome) {
        _tarefas = [
          for (final t in _tarefas)
            t.projeto == anterior.nome ? t.copyWith(projeto: nome) : t
        ];
        await _persistirProjetos();
        await _persistir();
        return null;
      }
    }
    notifyListeners();
    await _persistirProjetos();
    return null;
  }

  /// Remove o projeto; as tarefas vinculadas continuam, mas sem projeto.
  Future<void> removerProjeto(Projeto projeto) async {
    _projetos.removeWhere((p) => p.nome == projeto.nome);
    _tarefas = [
      for (final t in _tarefas)
        t.projeto == projeto.nome ? t.copyWith(projeto: '') : t
    ];
    await _persistirProjetos();
    await _persistir();
  }

  Future<void> _persistirProjetos() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _chaveProjetos, json.encode(_projetos.map((p) => p.toJson()).toList()));
  }

  // ---------------------------------------------------------------- tarefas

  List<Tarefa> doDia(DateTime dia) {
    return _tarefas.where((t) => t.ocorreEm(dia)).toList()
      ..sort((a, b) => a.minutoDoDia.compareTo(b.minutoDoDia));
  }

  /// Próxima tarefa com horário ainda não concluída (hoje ou amanhã).
  ({Tarefa tarefa, DateTime quando})? proxima() {
    final agora = DateTime.now();
    ({Tarefa tarefa, DateTime quando})? melhor;
    for (final dia in [agora, agora.add(const Duration(days: 1))]) {
      for (final t in doDia(dia)) {
        final m = t.momentoEm(dia);
        if (m == null || m.isBefore(agora) || t.resolvidaEm(dia)) continue;
        if (melhor == null || m.isBefore(melhor.quando)) {
          melhor = (tarefa: t, quando: m);
        }
      }
      if (melhor != null) break;
    }
    return melhor;
  }

  Future<void> salvar(Tarefa tarefa) async {
    final i = _tarefas.indexWhere((t) => t.id == tarefa.id);
    if (i == -1) {
      _tarefas.add(tarefa);
    } else {
      _tarefas[i] = tarefa;
    }
    await _persistir();
  }

  Future<void> remover(int id) async {
    _tarefas.removeWhere((t) => t.id == id);
    await _persistir();
  }

  /// Define o status da ocorrência de [dia]. [StatusTarefa.pendente] apaga o
  /// registro; [StatusTarefa.naoConcluida] exige justificativa.
  Future<void> definirStatus(Tarefa tarefa, DateTime dia, StatusTarefa status,
      {String justificativa = ''}) async {
    assert(
        status != StatusTarefa.naoConcluida || justificativa.trim().isNotEmpty);
    final registros = {...tarefa.registros};
    if (status == StatusTarefa.pendente) {
      registros.remove(chaveDia(dia));
    } else {
      registros[chaveDia(dia)] = RegistroStatus(
        status: status,
        registradoEm: DateTime.now(),
        justificativa:
            status == StatusTarefa.naoConcluida ? justificativa.trim() : '',
      );
    }
    await salvar(tarefa.copyWith(registros: registros));
  }

  /// Os lembretes cobrem os próximos dias a partir da data em que foram
  /// agendados; ao virar o dia, a janela é renovada.
  void renovarLembretesSeVirouODia() {
    if (carregado && _lembretesAgendadosEm != soData(DateTime.now())) {
      _agendarLembretes();
    }
  }

  /// Agenda em segundo plano: quem salva não espera centenas de alarmes
  /// serem recriados (o "Desfazer" e os diálogos respondem na hora).
  void _agendarLembretes() {
    _lembretesAgendadosEm = soData(DateTime.now());
    unawaited(ServicoNotificacao.reagendarTodas(_tarefas));
  }

  Future<void> _persistir() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chave,
        json.encode([..._tarefas.map((t) => t.toJson()), ..._ilegiveis]));
    _agendarLembretes();
  }
}
