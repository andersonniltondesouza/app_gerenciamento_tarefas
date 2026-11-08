import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/repositorio_tarefas.dart';
import '../models/tarefa.dart';
import 'dialogo_projeto.dart';
import 'folha_inferior.dart';
import 'seletor_status.dart';

typedef ResultadoEditor = ({Tarefa tarefa, bool excluir});

Future<ResultadoEditor?> abrirEditorTarefa(
  BuildContext context, {
  required RepositorioTarefas repositorio,
  Tarefa? tarefa,
  required DateTime dia,
  String? projetoInicial,
}) {
  return abrirFolhaInferior<ResultadoEditor>(
    context,
    (_) => EditorTarefa(
      repositorio: repositorio,
      tarefa: tarefa,
      dia: dia,
      projetoInicial: projetoInicial,
    ),
  );
}

class EditorTarefa extends StatefulWidget {
  const EditorTarefa({
    super.key,
    required this.repositorio,
    this.tarefa,
    required this.dia,
    this.projetoInicial,
  });

  final RepositorioTarefas repositorio;
  final Tarefa? tarefa;
  final DateTime dia;

  /// Projeto já selecionado ao criar uma tarefa (ex.: a partir da tela do projeto).
  final String? projetoInicial;

  @override
  State<EditorTarefa> createState() => _EditorTarefaState();
}

class _EditorTarefaState extends State<EditorTarefa> {
  final _form = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.tarefa?.titulo);
  late String _projeto = widget.tarefa?.projeto ?? widget.projetoInicial ?? '';
  late final _descricao = TextEditingController(text: widget.tarefa?.descricao);
  late int _duracao = widget.tarefa?.duracaoMinutos ?? 0;

  late DateTime _data = widget.tarefa?.data ?? soData(widget.dia);
  late TimeOfDay? _hora = widget.tarefa?.hora;
  late Recorrencia _recorrencia =
      widget.tarefa?.recorrencia ?? Recorrencia.unica;
  late Set<int> _diasSemana = {...?widget.tarefa?.diasSemana};
  late int _lembrete = widget.tarefa?.lembreteMinutos ?? 15;
  late bool _notificar = widget.tarefa?.notificar ?? true;
  late int _cor = widget.tarefa?.cor ??
      widget.repositorio.projetoPorNome(widget.projetoInicial ?? '')?.cor ??
      0;
  bool _maisDetalhes = false;

  bool get _editando => widget.tarefa != null;

  @override
  void initState() {
    super.initState();
    if (_diasSemana.isEmpty) _diasSemana = {_data.weekday};
    final t = widget.tarefa;
    _maisDetalhes = t != null && t.descricao.isNotEmpty;
  }

  @override
  void dispose() {
    for (final c in [_titulo, _descricao]) {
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

  Future<void> _duracaoPersonalizada() async {
    final minutos = await showDialog<int>(
      context: context,
      builder: (_) => _DialogoDuracao(inicial: _duracao),
    );
    if (minutos != null) setState(() => _duracao = minutos);
  }

  Future<void> _novoProjeto() async {
    final criado = await abrirDialogoProjeto(context, widget.repositorio);
    if (criado != null) {
      setState(() {
        _projeto = criado.nome;
        _cor = criado.cor;
      });
    }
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
        projeto: _projeto,
        descricao: _descricao.text.trim(),
        hora: _hora,
        limparHora: _hora == null,
        duracaoMinutos: _duracao,
        recorrencia: _recorrencia,
        diasSemana:
            _recorrencia == Recorrencia.semanal ? _diasSemana : {_data.weekday},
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
    final projetos = widget.repositorio.projetos;

    return Form(
      key: _form,
      child: CorpoFolha(
        rodape: [
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _salvar,
            child: Text(_editando ? 'Salvar alterações' : 'Criar tarefa',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ],
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_editando ? 'Editar tarefa' : 'Nova tarefa',
                    style: texto.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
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
            decoration:
                const InputDecoration(hintText: 'O que você precisa fazer?'),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Dê um nome para a tarefa'
                : null,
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
                label:
                    Text(DateFormat("EEE, d 'de' MMM", 'pt_BR').format(_data)),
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
                onDeleted:
                    _hora == null ? null : () => setState(() => _hora = null),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: _Rotulo('Duração')),
              if (_hora != null && _duracao > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'termina às ${Tarefa(id: 0, titulo: '', data: _data, hora: _hora, duracaoMinutos: _duracao).horaFimTexto}',
                    style: texto.labelMedium?.copyWith(color: cores.primary),
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Sem duração'),
                selected: _duracao == 0,
                onSelected: (_) => setState(() => _duracao = 0),
              ),
              for (final m in opcoesDuracao)
                ChoiceChip(
                  label: Text(formatarDuracao(m)),
                  selected: _duracao == m,
                  onSelected: (_) => setState(() => _duracao = m),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.edit_outlined, size: 16),
                label: Text(_duracao > 0 && !opcoesDuracao.contains(_duracao)
                    ? formatarDuracao(_duracao)
                    : 'Outra'),
                selected: _duracao > 0 && !opcoesDuracao.contains(_duracao),
                showCheckmark: false,
                onSelected: (_) => _duracaoPersonalizada(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _Rotulo('Repetir'),
          SegmentedButton<Recorrencia>(
            showSelectedIcon: false,
            segments: [
              for (final r in Recorrencia.values)
                ButtonSegment(
                    value: r,
                    label: Text(r == Recorrencia.unica ? 'Não' : r.rotulo)),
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
                    style: texto.bodySmall
                        ?.copyWith(color: cores.onSurfaceVariant),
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
                Switch(
                    value: _notificar,
                    onChanged: (v) => setState(() => _notificar = v)),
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
          const _Rotulo('Projeto'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Nenhum'),
                selected: _projeto.isEmpty,
                onSelected: (_) => setState(() => _projeto = ''),
              ),
              for (final p in projetos)
                ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: p.corVisual, radius: 6),
                  label: Text(p.nome),
                  selected: _projeto == p.nome,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _projeto = p.nome;
                    _cor = p.cor;
                  }),
                ),
              // Projeto de uma tarefa que não está mais na lista salva.
              if (_projeto.isNotEmpty &&
                  !projetos.any((p) => p.nome == _projeto))
                ChoiceChip(
                    label: Text(_projeto), selected: true, onSelected: (_) {}),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Novo projeto'),
                onPressed: _novoProjeto,
              ),
            ],
          ),
          const SizedBox(height: 20),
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
                    child: _cor == i
                        ? const Icon(Icons.check, size: 18, color: Colors.white)
                        : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            style: TextButton.styleFrom(
                alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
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
                        controller: _descricao,
                        maxLines: 3,
                        minLines: 1,
                        decoration: const InputDecoration(
                          hintText: 'Descrição',
                          prefixIcon: Icon(Icons.notes_rounded),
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
              title: Text(
                  'Histórico de status (${widget.tarefa!.registros.length})'),
              initiallyExpanded: widget.tarefa!.registros.values
                  .any((r) => r.status == StatusTarefa.naoConcluida),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [HistoricoStatus(tarefa: widget.tarefa!)],
            ),
          ],
        ],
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
                color: selecionados.contains(d)
                    ? cores.primary
                    : cores.surfaceContainerHighest,
              ),
              child: Text(
                letras[d - 1],
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selecionados.contains(d)
                      ? cores.onPrimary
                      : cores.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Escolha livre de duração em horas e minutos. Retorna o total em minutos.
class _DialogoDuracao extends StatefulWidget {
  const _DialogoDuracao({required this.inicial});

  final int inicial;

  @override
  State<_DialogoDuracao> createState() => _DialogoDuracaoState();
}

class _DialogoDuracaoState extends State<_DialogoDuracao> {
  late int _horas = widget.inicial ~/ 60;
  late int _minutos = widget.inicial % 60;

  int get _total => _horas * 60 + _minutos;

  Widget _contador(String rotulo, int valor, int maximo, int passo,
      ValueChanged<int> aoMudar) {
    final texto = Theme.of(context).textTheme;
    return Column(
      children: [
        IconButton.filledTonal(
          onPressed:
              valor + passo <= maximo ? () => aoMudar(valor + passo) : null,
          icon: const Icon(Icons.keyboard_arrow_up_rounded),
        ),
        Text('$valor',
            style: texto.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
        Text(rotulo, style: texto.labelMedium),
        IconButton.filledTonal(
          onPressed: valor - passo >= 0 ? () => aoMudar(valor - passo) : null,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Duração'),
      content: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _contador('horas', _horas, 23, 1, (v) => setState(() => _horas = v)),
          _contador(
              'minutos', _minutos, 55, 5, (v) => setState(() => _minutos = v)),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
          onPressed: _total == 0 ? null : () => Navigator.pop(context, _total),
          child: Text(
              _total == 0 ? 'Definir' : 'Definir ${formatarDuracao(_total)}'),
        ),
      ],
    );
  }
}
