import 'package:app_gerenciador_tarefas/data/repositorio_tarefas.dart';
import 'package:app_gerenciador_tarefas/models/projeto.dart';
import 'package:app_gerenciador_tarefas/models/tarefa.dart';
import 'package:app_gerenciador_tarefas/ui/editor_tarefa.dart';
import 'package:app_gerenciador_tarefas/ui/folha_inferior.dart';
import 'package:app_gerenciador_tarefas/ui/seletor_status.dart';
import 'package:app_gerenciador_tarefas/ui/tela_projeto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abre [abrir] num celular de 360x780 com barra de navegação de 48 px e
/// confere que o botão principal fica inteiro acima dela.
Future<void> conferirRodape(
  WidgetTester tester,
  Future<void> Function(BuildContext) abrir,
  String botao,
) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
              onPressed: () => abrir(context), child: const Text('abrir')),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();

  final retangulo = tester.getRect(find.widgetWithText(FilledButton, botao));
  expect(retangulo.bottom, lessThanOrEqualTo(780 - 48),
      reason: 'o botão "$botao" ficou atrás da barra de navegação');
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets(
      'editor de tarefa: projetos aparecem e o botão fica acima da barra',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RepositorioTarefas();
    await repo.carregar();
    await repo.salvarProjeto(const Projeto(nome: 'Faculdade', cor: 2));

    await conferirRodape(
      tester,
      (c) =>
          abrirEditorTarefa(c, repositorio: repo, dia: DateTime(2026, 11, 8)),
      'Criar tarefa',
    );
    final lista = find
        .descendant(
            of: find.byType(CorpoFolha), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(find.text('Novo projeto'), 150,
        scrollable: lista);
    expect(find.text('Faculdade'), findsOneWidget);

    // Duração personalizada: 1 h 20 min pelo diálogo "Outra".
    await tester.scrollUntilVisible(find.text('Outra'), -150,
        scrollable: lista);
    await tester.tap(find.text('Outra'));
    await tester.pumpAndSettle();
    final subir = find.byIcon(Icons.keyboard_arrow_up_rounded);
    await tester.tap(subir.first); // +1 hora
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.tap(subir.last); // +5 minutos
      await tester.pump();
    }
    await tester.pump();
    await tester.tap(find.text('Definir 1 h 20 min'));
    await tester.pumpAndSettle();
    expect(find.text('1 h 20 min'), findsOneWidget);
  });

  testWidgets('seletor de status: botão fica acima da barra', (tester) async {
    final tarefa =
        Tarefa(id: 1, titulo: 'Estudar', data: DateTime(2026, 11, 8));
    await conferirRodape(
      tester,
      (c) => abrirSeletorStatus(c, tarefa: tarefa, dia: DateTime(2026, 11, 8)),
      'Marcar como concluída',
    );
  });

  testWidgets('tela do projeto: abas, justificativa e nova tarefa vinculada',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final ontem = soData(DateTime.now()).subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({});
    final repo = RepositorioTarefas();
    await repo.carregar();
    await repo.salvarProjeto(const Projeto(nome: 'Faculdade', cor: 1));
    await repo.salvar(Tarefa(
      id: 1,
      titulo: 'Entregar relatório',
      data: ontem,
      projeto: 'Faculdade',
      registros: {
        chaveDia(ontem): RegistroStatus(
            status: StatusTarefa.naoConcluida,
            registradoEm: ontem,
            justificativa: 'Professor adiou a entrega para a próxima semana'),
      },
    ));

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: TelaProjeto(
          repositorio: repo, projeto: repo.projetoPorNome('Faculdade')!),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Não concluídas'), findsOneWidget);
    await tester.tap(find.text('Não concluídas'));
    await tester.pumpAndSettle();
    expect(find.text('Professor adiou a entrega para a próxima semana'),
        findsOneWidget);

    await tester.tap(find.text('Nova tarefa'));
    await tester.pumpAndSettle();
    final chipProjeto = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Faculdade', skipOffstage: false));
    expect(chipProjeto.selected, isTrue);
  });
}
