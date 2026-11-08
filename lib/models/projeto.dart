import 'package:flutter/material.dart';

import 'tarefa.dart';

/// Projeto salvo para agrupar tarefas. As tarefas guardam o nome do projeto.
class Projeto {
  const Projeto({required this.nome, this.cor = 0});

  final String nome;
  final int cor;

  Color get corVisual => coresTarefa[cor % coresTarefa.length];

  Projeto copyWith({String? nome, int? cor}) =>
      Projeto(nome: nome ?? this.nome, cor: cor ?? this.cor);

  Map<String, dynamic> toJson() => {'nome': nome, 'cor': cor};

  factory Projeto.fromJson(Map<String, dynamic> json) => Projeto(
        nome: json['nome'] ?? '',
        cor: (json['cor'] as num?)?.toInt() ?? 0,
      );
}
