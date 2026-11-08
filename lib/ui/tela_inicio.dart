import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../data/repositorio_tarefas.dart';
import '../models/tarefa.dart';
import '../services/servico_notificacao.dart';
import 'cartao_tarefa.dart';
import 'editor_tarefa.dart';
import 'folha_inferior.dart';
import 'tela_projetos.dart';
import 'seletor_status.dart';

class TelaInicio extends StatefulWidget {
  const TelaInicio({super.key, required this.repositorio});

  final RepositorioTarefas repositorio;

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> with WidgetsBindingObserver {
  RepositorioTarefas get _repo => widget.repositorio;

  DateTime _diaSelecionado = soData(DateTime.now());
  DateTime _mesFocado = DateTime.now();
  CalendarFormat _formato = CalendarFormat.week;
  StatusLembretes? _status;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Atualiza "próxima tarefa em X min" e os horários atrasados.
    _relogio =
        Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
    _iniciarPermissoes();
  }

  Future<void> _iniciarPermissoes() async {
    await ServicoNotificacao.solicitarPermissoes();
    await _atualizarStatus();
  }

  Future<void> _atualizarStatus() async {
    final s = await ServicoNotificacao.status();
    if (mounted) setState(() => _status = s);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _atualizarStatus();
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _abrirEditor([Tarefa? tarefa]) async {
    final resultado = await abrirEditorTarefa(context,
        repositorio: _repo, tarefa: tarefa, dia: _diaSelecionado);
    if (resultado == null) return;
    if (resultado.excluir) {
      await _excluir(resultado.tarefa);
    } else {
      await _repo.salvar(resultado.tarefa);
      final t = resultado.tarefa;
      if (t.hora != null && t.notificar && !(_status?.tudoOk ?? true)) {
        _avisar(
            'Tarefa salva, mas os lembretes podem não chegar. Confira as permissões.');
      }
    }
  }

  Future<void> _mudarStatus(Tarefa tarefa) async {
    final dia = _diaSelecionado;
    final escolha = await abrirSeletorStatus(context, tarefa: tarefa, dia: dia);
    if (escolha == null) return;
    await _repo.definirStatus(tarefa, dia, escolha.status,
        justificativa: escolha.justificativa);
  }

  Future<void> _excluir(Tarefa tarefa) async {
    await _repo.remover(tarefa.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('"${tarefa.titulo}" excluída'),
        action: SnackBarAction(
            label: 'Desfazer', onPressed: () => _repo.salvar(tarefa)),
      ));
  }

  void _avisar(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        final tarefas = _repo.doDia(_diaSelecionado);
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _cabecalho(context)),
                if (_status != null && !_status!.tudoOk)
                  SliverToBoxAdapter(child: _bannerPermissoes(context)),
                SliverToBoxAdapter(child: _proximaTarefa(context)),
                SliverToBoxAdapter(child: _calendario(context)),
                SliverToBoxAdapter(child: _resumoDoDia(context, tarefas)),
                if (!_repo.carregado)
                  const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()))
                else if (tarefas.isEmpty)
                  SliverFillRemaining(
                      hasScrollBody: false, child: _vazio(context))
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                        16, 0, 16, espacoFinalLista(context)),
                    sliver: SliverList.separated(
                      itemCount: tarefas.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          _itemTarefa(context, tarefas[i]),
                    ),
                  ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _abrirEditor(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nova tarefa'),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ seções

  Widget _cabecalho(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final h = DateTime.now().hour;
    final saudacao = h < 12 ? 'Bom dia' : (h < 18 ? 'Boa tarde' : 'Boa noite');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat("EEEE, d 'de' MMMM", 'pt_BR')
                      .format(DateTime.now()),
                  style: texto.labelLarge?.copyWith(color: cores.primary),
                ),
                const SizedBox(height: 2),
                Text('$saudacao!',
                    style: texto.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (op) async {
              if (op == 'projetos') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TelaProjetos(repositorio: _repo)),
                );
              } else if (op == 'teste') {
                await ServicoNotificacao.testar();
                _avisar(
                    'Notificação de teste chegará em 10 segundos. Pode bloquear a tela!');
              } else {
                await ServicoNotificacao.solicitarPermissoes();
                await _atualizarStatus();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'projetos',
                child: ListTile(
                    leading: Icon(Icons.folder_outlined),
                    title: Text('Projetos')),
              ),
              PopupMenuItem(
                value: 'teste',
                child: ListTile(
                    leading: Icon(Icons.notifications_outlined),
                    title: Text('Testar notificação')),
              ),
              PopupMenuItem(
                value: 'permissoes',
                child: ListTile(
                    leading: Icon(Icons.shield_outlined),
                    title: Text('Permissões de lembrete')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bannerPermissoes(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final s = _status!;
    final pendencias = [
      if (!s.notificacoes) 'permitir notificações',
      if (!s.alarmesExatos) 'permitir alarmes e lembretes',
      if (!s.semRestricaoBateria) 'liberar uso de bateria sem restrições',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: cores.errorContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await ServicoNotificacao.solicitarPermissoes();
            await _atualizarStatus();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.notifications_off_outlined,
                    color: cores.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Lembretes podem não chegar',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: cores.onErrorContainer)),
                      const SizedBox(height: 2),
                      Text('Toque para ${pendencias.join(', ')}.',
                          style: TextStyle(
                              fontSize: 12.5, color: cores.onErrorContainer)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: cores.onErrorContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _proximaTarefa(BuildContext context) {
    final proxima = _repo.proxima();
    if (proxima == null) return const SizedBox.shrink();
    final cores = Theme.of(context).colorScheme;
    final falta = proxima.quando.difference(DateTime.now());
    final emQuanto = falta.inMinutes < 1
        ? 'agora'
        : falta.inMinutes < 60
            ? 'em ${falta.inMinutes} min'
            : 'em ${falta.inHours} h ${falta.inMinutes % 60} min';
    final cor = proxima.tarefa.corVisual;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              cor,
              Color.lerp(cor, cores.primary, 0.5)!.withValues(alpha: 0.75)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.bolt_rounded, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('PRÓXIMA · ${emQuanto.toUpperCase()}',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1)),
                  const SizedBox(height: 2),
                  Text(proxima.tarefa.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Text(proxima.tarefa.horaTexto!,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _calendario(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TableCalendar<Tarefa>(
            locale: 'pt_BR',
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2035, 12, 31),
            focusedDay: _mesFocado,
            calendarFormat: _formato,
            startingDayOfWeek: StartingDayOfWeek.sunday,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Mês',
              CalendarFormat.week: 'Semana',
            },
            onFormatChanged: (f) => setState(() => _formato = f),
            selectedDayPredicate: (d) => isSameDay(_diaSelecionado, d),
            onDaySelected: (sel, foc) => setState(() {
              _diaSelecionado = soData(sel);
              _mesFocado = foc;
            }),
            onPageChanged: (foc) => _mesFocado = foc,
            eventLoader: _repo.doDia,
            headerStyle: HeaderStyle(
              titleCentered: false,
              formatButtonShowsNext: false,
              titleTextFormatter: (d, l) {
                final s = DateFormat('MMMM yyyy', l).format(d);
                return s[0].toUpperCase() + s.substring(1);
              },
              titleTextStyle:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              formatButtonDecoration: BoxDecoration(
                color: cores.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              formatButtonTextStyle:
                  TextStyle(color: cores.onPrimaryContainer, fontSize: 13),
              leftChevronIcon: const Icon(Icons.chevron_left_rounded),
              rightChevronIcon: const Icon(Icons.chevron_right_rounded),
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle:
                  TextStyle(color: cores.onSurfaceVariant, fontSize: 12),
              weekendStyle: TextStyle(
                  color: cores.primary.withValues(alpha: 0.8), fontSize: 12),
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              selectedDecoration:
                  BoxDecoration(color: cores.primary, shape: BoxShape.circle),
              selectedTextStyle: TextStyle(
                  color: cores.onPrimary, fontWeight: FontWeight.w700),
              todayDecoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: cores.primary, width: 1.5),
              ),
              todayTextStyle:
                  TextStyle(color: cores.primary, fontWeight: FontWeight.w700),
            ),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, dia, eventos) {
                if (eventos.isEmpty) return null;
                return Positioned(
                  bottom: 4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in eventos.take(3))
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: switch (t.statusEm(dia)) {
                              StatusTarefa.concluida => cores.outlineVariant,
                              StatusTarefa.naoConcluida => cores.error,
                              StatusTarefa.pendente => t.corVisual,
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _resumoDoDia(BuildContext context, List<Tarefa> tarefas) {
    final texto = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final hoje = soData(DateTime.now());
    final concluidas =
        tarefas.where((t) => t.concluidaEm(_diaSelecionado)).length;
    final naoConcluidas = tarefas
        .where((t) => t.statusEm(_diaSelecionado) == StatusTarefa.naoConcluida)
        .length;
    final titulo = _diaSelecionado == hoje
        ? 'Hoje'
        : _diaSelecionado == hoje.add(const Duration(days: 1))
            ? 'Amanhã'
            : DateFormat("EEEE, d/MM", 'pt_BR').format(_diaSelecionado);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titulo[0].toUpperCase() + titulo.substring(1),
                    style: texto.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (tarefas.isNotEmpty)
                Text('$concluidas de ${tarefas.length} concluídas',
                    style: texto.labelLarge
                        ?.copyWith(color: cores.onSurfaceVariant)),
            ],
          ),
          if (naoConcluidas > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$naoConcluidas não concluída${naoConcluidas > 1 ? 's' : ''} com justificativa',
                style: texto.labelMedium?.copyWith(color: cores.error),
              ),
            ),
          if (tarefas.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: concluidas / tarefas.length),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  backgroundColor: cores.surfaceContainerHighest,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _itemTarefa(BuildContext context, Tarefa tarefa) {
    final cores = Theme.of(context).colorScheme;
    final momento = tarefa.momentoEm(_diaSelecionado);
    return Dismissible(
      key: ValueKey('${tarefa.id}-${chaveDia(_diaSelecionado)}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
            color: cores.error, borderRadius: BorderRadius.circular(16)),
        child: Icon(Icons.delete_outline_rounded, color: cores.onError),
      ),
      confirmDismiss: (_) async {
        if (tarefa.recorrencia == Recorrencia.unica) return true;
        return await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Excluir tarefa recorrente?'),
                content: Text(
                    'Todas as ocorrências de "${tarefa.titulo}" serão removidas.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Excluir')),
                ],
              ),
            ) ??
            false;
      },
      onDismissed: (_) => _excluir(tarefa),
      child: CartaoTarefa(
        tarefa: tarefa,
        registro: tarefa.registroEm(_diaSelecionado),
        atrasada: momento != null && momento.isBefore(DateTime.now()),
        aoMudarStatus: () => _mudarStatus(tarefa),
        aoTocar: () => _abrirEditor(tarefa),
      ),
    );
  }

  Widget _vazio(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          32, 24, 32, espacoFinalLista(context, botaoFlutuante: 120)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
                color: cores.primaryContainer.withValues(alpha: 0.5),
                shape: BoxShape.circle),
            child:
                Icon(Icons.wb_sunny_outlined, size: 40, color: cores.primary),
          ),
          const SizedBox(height: 16),
          Text('Dia livre!',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Toque em "Nova tarefa" para planejar algo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cores.onSurfaceVariant)),
        ],
      ),
    );
  }
}
