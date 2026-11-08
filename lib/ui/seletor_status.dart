import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tarefa.dart';
import 'folha_inferior.dart';

typedef EscolhaStatus = ({StatusTarefa status, String justificativa});

/// Cores e ícones usados para representar cada status na interface.
extension VisualStatus on StatusTarefa {
  String get rotulo => switch (this) {
        StatusTarefa.pendente => 'Pendente',
        StatusTarefa.concluida => 'Concluída',
        StatusTarefa.naoConcluida => 'Não concluída',
      };

  IconData get icone => switch (this) {
        StatusTarefa.pendente => Icons.radio_button_unchecked_rounded,
        StatusTarefa.concluida => Icons.check_circle_rounded,
        StatusTarefa.naoConcluida => Icons.cancel_rounded,
      };

  Color cor(ColorScheme cores) => switch (this) {
        StatusTarefa.pendente => cores.outline,
        StatusTarefa.concluida => const Color(0xFF22C55E),
        StatusTarefa.naoConcluida => cores.error,
      };
}

Future<EscolhaStatus?> abrirSeletorStatus(
  BuildContext context, {
  required Tarefa tarefa,
  required DateTime dia,
}) {
  return abrirFolhaInferior<EscolhaStatus>(
    context,
    (_) => _SeletorStatus(tarefa: tarefa, dia: dia),
  );
}

class _SeletorStatus extends StatefulWidget {
  const _SeletorStatus({required this.tarefa, required this.dia});

  final Tarefa tarefa;
  final DateTime dia;

  @override
  State<_SeletorStatus> createState() => _SeletorStatusState();
}

class _SeletorStatusState extends State<_SeletorStatus> {
  final _form = GlobalKey<FormState>();
  late final RegistroStatus? _atual = widget.tarefa.registroEm(widget.dia);
  late StatusTarefa _status = _atual?.status ?? StatusTarefa.concluida;
  late final _justificativa =
      TextEditingController(text: _atual?.justificativa);

  @override
  void dispose() {
    _justificativa.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (_status == StatusTarefa.naoConcluida &&
        !_form.currentState!.validate()) {
      return;
    }
    Navigator.pop<EscolhaStatus>(
        context, (status: _status, justificativa: _justificativa.text));
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final dataTexto =
        DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(widget.dia);

    return Form(
      key: _form,
      child: CorpoFolha(
        rodape: [
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: _status.cor(cores),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _confirmar,
            child: Text('Marcar como ${_status.rotulo.toLowerCase()}',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          if (_atual != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => Navigator.pop<EscolhaStatus>(
                  context, (status: StatusTarefa.pendente, justificativa: '')),
              icon: const Icon(Icons.undo_rounded),
              label: const Text('Voltar para pendente'),
            ),
          ],
        ],
        children: [
          Text('Status da tarefa',
              style:
                  texto.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${widget.tarefa.titulo} · $dataTexto',
              style: texto.bodyMedium?.copyWith(color: cores.onSurfaceVariant)),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final s in [
                StatusTarefa.concluida,
                StatusTarefa.naoConcluida
              ]) ...[
                Expanded(
                    child: _OpcaoStatus(
                  status: s,
                  selecionado: _status == s,
                  aoTocar: () => setState(() => _status = s),
                )),
                if (s == StatusTarefa.concluida) const SizedBox(width: 12),
              ],
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _status != StatusTarefa.naoConcluida
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextFormField(
                      controller: _justificativa,
                      autofocus: _atual?.status != StatusTarefa.naoConcluida,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Justificativa *',
                        hintText: 'Por que a tarefa não foi concluída?',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.isEmpty) {
                          return 'Informe a justificativa para não concluir';
                        }
                        if (t.length < 5) {
                          return 'Descreva um pouco melhor o motivo';
                        }
                        return null;
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _OpcaoStatus extends StatelessWidget {
  const _OpcaoStatus(
      {required this.status, required this.selecionado, required this.aoTocar});

  final StatusTarefa status;
  final bool selecionado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final cor = status.cor(cores);
    return Material(
      color: selecionado
          ? cor.withValues(alpha: 0.15)
          : cores.surfaceContainerHighest.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side:
            BorderSide(color: selecionado ? cor : Colors.transparent, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(
            children: [
              Icon(status.icone, color: cor, size: 32),
              const SizedBox(height: 6),
              Text(status.rotulo,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selecionado ? cor : null)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lista dos status registrados de uma tarefa, para consulta.
class HistoricoStatus extends StatelessWidget {
  const HistoricoStatus({super.key, required this.tarefa});

  final Tarefa tarefa;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final historico = tarefa.historico;
    if (historico.isEmpty) {
      return Text('Nenhum status registrado ainda.',
          style: texto.bodyMedium?.copyWith(color: cores.onSurfaceVariant));
    }
    return Column(
      children: [
        for (final e in historico)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: e.value.status.cor(cores).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border(
                  left: BorderSide(color: e.value.status.cor(cores), width: 3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(e.value.status.icone,
                        size: 18, color: e.value.status.cor(cores)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${DateFormat('dd/MM/yyyy (EEE)', 'pt_BR').format(DateTime.parse(e.key))} · ${e.value.status.rotulo}',
                        style: texto.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                if (e.value.justificativa.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(e.value.justificativa, style: texto.bodyMedium),
                ],
                const SizedBox(height: 4),
                Text(
                  'Registrado em ${DateFormat("dd/MM/yyyy 'às' HH:mm").format(e.value.registradoEm)}',
                  style:
                      texto.labelSmall?.copyWith(color: cores.onSurfaceVariant),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
