# Meu Planejador

App Flutter para organizar a rotina: agende tarefas, receba lembretes no celular e acompanhe o que foi (ou não) concluído.

## Funcionalidades

- **Calendário** com visão de semana ou mês e marcadores coloridos por tarefa
- **Tarefas recorrentes**: única, diária, semanal (vários dias) ou mensal (ex.: 2ª terça do mês)
- **Lembretes** no horário e com aviso prévio configurável (5 min a 2 h)
- **Status por dia**: concluída ou não concluída — esta última exige uma **justificativa**, que fica salva no histórico da tarefa
- Cartão de **próxima tarefa**, progresso do dia, tema claro/escuro automático

## Estrutura

```
lib/
├── main.dart                     # inicialização e tema
├── models/tarefa.dart            # modelo, recorrência e status
├── data/repositorio_tarefas.dart # persistência (SharedPreferences)
├── services/servico_notificacao.dart # agendamento dos lembretes
└── ui/                           # telas e componentes
```

## Executando

```bash
flutter pub get
flutter run            # celular conectado via USB
flutter run -d edge    # navegador (sem notificações)
flutter build apk --release
```

## Notificações no Android

O app pede permissão para notificações, alarmes exatos e uso de bateria sem restrições. Em aparelhos Samsung, adicione o app também em **Configurações → Bateria → Limites de uso em segundo plano → Apps que nunca hibernam** para que os lembretes não sejam atrasados.
