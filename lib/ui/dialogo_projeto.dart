import 'package:flutter/material.dart';

import '../data/repositorio_tarefas.dart';
import '../models/projeto.dart';
import '../models/tarefa.dart';

/// Cria ([projeto] nulo) ou edita um projeto. Retorna o projeto salvo.
Future<Projeto?> abrirDialogoProjeto(
  BuildContext context,
  RepositorioTarefas repositorio, {
  Projeto? projeto,
}) {
  return showDialog<Projeto>(
    context: context,
    builder: (_) => _DialogoProjeto(repositorio: repositorio, projeto: projeto),
  );
}

class _DialogoProjeto extends StatefulWidget {
  const _DialogoProjeto({required this.repositorio, this.projeto});

  final RepositorioTarefas repositorio;
  final Projeto? projeto;

  @override
  State<_DialogoProjeto> createState() => _DialogoProjetoState();
}

class _DialogoProjetoState extends State<_DialogoProjeto> {
  late final _nome = TextEditingController(text: widget.projeto?.nome);
  late int _cor = widget.projeto?.cor ?? 0;
  String? _erro;
  bool _salvando = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final projeto = Projeto(nome: _nome.text, cor: _cor);
    final erro = await widget.repositorio
        .salvarProjeto(projeto, anterior: widget.projeto);
    if (!mounted) return;
    if (erro != null) {
      setState(() {
        _erro = erro;
        _salvando = false;
      });
      return;
    }
    Navigator.pop(context, projeto.copyWith(nome: _nome.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.projeto == null ? 'Novo projeto' : 'Editar projeto'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _salvar(),
            onChanged: (_) {
              if (_erro != null) setState(() => _erro = null);
            },
            decoration: InputDecoration(
              hintText: 'Nome do projeto',
              prefixIcon: const Icon(Icons.folder_outlined),
              errorText: _erro,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < coresTarefa.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _cor = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 30,
                    height: 30,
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
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
