import 'package:flutter/material.dart';

/// Abre uma folha inferior que respeita o teclado e a barra de navegação do
/// sistema (botões ou gestos), para que nenhum botão fique escondido atrás dela.
Future<T?> abrirFolhaInferior<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // Aplica só a margem superior; a inferior é tratada abaixo.
    useSafeArea: true,
    builder: (contexto) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(contexto).bottom),
      // Com o teclado aberto o Flutter zera o padding inferior, então a barra
      // de navegação só é somada quando ele está fechado.
      child: SafeArea(top: false, child: builder(contexto)),
    ),
  );
}

/// Corpo padrão das folhas: conteúdo rolável e um rodapé fixo com as ações,
/// sempre visível acima da barra de navegação.
class CorpoFolha extends StatelessWidget {
  const CorpoFolha({super.key, required this.children, required this.rodape});

  final List<Widget> children;
  final List<Widget> rodape;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            children: children,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rodape,
          ),
        ),
      ],
    );
  }
}

/// Espaço que uma lista precisa no fim para não ficar atrás do botão flutuante
/// nem da barra de navegação.
double espacoFinalLista(BuildContext context, {double botaoFlutuante = 96}) =>
    botaoFlutuante + MediaQuery.paddingOf(context).bottom;
