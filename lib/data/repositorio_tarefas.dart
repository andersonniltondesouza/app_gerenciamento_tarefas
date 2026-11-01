import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/tarefa.dart';
import '../services/servico_notificacao.dart';

/// Fonte única de verdade das tarefas: guarda em memória, persiste no
/// SharedPreferences e mantém as notificações sincronizadas.
class RepositorioTarefas extends ChangeNotifier {
  static const _chave = 'minhas_tarefas';

  List<Tarefa> _tarefas = [];
  bool carregado = false;

  List<Tarefa> get tarefas => List.unmodifiable(_tarefas);

  Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chave);
    if (bruto != null) {
      try {
        _tarefas = (json.decode(bruto) as List)
            .map((e) => Tarefa.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (e) {
        debugPrint('Falha ao ler tarefas salvas: $e');
      }
    }
    carregado = true;
    notifyListeners();
    await ServicoNotificacao.reagendarTodas(_tarefas);
  }

  List<Tarefa> doDia(DateTime dia) {
    final lista = _tarefas.where((t) => t.ocorreEm(dia)).toList();
    lista.sort((a, b) {
      final ma = a.hora == null ? -1 : a.hora!.hour * 60 + a.hora!.minute;
      final mb = b.hora == null ? -1 : b.hora!.hour * 60 + b.hora!.minute;
      return ma.compareTo(mb);
    });
    return lista;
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
    assert(status != StatusTarefa.naoConcluida || justificativa.trim().isNotEmpty);
    final registros = {...tarefa.registros};
    if (status == StatusTarefa.pendente) {
      registros.remove(chaveDia(dia));
    } else {
      registros[chaveDia(dia)] = RegistroStatus(
        status: status,
        registradoEm: DateTime.now(),
        justificativa: status == StatusTarefa.naoConcluida ? justificativa.trim() : '',
      );
    }
    await salvar(tarefa.copyWith(registros: registros));
  }

  Future<void> _persistir() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _chave, json.encode(_tarefas.map((t) => t.toJson()).toList()));
    await ServicoNotificacao.reagendarTodas(_tarefas);
  }
}
