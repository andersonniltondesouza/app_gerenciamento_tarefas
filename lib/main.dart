import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/repositorio_tarefas.dart';
import 'services/servico_notificacao.dart';
import 'ui/tela_inicio.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  await ServicoNotificacao.inicializar();
  final repositorio = RepositorioTarefas();
  runApp(MeuPlanejadorApp(repositorio: repositorio));
  await repositorio.carregar();
}

class MeuPlanejadorApp extends StatelessWidget {
  const MeuPlanejadorApp({super.key, required this.repositorio});

  final RepositorioTarefas repositorio;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meu Planejador',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      theme: Tema.claro,
      darkTheme: Tema.escuro,
      themeMode: ThemeMode.system,
      home: TelaInicio(repositorio: repositorio),
    );
  }
}
