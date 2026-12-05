import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum Recorrencia {
  unica('Única vez'),
  diaria('Diária'),
  semanal('Semanal'),
  mensal('Mensal');

  const Recorrencia(this.rotulo);
  final String rotulo;

  static Recorrencia deRotulo(String? rotulo) => Recorrencia.values
      .firstWhere((r) => r.rotulo == rotulo, orElse: () => Recorrencia.unica);
}

/// Cores disponíveis para identificar tarefas.
const coresTarefa = <Color>[
  Color(0xFF8B7CF6), // violeta
  Color(0xFF38BDF8), // azul
  Color(0xFF34D399), // verde
  Color(0xFFFBBF24), // amarelo
  Color(0xFFF87171), // vermelho
  Color(0xFFF472B6), // rosa
];

/// Opções de aviso prévio, em minutos (0 = só no horário).
const opcoesLembrete = <int>[0, 5, 10, 15, 30, 60, 120];

String rotuloLembrete(int minutos) {
  if (minutos == 0) return 'Só no horário';
  if (minutos < 60) return '$minutos min antes';
  return '${minutos ~/ 60} h antes';
}

enum StatusTarefa { pendente, concluida, naoConcluida }

/// Status registrado para uma ocorrência (um dia) da tarefa.
class RegistroStatus {
  const RegistroStatus({
    required this.status,
    required this.registradoEm,
    this.justificativa = '',
  });

  final StatusTarefa status;
  final DateTime registradoEm;

  /// Obrigatória quando [status] é [StatusTarefa.naoConcluida].
  final String justificativa;

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'registradoEm': registradoEm.toIso8601String(),
        if (justificativa.isNotEmpty) 'justificativa': justificativa,
      };

  factory RegistroStatus.fromJson(Map<String, dynamic> json) => RegistroStatus(
        status: StatusTarefa.values.firstWhere((s) => s.name == json['status'],
            orElse: () => StatusTarefa.concluida),
        registradoEm:
            DateTime.tryParse(json['registradoEm'] ?? '') ?? DateTime.now(),
        justificativa: json['justificativa'] ?? '',
      );
}

/// Atalhos de duração oferecidos no editor, em minutos.
const opcoesDuracao = <int>[15, 30, 45, 60, 90, 120];

/// "45 min", "1 h", "1 h 30 min".
String formatarDuracao(int minutos) {
  final h = minutos ~/ 60;
  final m = minutos % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h $m min';
}

/// Versões anteriores guardavam a duração como texto em horas ("1.5", "0,25").
int _horasTextoParaMinutos(Object? texto) {
  final horas = double.tryParse('${texto ?? ''}'.trim().replaceAll(',', '.'));
  if (horas == null || horas <= 0) return 0;
  return (horas * 60).round();
}

DateTime soData(DateTime d) => DateTime(d.year, d.month, d.day);

/// "2026-12-05". Montada à mão: é chamada em laços (agendamento, visão do
/// projeto) e o DateFormat é bem mais lento para algo tão simples.
String chaveDia(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Tarefa {
  Tarefa({
    required this.id,
    required this.titulo,
    required this.data,
    this.projeto = '',
    this.descricao = '',
    this.hora,
    this.duracaoMinutos = 0,
    this.recorrencia = Recorrencia.unica,
    Set<int>? diasSemana,
    this.lembreteMinutos = 15,
    this.notificar = true,
    this.cor = 0,
    Map<String, RegistroStatus>? registros,
  })  : diasSemana = diasSemana ?? {data.weekday},
        registros = registros ?? {};

  final int id;
  final String titulo;
  final String projeto;
  final String descricao;

  /// Data de início (para tarefas únicas, a própria data).
  final DateTime data;
  final TimeOfDay? hora;

  /// Duração prevista em minutos (0 = não informada).
  final int duracaoMinutos;
  final Recorrencia recorrencia;

  /// Dias da semana (1 = segunda ... 7 = domingo), usado em [Recorrencia.semanal].
  final Set<int> diasSemana;
  final int lembreteMinutos;
  final bool notificar;
  final int cor;

  /// Status de cada ocorrência, indexado pelo dia (yyyy-MM-dd). Dias sem
  /// registro estão pendentes.
  final Map<String, RegistroStatus> registros;

  Color get corVisual => coresTarefa[cor % coresTarefa.length];

  String? get horaTexto => hora == null
      ? null
      : '${hora!.hour.toString().padLeft(2, '0')}:${hora!.minute.toString().padLeft(2, '0')}';

  /// Minutos desde a meia-noite; -1 sem horário, para que as tarefas do dia
  /// todo fiquem antes das demais ao ordenar.
  int get minutoDoDia => hora == null ? -1 : hora!.hour * 60 + hora!.minute;

  /// Horário de término previsto (horário + duração), se ambos existirem.
  String? get horaFimTexto {
    if (hora == null || duracaoMinutos == 0) return null;
    final fim = (minutoDoDia + duracaoMinutos) % (24 * 60);
    return '${(fim ~/ 60).toString().padLeft(2, '0')}:${(fim % 60).toString().padLeft(2, '0')}';
  }

  RegistroStatus? registroEm(DateTime dia) => registros[chaveDia(dia)];

  StatusTarefa statusEm(DateTime dia) =>
      registroEm(dia)?.status ?? StatusTarefa.pendente;

  bool concluidaEm(DateTime dia) => statusEm(dia) == StatusTarefa.concluida;

  /// Já teve o status definido (concluída ou não concluída) nesse dia.
  bool resolvidaEm(DateTime dia) => registros.containsKey(chaveDia(dia));

  /// Registros do mais recente para o mais antigo.
  List<MapEntry<String, RegistroStatus>> get historico =>
      registros.entries.toList()..sort((a, b) => b.key.compareTo(a.key));

  DateTime? momentoEm(DateTime dia) => hora == null
      ? null
      : DateTime(dia.year, dia.month, dia.day, hora!.hour, hora!.minute);

  /// Regra mensal: mesma "n-ésima semana + dia da semana" da data inicial
  /// (ex.: 2ª terça-feira de cada mês).
  int get _semanaDoMes => ((data.day - 1) ~/ 7) + 1;

  bool ocorreEm(DateTime dia) {
    final consulta = soData(dia);
    final inicio = soData(data);
    if (consulta.isBefore(inicio)) return false;
    switch (recorrencia) {
      case Recorrencia.unica:
        return consulta == inicio;
      case Recorrencia.diaria:
        return true;
      case Recorrencia.semanal:
        return diasSemana.contains(consulta.weekday);
      case Recorrencia.mensal:
        if (consulta.weekday != inicio.weekday) return false;
        // Começou na 5ª semana (dias 29 a 31): vale como a última do mês,
        // senão os meses sem 5ª ocorrência desse dia seriam pulados.
        if (_semanaDoMes == 5) {
          return consulta.day + 7 >
              DateUtils.getDaysInMonth(consulta.year, consulta.month);
        }
        return ((consulta.day - 1) ~/ 7) + 1 == _semanaDoMes;
    }
  }

  /// Próximas datas (só o dia) a partir de [desde], até [limite] ocorrências
  /// dentro de [horizonteDias].
  Iterable<DateTime> proximasDatas(DateTime desde,
      {int limite = 10, int horizonteDias = 400}) sync* {
    var dia = soData(desde);
    var encontradas = 0;
    for (var i = 0; i <= horizonteDias && encontradas < limite; i++) {
      if (ocorreEm(dia)) {
        encontradas++;
        yield dia;
      }
      dia = DateTime(dia.year, dia.month, dia.day + 1);
    }
  }

  String get descricaoRecorrencia {
    const nomes = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
    switch (recorrencia) {
      case Recorrencia.unica:
        return 'Única vez';
      case Recorrencia.diaria:
        return 'Todo dia';
      case Recorrencia.semanal:
        if (diasSemana.length == 7) return 'Todo dia';
        final dias = diasSemana.toList()..sort();
        return dias.map((d) => nomes[d - 1]).join(', ');
      case Recorrencia.mensal:
        final dia = DateFormat('EEEE', 'pt_BR').format(data);
        // Sábado e domingo são masculinos: "último sábado", "1º domingo".
        final masculino = data.weekday >= DateTime.saturday;
        return _semanaDoMes == 5
            ? 'Todo mês · ${masculino ? 'último' : 'última'} $dia'
            : 'Todo mês · $_semanaDoMes${masculino ? 'º' : 'ª'} $dia';
    }
  }

  Tarefa copyWith({
    String? titulo,
    String? projeto,
    String? descricao,
    DateTime? data,
    TimeOfDay? hora,
    bool limparHora = false,
    int? duracaoMinutos,
    Recorrencia? recorrencia,
    Set<int>? diasSemana,
    int? lembreteMinutos,
    bool? notificar,
    int? cor,
    Map<String, RegistroStatus>? registros,
  }) =>
      Tarefa(
        id: id,
        titulo: titulo ?? this.titulo,
        projeto: projeto ?? this.projeto,
        descricao: descricao ?? this.descricao,
        data: data ?? this.data,
        hora: limparHora ? null : (hora ?? this.hora),
        duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
        recorrencia: recorrencia ?? this.recorrencia,
        diasSemana: diasSemana ?? this.diasSemana,
        lembreteMinutos: lembreteMinutos ?? this.lembreteMinutos,
        notificar: notificar ?? this.notificar,
        cor: cor ?? this.cor,
        registros: registros ?? this.registros,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'projeto': projeto,
        'descricao': descricao,
        'data': chaveDia(data),
        'hora': horaTexto ?? '',
        'duracaoMinutos': duracaoMinutos,
        'recorrencia': recorrencia.rotulo,
        'diasSemana': diasSemana.toList()..sort(),
        'lembreteMinutos': lembreteMinutos,
        'notificar': notificar,
        'cor': cor,
        'registros': registros.map((dia, r) => MapEntry(dia, r.toJson())),
      };

  /// Lê tanto o formato novo quanto o formato antigo salvo pela versão 1.0.
  factory Tarefa.fromJson(Map<String, dynamic> json) {
    final data = DateTime.tryParse(json['data'] ?? '') ?? DateTime.now();

    TimeOfDay? hora;
    final horaStr = json['hora'] as String? ?? '';
    if (horaStr.contains(':')) {
      final p = horaStr.split(':');
      hora = TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
    }

    Set<int>? dias;
    final rawDias = json['diasSemana'];
    if (rawDias is List) {
      dias = rawDias.map((e) => (e as num).toInt()).toSet();
    } else if (json['diaSemana'] != null) {
      dias = {int.parse(json['diaSemana'].toString())};
    }

    // Versões anteriores guardavam só a lista de dias concluídos.
    final registros = <String, RegistroStatus>{
      for (final dia in (json['concluidas'] as List? ?? const []))
        dia.toString(): RegistroStatus(
            status: StatusTarefa.concluida,
            registradoEm: DateTime.parse(dia.toString())),
    };
    final rawRegistros = json['registros'];
    if (rawRegistros is Map) {
      rawRegistros.forEach((dia, r) {
        registros[dia.toString()] =
            RegistroStatus.fromJson(Map<String, dynamic>.from(r));
      });
    }

    return Tarefa(
      id: (json['id'] as num).toInt(),
      titulo: json['titulo'] ?? '',
      projeto: json['projeto'] ?? '',
      descricao: json['descricao'] ?? '',
      data: soData(data),
      hora: hora,
      duracaoMinutos: (json['duracaoMinutos'] as num?)?.toInt() ??
          _horasTextoParaMinutos(json['duracao']),
      recorrencia: Recorrencia.deRotulo(json['recorrencia']),
      diasSemana: dias,
      lembreteMinutos: (json['lembreteMinutos'] as num?)?.toInt() ?? 60,
      notificar: json['notificar'] ?? true,
      cor: (json['cor'] as num?)?.toInt() ?? 0,
      registros: registros,
    );
  }
}
