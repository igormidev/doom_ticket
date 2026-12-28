# Agenda e hábitos do Doom Ticket

Uma **tarefa** pode se repetir e cada ocorrência tem seu próprio estado. Pagar a conta de luz, por exemplo, encerra a pendência daquele mês. Um **hábito** pode render bilhetes, como 20 segundos de tela por minuto de leitura. Concluir uma tarefa da agenda nunca altera a carteira.

## Conexão e permissões

Envie `POST` com `Content-Type: application/json` para a ação indicada nas tabelas. A base pública é `https://doomticket.serverpod.space/v1/`. Em desenvolvimento local, use `http://127.0.0.1:8082/v1/`.

| Cliente | Credencial | Acesso |
| --- | --- | --- |
| Aplicativo | Cabeçalho `Authorization: Bearer <token>` e campo `platform` com `ios` ou `mac` | Agenda, hábitos, carteira e ajustes da conta. Veja [sessões e API do aplicativo](api.md). |
| Agente HTTP | Campo `agentKey` no JSON, sem cabeçalho de autorização, `platform` ou `apiId` | Todas as ações da agenda e as três ações de hábitos para agentes. |
| [Servidor MCP](../mcp/server.mjs) | Chave configurada no Mac em **Ajustes → Agente pessoal · MCP** | As mesmas permissões do agente HTTP. A ferramenta envia a chave automaticamente. |

O aplicativo recebe `agentKey` no resultado privado de `state`. Para trocar a chave, use **Trocar chave** ou envie `rotateAgentKey` com `confirm` igual a `true` e um `requestId` no aplicativo autenticado. A resposta é o estado atualizado da conta. A chave anterior perde o acesso imediatamente. Para uma instalação própria do MCP, configure `DOOM_TICKET_URL` com a base terminada em `/v1/` e `DOOM_TICKET_KEY` no ambiente do processo.

**Proteja a chave e os identificadores de hábitos de API.** Guarde-os fora do repositório, de URLs e de logs. A chave permite ler títulos e descrições, alterar a agenda e conceder tempo dentro dos limites dos hábitos de API. As respostas do agente omitem fotos, coordenadas, apps selecionados, perguntas de análise, credenciais e e-mail. O agente não pode excluir hábitos, gastar bilhetes ou excluir a conta. Os identificadores da [integração anterior](api.md#agent-api) continuam válidos após trocar a chave.

### Datas e repetições de requisições

As respostas da agenda e das três ações de hábitos para agentes incluem `timezone` (fuso IANA da conta), `now` (instante UTC em ISO 8601) e `today` (data local `YYYY-MM-DD`). Consulte `plannerToday` antes de interpretar “amanhã”. Conte dias pelo calendário local, inclusive nas mudanças de horário de verão.

Em `plannerCreate`, `plannerSet`, `plannerStop`, `habitCreate`, `habitLog` e `habitCheck`, envie um UUID em `requestId` por operação. Se a conexão cair, repita o mesmo corpo com o mesmo UUID. Um UUID novo pode duplicar uma tarefa ou um crédito. A proteção vale por sessão no aplicativo e por conta para o agente, inclusive após trocar a chave. O MCP gera o UUID se omitido e o devolve no resultado. Use esse valor para tentar de novo.

## Agenda

### Consultas

| Ação HTTP | Ferramenta MCP | Resultado |
| --- | --- | --- |
| `plannerToday` | `tasks_today` | Ocorrências que cruzam o dia de hoje, incluindo pendências antigas e itens encerrados hoje. Filtre por `open` para ver só o que falta. |
| `plannerPast` | `tasks_past` | Ocorrências que cruzam os seis dias anteriores, até o fim de ontem. |
| `plannerFuture` | `tasks_future` | Ocorrências com início nos próximos seis dias, a partir de amanhã. |
| `plannerWindow` | `tasks_window` | Ocorrências que cruzam os 13 dias centrados em `day` opcional. O padrão é hoje. |
| `plannerGet` | `task_get` | Uma ocorrência em `item`. Envie o campo `id`. |

As quatro listas devolvem `items` com até 500 ocorrências por página. Enquanto houver `nextCursor`, envie esse valor em `cursor` na mesma consulta, mantendo `day` quando informado. Uma ocorrência pode aparecer em várias janelas. Remova duplicatas por `id`. Trate os identificadores e cursores como valores opacos.

Exemplo de corpo para `POST /v1/plannerWindow` com a chave substituída localmente.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "day": "2030-04-02"
}
```

### Criação e prazos

`plannerCreate` ou `task_create` recebe `title` obrigatório, `description` opcional e os campos de agendamento abaixo. Retorna a primeira ocorrência em `item`. Na agenda e nos hábitos, o título precisa ter conteúdo e admite até 120 unidades UTF-16. A descrição admite até 2048.

| `schedule.mode` | Campos de `schedule` | Regra |
| --- | --- | --- |
| `dates` | `dates` com 1 a 366 datas locais | Hoje ou datas futuras. Uma data cria uma tarefa pontual. Omitir todo o objeto `schedule` cria uma tarefa para hoje. |
| `daily` | Apenas `mode` | Todos os dias. |
| `weekly` | `weekdays` com inteiros de 1 a 7 | Segunda vale 1 e domingo vale 7. |
| `monthly` | `monthDays` com inteiros de 1 a 31 | O dia 31, por exemplo, é ignorado nos meses mais curtos. |

As listas de datas e dias devem ser não vazias e sem repetições. Quando a ocorrência começa hoje, seu início é o instante da criação. As próximas começam à meia-noite local.

O campo `carry` controla o que acontece com uma ocorrência pendente.

- `stack` é o padrão e conserva cada pendência mesmo quando uma nova ocorrência começa.
- `day` registra falha à meia-noite local seguinte.
- `replace` registra falha quando começa a próxima ocorrência. Se não houver próxima, a última continua aberta.

`dueDays` permite de 0 a 3650 dias após a data inicial de cada ocorrência. Zero indica o mesmo dia. Sem `dueTime`, vale o dia inteiro, até a meia-noite seguinte. Com `dueTime` use `HH:mm` no fuso da conta. Se informar somente o horário, ele vale para o dia inicial. O prazo precisa ser posterior ao início. Omita ambos para deixar a tarefa sem prazo explícito.

Exemplo de `POST /v1/plannerCreate` para duas entregas com prazo até as 18h locais.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "requestId": "ba9214db-f01b-4bca-85e3-df738ac22159",
  "title": "Entregar relatório",
  "description": "Incluir as despesas do mês",
  "schedule": {"mode": "dates", "dates": ["2030-04-02", "2030-05-03"]},
  "carry": "replace",
  "dueDays": 0,
  "dueTime": "18:00"
}
```

Resposta de exemplo, com a mesma estrutura de ocorrência usada nas consultas.

```json
{
  "timezone": "America/Sao_Paulo",
  "today": "2030-04-01",
  "now": "2030-04-01T15:00:00.000Z",
  "item": {
    "id": "63da66dd-f517-4728-aedd-5ed2924fe0ac:2030-04-02",
    "seriesId": "63da66dd-f517-4728-aedd-5ed2924fe0ac",
    "title": "Entregar relatório",
    "description": "Incluir as despesas do mês",
    "createdAt": "2030-04-01T15:00:00.000Z",
    "start": "2030-04-02T03:00:00.000Z",
    "deadline": "2030-04-02T21:00:00.000Z",
    "expiresAt": "2030-04-02T21:00:00.000Z",
    "end": null,
    "status": "scheduled",
    "schedule": {"mode": "dates", "dates": ["2030-04-02", "2030-05-03"]},
    "carry": "replace",
    "dueDays": 0,
    "dueTime": "18:00",
    "stopped": false
  }
}
```

`createdAt` indica quando a série foi criada. `start` marca o início individual. `deadline` representa o prazo explícito. `expiresAt` é o primeiro vencimento entre o prazo e a regra de `carry`. Ambos podem ser nulos. `end` registra o encerramento real, inclusive uma dispensa antecipada ou falha automática.

### Concluir, desfazer e parar

`plannerSet` ou `task_set` recebe `id` da ocorrência e `status`. Retorna `item` atualizado. Sempre use `id` da ocorrência, inclusive para interromper a série. `seriesId` serve para agrupar ocorrências.

| Estado | Comportamento |
| --- | --- |
| `scheduled` | Aguardando o início. O servidor atribui esse estado. Antes do início só é possível dispensar ou desfazer uma dispensa. |
| `open` | Pendente. Envie para desfazer um encerramento manual antes do vencimento. Uma ocorrência futura volta a `scheduled`. |
| `completed` | Concluída depois de começar e antes de expirar. |
| `failed` | Falha manual ou automática ao atingir `expiresAt`. |
| `dismissed` | Dispensada, preservada no histórico e exibida em amarelo. |

Para trocar um encerramento manual por outro, reabra primeiro. Após expirar, a ocorrência não pode ser reaberta. Para encerrar repetições futuras, use `plannerStop` ou `task_stop` com `id`. A resposta inclui `"stopped": true`. As ocorrências que ainda não começaram deixam de aparecer. O histórico e as pendências anteriores permanecem. Dispense as pendências individualmente se necessário.

## Hábitos

| Ação HTTP do agente | Ferramenta MCP | Entrada e resultado |
| --- | --- | --- |
| `habitsToday` | `habits_today` | Sem parâmetros adicionais. Devolve `habits` com os resumos disponíveis hoje. |
| `habitCreate` | `habit_create` | Recebe `title`, `description` opcional e os ajustes abaixo. Cria um hábito de tipo `api` e devolve seu resumo em `habit`. |
| `habitLog` | `habit_log` | Recebe `taskId` e, somente no modo cronometrado, `seconds` de prática efetiva entre 1 e 86400. Devolve `done`, `remaining` e `awardedSeconds`. |

O resumo contém `id`, `title`, `description`, `kind`, os ajustes abaixo, `done`, `remaining`, `periodDone`, `availableToday` e `carried`. Use `id` como `taskId`. O agente só pode registrar `kind` igual a `api`. Os tipos `photo`, `video`, `usage` e `place` exigem a verificação correspondente pelo aplicativo.

| Ajuste | Padrão do agente | Limites |
| --- | --- | --- |
| `weekdays` | Todos os dias | Mesma numeração ISO de `weekly`, sem repetições. |
| `period` | `week` | Semana iniciada na segunda ou mês civil com `month`. |
| `quota` | 0, sem meta | Por semana ou mês, até 700 ou 3100 conclusões fixas, respectivamente. No modo cronometrado, até 7 ou 31 dias com crédito. |
| `rewardSeconds` | 20 | De 1 a 1800 segundos de tela por conclusão ou unidade de prática. |
| `unitSeconds` | 0 | Zero para recompensa fixa. De 1 a 86400 segundos de prática por unidade cronometrada. |
| `dailyLimit` | 1 | De 1 a 100 conclusões no modo fixo ou de 1 a 86400 segundos **ganhos** no cronometrado. |

Uma prática perdida em dia selecionado fica pendente até a próxima data prevista, sem acumular cópias. `carried` indica essa situação. `periodDone` conta conclusões ou dias com crédito. Ao atingir a meta, o hábito sai da lista do período. No modo cronometrado, ainda é possível registrar tempo no último dia com crédito até o limite diário.

`done` e `remaining` usam a unidade de `dailyLimit`. Consulte `remaining` antes de registrar. Análises pendentes podem reservar capacidade sem contar para a meta. O limite diário reinicia à meia-noite local. O servidor conserva frações de segundo entre registros do mesmo dia e divide recompensas grandes em bilhetes de até 1800 segundos.

Exemplo de `POST /v1/habitCreate` para ganhar 20 segundos por minuto de leitura em até quatro dias por semana, com limite diário de 30 minutos de tela.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "requestId": "86dd51ff-0ab8-4dc9-bc4c-ee95b443733b",
  "title": "Ler",
  "period": "week",
  "quota": 4,
  "unitSeconds": 60,
  "rewardSeconds": 20,
  "dailyLimit": 1800
}
```

Com o `habit.id` devolvido, registre 90 segundos em `POST /v1/habitLog`. Sem registros anteriores, a resposta terá `awardedSeconds` igual a 30, `done` igual a 30 e `remaining` igual a 1770.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "requestId": "0381816a-6417-4889-8343-1870ab8d947b",
  "taskId": "<ID_DO_HÁBITO>",
  "seconds": 90
}
```

No aplicativo autenticado, `habitCheck` aceita os mesmos dados de prática e devolve o estado completo. `create` e `editTask` aceitam `weekdays`, `period` e `quota` no nível principal do JSON. Alterar a agenda de um local exige finalizar a visita ativa. Para recompensas, verificações e integração por `apiId`, consulte a [API do aplicativo](api.md).

## Erros

Em caso de falha, o servidor responde com um código HTTP e um objeto como `{"error":"expired"}`. O MCP inclui o código em `structuredContent.error`.

| HTTP | Códigos comuns | Como proceder |
| --- | --- | --- |
| 400 | `invalid_fields`, `invalid_schedule`, `invalid_dates`, `invalid_dueTime`, `invalid_requestId`, `invalid_quota`, `invalid_seconds`, `wrong_kind` | Confira o formato, a data local, o modo de recompensa e os campos da ação. |
| 401 | `unauthorized`, `invalid_agentKey` | Confira a sessão ou reconecte o agente após trocar a chave. |
| 404 | `unknown_item`, `unknown_task` | Atualize a lista e use o identificador correto. |
| 409 | `not_started`, `expired`, `already_closed` | Consulte o estado e os prazos da ocorrência. |
| 409 | `not_scheduled`, `period_limit`, `daily_limit`, `review_pending`, `visit_active` | Confira a agenda, os limites ou a verificação em andamento. |
| 409 | `request_id_conflict` | O mesmo UUID já foi usado com dados diferentes. Confira a operação anterior antes de gerar outro. |
