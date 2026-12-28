# Agenda e hábitos do Doom Ticket

Uma **tarefa** pode se repetir e cada ocorrência tem seu próprio estado. Pagar a conta de luz, por exemplo, encerra a pendência daquele mês. Um **hábito** pode render bilhetes, como 20 segundos de tela por minuto de leitura. Concluir uma tarefa da agenda nunca altera a carteira.

## Conexão e permissões

Envie `POST` com `Content-Type: application/json` para a ação indicada nas tabelas. A base pública é `https://doomticket.serverpod.space/v1/`. Em desenvolvimento local, use `http://127.0.0.1:8082/v1/`.

| Cliente | Credencial | Acesso |
| --- | --- | --- |
| Aplicativo | Cabeçalho `Authorization: Bearer <token>` e campo `platform` com `ios` ou `mac` | Agenda, hábitos, carteira e ajustes da conta. Veja [sessões e API do aplicativo](api.md). |
| Agente HTTP | Campo `agentKey` no JSON, sem cabeçalho de autorização, `platform` ou `apiId` | Todas as ações da agenda e as cinco ações de hábitos para agentes. |
| [Servidor MCP](../mcp/server.mjs) | Chave configurada no Mac em **Ajustes → Agente pessoal · MCP** | As mesmas permissões do agente HTTP. A ferramenta envia a chave automaticamente. |

O aplicativo recebe `agentKey` no resultado privado de `state`. Para trocar a chave, use **Trocar chave** ou envie `rotateAgentKey` com `confirm` igual a `true` e um `requestId` no aplicativo autenticado. A resposta é o estado atualizado da conta. A chave anterior perde o acesso imediatamente. Para uma instalação própria do MCP, configure `DOOM_TICKET_URL` com a base terminada em `/v1/` e `DOOM_TICKET_KEY` no ambiente do processo.

**Proteja a chave e os identificadores de hábitos de API.** Guarde-os fora do repositório, de URLs e de logs. A chave permite ler títulos e descrições, alterar a agenda, editar limites e recompensas de todos os hábitos e registrar práticas de API. As respostas do agente omitem fotos, coordenadas, apps selecionados, perguntas de análise, credenciais e e-mail. O agente não pode excluir hábitos, gastar bilhetes ou excluir a conta. Os identificadores da [integração anterior](api.md#agent-api) continuam válidos após trocar a chave.

### Datas e repetições de requisições

As respostas da agenda e dos hábitos para agentes incluem `timezone` (fuso IANA da conta), `now` (instante UTC em ISO 8601) e `today` (data local `YYYY-MM-DD`). Consulte `plannerToday` antes de interpretar “amanhã”. Conte dias pelo calendário local, inclusive nas mudanças de horário de verão.

Em `plannerCreate`, `plannerSet`, `plannerStop`, `habitCreate`, `habitUpdate`, `habitLog` e `habitCheck`, envie um UUID em `requestId` por operação. Se a conexão cair, repita o mesmo corpo com o mesmo UUID. Um UUID novo pode duplicar uma tarefa ou um crédito. A proteção vale por sessão no aplicativo e por conta para o agente, inclusive após trocar a chave. O MCP gera o UUID se omitido e o devolve no resultado. Use esse valor para tentar de novo.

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
| `habitsList` | `habits_list` | Sem parâmetros adicionais. Devolve `habits` com todos os hábitos da conta, inclusive os que atingiram algum limite ou estão fora da agenda. |
| `habitCreate` | `habit_create` | Recebe `title`, `description` opcional e os ajustes abaixo. Cria um hábito de tipo `api` e devolve seu resumo em `habit`. |
| `habitUpdate` | `habit_update` | Recebe `taskId` e pelo menos um dos ajustes abaixo. Devolve `habit` atualizado. Vale para todos os tipos de hábito da conta. |
| `habitLog` | `habit_log` | Recebe `taskId` e, somente no modo cronometrado, `seconds` de prática efetiva entre 1 e 86400. Devolve o progresso e `awardedSeconds`, que pode ser zero. |

O resumo contém `id`, `title`, `description`, `kind`, os ajustes e o progresso descritos abaixo. Use `id` como `taskId`. Para registrar uma prática pelo agente, confirme que `kind` é `api` e `canRecord` é verdadeiro. Os tipos `photo`, `video`, `usage` e `place` exigem a verificação correspondente pelo aplicativo.

| Ajuste | Padrão do agente | Limites |
| --- | --- | --- |
| `weekdays` | Todos os dias | Mesma numeração ISO de `weekly`, sem repetições. |
| `dailyQuota` | 0, desativado | Até 100 conclusões por dia local ou 1 dia no uso de apps por tempo. |
| `weeklyQuota` | 0, desativado | Até 700 conclusões por semana, a partir de segunda-feira, ou 7 dias no uso de apps por tempo. |
| `monthlyQuota` | 0, desativado | Até 3100 conclusões por mês civil ou 31 dias no uso de apps por tempo. |
| `rewardSeconds` | 180 no fixo, 20 no cronometrado | De 1 a 1800 segundos de tela por conclusão ou unidade de prática. |
| `unitSeconds` | 0 | Zero para recompensa fixa. De 1 a 86400 segundos de prática por unidade cronometrada. |
| `dailyLimit` | 1 | De 0 a 100 bilhetes no modo fixo ou de 1 a 86400 segundos **ganhos** no cronometrado. Informe o orçamento explicitamente no modo cronometrado. |

### Progresso e bilhetes

Uma prática de dia selecionado fica pendente até a próxima data prevista, sem acumular cópias. `carried` indica essa situação. Os três limites funcionam juntos. Ao atingir qualquer um, o hábito sai de `habitsToday` e aparece com `availableToday: false` em `habitsList`. O campo `canRecord` informa se cabe outro registro. Análises pendentes reservam capacidade antes da confirmação.

- `dailyDone`, `weeklyDone` e `monthlyDone` contam práticas confirmadas, inclusive sem crédito. Em `quotaUnit: "completion"`, um registro de prática conta uma vez, mesmo que renda vários bilhetes. Em `quotaUnit: "day"`, o servidor conta dias com crédito e aceita mais tempo nesse dia até atingir o orçamento. Essa regra vale para uso de aplicativos por tempo e para hábitos antigos por tempo com meta em dias até a edição das cotas.
- `done` mede o orçamento diário usado ou reservado. No modo fixo, `remaining` conta registros possíveis, inclusive sem bilhetes. Se `dailyQuota` for maior que `dailyLimit`, os registros acima do orçamento contam sem crédito. Sem cota diária, o orçamento positivo também limita os registros. Com ambos em zero cabem até 100 registros sem bilhete por dia, respeitados os demais limites.
- No modo cronometrado, `remaining` indica segundos de tela ainda disponíveis para ganhar. O servidor conserva frações de segundo entre registros do mesmo dia e divide recompensas grandes em bilhetes de até 1800 segundos.
- Cobre, bronze, prata, ouro e diamante correspondem a 3, 5, 10, 15 e 30 minutos. A aparência de um bilhete personalizado segue o valor mais próximo, com desempate para cima. A duração exata é preservada.

### Criar e registrar

Exemplo de `POST /v1/habitCreate` para ganhar 20 segundos por minuto de leitura, em até duas sessões por dia, quatro por semana e doze por mês, com até 30 minutos de tela por dia.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "requestId": "86dd51ff-0ab8-4dc9-bc4c-ee95b443733b",
  "title": "Ler",
  "dailyQuota": 2,
  "weeklyQuota": 4,
  "monthlyQuota": 12,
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

### Editar um hábito

Use `habitsList` para localizar o hábito, mesmo quando oculto. Em `POST /v1/habitUpdate`, envie apenas os ajustes desejados. Este exemplo remove o limite semanal e aumenta a recompensa por minuto de leitura. Os limites diário e mensal continuam iguais.

```json
{
  "agentKey": "<CHAVE_DO_AGENTE>",
  "requestId": "9af5e5aa-26c2-41e8-a64d-1ae4dbb5fa44",
  "taskId": "<ID_DO_HÁBITO>",
  "weeklyQuota": 0,
  "rewardSeconds": 30
}
```

Dias, cotas e orçamento mudam na hora. Só aumentos na taxa de ganho aguardam 24 horas. O resumo mantém os valores ativos e informa `pending` com `rewardSeconds`, `unitSeconds` e `at` em UTC. Se enviar só um componente da taxa, o outro mantém o valor **ativo**. Repetir a mesma proposta preserva o prazo. Uma taxa menor ou igual à ativa substitui a proposta imediatamente. Omitir ambos os componentes mantém qualquer proposta pendente.

O agente não pode trocar o modo fixo ou cronometrado, alterar nome, descrição ou verificação, nem excluir hábitos. Alterar a agenda ou as cotas de um local exige encerrar a visita ativa.

No aplicativo autenticado, `habitCheck` aceita os mesmos dados de prática e devolve o estado completo. `create` e `editTask` aceitam `weekdays`, `dailyQuota`, `weeklyQuota` e `monthlyQuota` no nível principal do JSON. Para verificações e integração por `apiId`, consulte a [API do aplicativo](api.md).

Clientes antigos ainda podem usar `period` e `quota` em `create`, `editTask` e `habitCreate`. Misturar esses campos com as novas cotas gera `invalid_fields`. O resumo legado `period`, `quota` e `periodDone` descreve só a semana ou o mês. Com ambos os limites ativos, preserva o período anterior e usa a semana como padrão. A cota diária só aparece nos novos campos.

## Erros

Em caso de falha, o servidor responde com um código HTTP e um objeto como `{"error":"expired"}`. O MCP inclui o código em `structuredContent.error`.

| HTTP | Códigos comuns | Como proceder |
| --- | --- | --- |
| 400 | `invalid_fields`, `invalid_schedule`, `invalid_dates`, `invalid_dueTime`, `invalid_requestId`, `invalid_dailyQuota`, `invalid_weeklyQuota`, `invalid_monthlyQuota`, `invalid_dailyLimit`, `invalid_seconds`, `wrong_kind` | Confira o formato, a data local, o modo de recompensa e os campos da ação. |
| 401 | `unauthorized`, `invalid_agentKey` | Confira a sessão ou reconecte o agente após trocar a chave. |
| 404 | `unknown_item`, `unknown_task` | Atualize a lista e use o identificador correto. |
| 409 | `not_started`, `expired`, `already_closed` | Consulte o estado e os prazos da ocorrência. |
| 409 | `not_scheduled`, `period_limit`, `daily_limit`, `review_pending`, `visit_active` | Confira a agenda, os limites ou a verificação em andamento. |
| 409 | `request_id_conflict` | O mesmo UUID já foi usado com dados diferentes. Confira a operação anterior antes de gerar outro. |
