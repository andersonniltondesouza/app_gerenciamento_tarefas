import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tarefa.dart';
import 'seletor_status.dart';

typedef ResultadoEditor = ({Tarefa tarefa, bool excluir});

Future<ResultadoEditor?> abrirEditorTarefa(
  BuildContext context, {
  Tarefa? tarefa,
  required DateTime dia,
}) {
  return showModalBottomSheet<ResultadoEditor>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => EditorTarefa(tarefa: tarefa, dia: dia),
  );
}

class EditorTarefa extends StatefulWidget {
  const EditorTarefa({super.key, this.tarefa, required this.dia});

  final Tarefa? tarefa;
  final DateTime dia;

  @override
  State<EditorTarefa> createState() => _EditorTarefaState();
}

class _EditorTarefaState extends State<EditorTarefa> {
  final _form = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.tarefa?.titulo);
  late final _projeto = TextEditingController(text: widget.tarefa?.projeto);
  late final _descricao = TextEditingController(text: widget.tarefa?.descricao);
  late final _duracao = TextEditingController(text: widget.tarefa?.duracao);

  late DateTime _data = widget.tarefa?.data ?? soData(widget.dia);
  late TimeOfDay? _hora = widget.tarefa?.hora;
  late Recorrencia _recorrencia = widget.tarefa?.recorrencia ?? Recorrencia.unica;
  late Set<int> _diasSemana = {...?widget.tarefa?.diasSemana};
  late int _lembrete = widget.tarefa?.lembreteMinutos ?? 15;
  late bool _notificar = widget.tarefa?.notificar ?? true;
  late int _cor = widget.tarefa?.cor ?? 0;
  bool _maisDetalhes = false;

  bool get _editando => widget.tarefa != null;

  @override
  void initState() {
    super.initState();
    if (_diasSemana.isEmpty) _diasSemana = {_data.weekday};
    final t = widget.tarefa;
    _maisDetalhes = t != null && (t.projeto.isNotEmpty || t.descricao.isNotEmpty || t.duracao.isNotEmpty);
  }

  @override
  void dispose() {
    for (final c in [_titulo, _projeto, _descricao, _duracao]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _escolherData() async {
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (escolhida != null) setState(() => _data = escolhida);
  }

  Future<void> _escolherHora() async {
    final escolhida = await showTimePicker(
      context: context,
      initialTime: _hora ?? TimeOfDay.now(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (escolhida != null) setState(() => _hora = escolhida);
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final base = Tarefa(
      id: widget.tarefa?.id ?? DateTime.now().millisecondsSinceEpoch,
      titulo: _titulo.text.trim(),
      data: _data,
      registros: widget.tarefa?.registros,
    );
    Navigator.pop<ResultadoEditor>(context, (
      tarefa: base.copyWith(
        projeto: _projeto.text.trim(),
        descricao: _descricao.text.trim(),
        hora: _hora,
        limparHora: _hora == null,
        duracao: _duracao.text.trim(),
        recorrencia: _recorrencia,
        diasSemana: _recorrencia == Recorrencia.semanal ? _diasSemana : {_data.weekday},
        lembreteMinutos: _lembrete,
        notificar: _notificar,
        cor: _cor,
      ),
      excluir: false,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final hoje = soData(DateTime.now());
    final amanha = hoje.add(const Duration(days: 1));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_editando ? 'Editar tarefa' : 'Nova tarefa',
                      style: texto.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
                if (_editando)
                  IconButton(
                    tooltip: 'Excluir',
                    icon: Icon(Icons.delete_outline_rounded, color: cores.error),
                    onPressed: () => Navigator.pop<ResultadoEditor>(
                        context, (tarefa: widget.tarefa!, excluir: true)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titulo,
              autofocus: !_editando,
              textCapitalization: TextCapitalization.sentences,
              style: texto.titleMedium,
              decoration: const InputDecoration(hintText: 'O que você precisa fazer?'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Dê um nome para a tarefa' : null,
            ),
            const SizedBox(height: 20),

            const _Rotulo('Quando'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Hoje'),
                  selected: _data == hoje,
                  onSelected: (_) => setState(() => _data = hoje),
                ),
                ChoiceChip(
                  label: const Text('Amanhã'),
                  selected: _data == amanha,
                  onSelected: (_) => setState(() => _data = amanha),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: Text(DateFormat("EEE, d 'de' MMM", 'pt_BR').format(_data)),
                  onPressed: _escolherData,
                ),
                InputChip(
                  avatar: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(_hora == null
                      ? 'Definir horário'
                      : '${_hora!.hour.toString().padLeft(2, '0')}:${_hora!.minute.toString().padLeft(2, '0')}'),
                  selected: _hora != null,
                  showCheckmark: false,
                  onPressed: _escolherHora,
                  onDeleted: _hora == null ? null : () => setState(() => _hora = null),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const _Rotulo('Repetir'),
            SegmentedButton<Recorrencia>(
              showSelectedIcon: false,
              segments: [
                for (final r in Recorrencia.values)
                  ButtonSegment(value: r, label: Text(r == Recorrencia.unica ? 'Não' : r.rotulo)),
              ],
              selected: {_recorrencia},
              onSelectionChanged: (s) => setState(() => _recorrencia = s.first),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: switch (_recorrencia) {
                Recorrencia.semanal => Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _SeletorDiasSemana(
                      selecionados: _diasSemana,
                      aoMudar: (d) => setState(() => _diasSemana = d),
                    ),
                  ),
                Recorrencia.mensal => Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Repete ${Tarefa(id: 0, titulo: '', data: _data, recorrencia: Recorrencia.mensal).descricaoRecorrencia.toLowerCase()}',
                      style: texto.bodySmall?.copyWith(color: cores.onSurfaceVariant),
                    ),
                  ),
                _ => const SizedBox(width: double.infinity),
              },
            ),
            const SizedBox(height: 20),

            if (_hora != null) ...[
              Row(
                children: [
                  const Expanded(child: _Rotulo('Lembrete')),
                  Switch(value: _notificar, onChanged: (v) => setState(() => _notificar = v)),
                ],
              ),
              if (_notificar)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final m in opcoesLembrete)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(rotuloLembrete(m)),
                            selected: _lembrete == m,
                            onSelected: (_) => setState(() => _lembrete = m),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
            ],

            const _Rotulo('Cor'),
            Row(
              children: [
                for (var i = 0; i < coresTarefa.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _cor = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(right: 12),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: coresTarefa[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _cor == i ? cores.onSurface : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: _cor == i ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            TextButton.icon(
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
              onPressed: () => setState(() => _maisDetalhes = !_maisDetalhes),
              icon: Icon(_maisDetalhes ? Icons.expand_less : Icons.expand_more),
              label: const Text('Mais detalhes'),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: !_maisDetalhes
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      children: [
                        TextFormField(
                          controller: _projeto,
                          decoration: const InputDecoration(
                            hintText: 'Projeto / assunto',
                            prefixIcon: Icon(Icons.folder_outlined),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _descricao,
                          maxLines: 3,
                          minLines: 1,
                          decoration: const InputDecoration(
                            hintText: 'Descrição',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _duracao,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            hintText: 'Duração (horas)',
                            prefixIcon: Icon(Icons.timelapse_rounded),
                          ),
                        ),
                      ],
                    ),
            ),
            if (_editando) ...[
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(Icons.history_rounded),
                title: Text('Histórico de status (${widget.tarefa!.registros.length})'),
                initiallyExpanded: widget.tarefa!.registros.values
                    .any((r) => r.status == StatusTarefa.naoConcluida),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                children: [HistoricoStatus(tarefa: widget.tarefa!)],
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _salvar,
              child: Text(_editando ? 'Salvar alterações' : 'Criar tarefa',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          texto.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                letterSpacing: 1.1,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
}

class _SeletorDiasSemana extends StatelessWidget {
  const _SeletorDiasSemana({required this.selecionados, required this.aoMudar});

  final Set<int> selecionados;
  final ValueChanged<Set<int>> aoMudar;

  @override
  Widget build(BuildContext context) {
    const letras = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
    final cores = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var d = 1; d <= 7; d++)
          InkResponse(
            onTap: () {
              final novo = {...selecionados};
              if (novo.contains(d)) {
                if (novo.length > 1) novo.remove(d);
              } else {
                novo.add(d);
              }
              aoMudar(novo);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selecionados.contains(d) ? cores.primary : cores.surfaceContainerHighest,
              ),
              child: Text(
                letras[d - 1],
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selecionados.contains(d) ? cores.onPrimary : cores.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
