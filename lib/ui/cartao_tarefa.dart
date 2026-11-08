import 'package:flutter/material.dart';

import '../models/tarefa.dart';
import 'seletor_status.dart';

class CartaoTarefa extends StatelessWidget {
  const CartaoTarefa({
    super.key,
    required this.tarefa,
    required this.registro,
    required this.atrasada,
    required this.aoMudarStatus,
    required this.aoTocar,
    this.rotuloDia,
    this.justificativaCompleta = false,
  });

  /// Mostra a justificativa inteira em vez de cortá-la em duas linhas.
  final bool justificativaCompleta;

  final Tarefa tarefa;
  final RegistroStatus? registro;
  final bool atrasada;
  final VoidCallback aoMudarStatus;
  final VoidCallback aoTocar;

  /// Data da ocorrência, exibida quando a lista mistura dias diferentes.
  final String? rotuloDia;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final cor = tarefa.corVisual;
    final status = registro?.status ?? StatusTarefa.pendente;
    final concluida = status == StatusTarefa.concluida;
    final resolvida = status != StatusTarefa.pendente;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: concluida ? 0.55 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: cor),
                SizedBox(
                  width: 64,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        tarefa.horaTexto ?? 'Dia',
                        style: texto.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: atrasada && !resolvida ? cores.error : null,
                        ),
                      ),
                      if (tarefa.hora == null)
                        Text('todo',
                            style: texto.labelSmall
                                ?.copyWith(color: cores.outline)),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          tarefa.titulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: texto.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            decoration:
                                concluida ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (tarefa.descricao.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            tarefa.descricao,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: texto.bodySmall
                                ?.copyWith(color: cores.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (rotuloDia != null)
                              _Etiqueta(
                                  icone: Icons.event_rounded,
                                  texto: rotuloDia,
                                  cor: atrasada && !resolvida
                                      ? cores.error
                                      : null),
                            if (tarefa.projeto.isNotEmpty && rotuloDia == null)
                              _Etiqueta(
                                  icone: Icons.folder_outlined,
                                  texto: tarefa.projeto,
                                  cor: cor),
                            if (tarefa.recorrencia != Recorrencia.unica)
                              _Etiqueta(
                                  icone: Icons.repeat_rounded,
                                  texto: tarefa.descricaoRecorrencia),
                            if (tarefa.duracaoMinutos > 0)
                              _Etiqueta(
                                  icone: Icons.timelapse_rounded,
                                  texto: tarefa.horaFimTexto == null
                                      ? formatarDuracao(tarefa.duracaoMinutos)
                                      : '${formatarDuracao(tarefa.duracaoMinutos)} · até ${tarefa.horaFimTexto}'),
                            if (status == StatusTarefa.naoConcluida)
                              _Etiqueta(
                                  icone: status.icone,
                                  texto: status.rotulo,
                                  cor: status.cor(cores)),
                            if (tarefa.hora != null &&
                                tarefa.notificar &&
                                !resolvida)
                              const _Etiqueta(
                                  icone: Icons.notifications_active_outlined),
                          ],
                        ),
                        if (status == StatusTarefa.naoConcluida &&
                            registro!.justificativa.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.format_quote_rounded,
                                  size: 16, color: cores.error),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  registro!.justificativa,
                                  maxLines: justificativaCompleta ? null : 2,
                                  overflow: justificativaCompleta
                                      ? null
                                      : TextOverflow.ellipsis,
                                  style: texto.bodySmall?.copyWith(
                                    fontStyle: FontStyle.italic,
                                    color: cores.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                IconButton(
                  onPressed: aoMudarStatus,
                  tooltip: 'Status: ${status.rotulo}',
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: Icon(
                      status.icone,
                      key: ValueKey(status),
                      size: 28,
                      color: status.cor(cores),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({required this.icone, this.texto, this.cor});

  final IconData icone;
  final String? texto;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final base = cor ?? cores.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 13, color: base),
          if (texto != null) ...[
            const SizedBox(width: 4),
            // Flexible: textos longos encolhem com reticências em vez de
            // estourar a largura do cartão.
            Flexible(
              child: Text(texto!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: base,
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ],
      ),
    );
  }
}
