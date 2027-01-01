<img src="Apple/Assets.xcassets/AppIcon.appiconset/Mac-128@1x.png" width="80" alt="Doom Ticket">

# Doom Ticket

Organize suas tarefas e ganhe tempo de tela ao cumprir compromissos e praticar hábitos. Escolha um bilhete na carteira. No iPhone, o próprio bilhete gira até ficar em pé no centro da tela. Deslize da esquerda para a direita pelo pontilhado para começar ou toque em **Voltar** para guardá-lo. No Mac, confira o bilhete no centro da tela e clique em **Rasgar**. O relógio continua correndo mesmo quando você fecha o app.

Aplicativos nativos para **iPhone e Mac** em português do Brasil e inglês. Uma conta sincroniza tarefas, hábitos, bilhetes, recompensas, fila de análises e histórico pelo Serverpod.

<p>
  <img src="docs/screens/habito-34.png" width="23%" alt="Progresso do hábito até a meta e o limite diário">
  <img src="docs/screens/forja-32.png" width="23%" alt="Três bilhetes de cobre selecionados na forja">
  <img src="docs/screens/emblemas-32.png" width="23%" alt="Emblemas, objetivos e baús disponíveis">
  <img src="docs/screens/bau-34.png" width="23%" alt="Prêmio revelado após quatro toques">
</p>

Capturas do simulador com dados de teste. Consulte as [regras de recompensas e as revisões](docs/recompensas.md). Veja também o [guia narrado](docs/screens/guide.png) e o [bilhete em pé](docs/screens/tear.png) e o [vídeo do gesto de rasgar](docs/screens/rasgo-36.mp4).

## Primeiros passos

1. Escolha **Criar conta** no [iPhone](docs/ios.md) ou no [Mac](docs/mac.md). Use o olho para conferir a senha durante a digitação. Entre no outro dispositivo com o mesmo e-mail e senha. O e-mail serve como identificador. Não há código de confirmação, verificação da caixa postal ou recuperação por e-mail. Guarde a senha em um gerenciador.
2. Autorize o Tempo de Uso no iPhone e a Acessibilidade no Mac. Escolha os aplicativos que deseja pausar em cada dispositivo. Para proteger sites mesmo com o app do Mac fechado, instale o [Doom Ticket Guard](docs/mac.md#doom-ticket-guard). O Helium mostra os bilhetes na aba bloqueada sem extensão. Ao bloquear `youtube.com`, o YouTube Music permanece liberado.
3. Em **Hábitos**, toque em **+**. Escolha o tipo e preencha os dados. Na terceira etapa, **Recompensa**, escolha um dos [cinco bilhetes](docs/screens/habit-metals-20.png) ou use **Personalizado** para ajustar a duração. No Mac, confirme com **Continuar**. Por tempo, o seletor começa com 20 segundos de tela por minuto de prática. Na quarta etapa, [**Frequência**](docs/screens/habit-ticks-21.png), escolha os dias, a meta opcional e os limites e toque em **Criar hábito**.
4. No Mac, abra **Fila**. Clique em **Rodar todos** ou em **Selecionar**, marque as fotos e clique em **Rodar seleção**. O histórico mostra cada resultado e o motivo de uma eventual recusa. No iPhone, **Ajustes → Fila de análises** mostra as cinco primeiras pendências. Toque na foto para ampliá-la ou em **Mostrar tudo** para consultar as demais.
5. Use **Bilhetes** para iniciar o tempo no dispositivo atual. Com o Guard conectado, você também pode [rasgar um bilhete na própria aba do Helium](docs/mac.md#usar-um-bilhete-no-helium). A barra de menus do Mac mostra o tempo restante e muda de cor à medida que ele passa. Abra **Ajustes → Análises → Ver mais** para comparar o total recebido e utilizado por dia ou por hábito. Para atualizar o saldo, puxe a lista no iPhone ou use o botão de sincronização no Mac.

| Hábito | Como ganhar |
| --- | --- |
| Local | No iPhone, marque o lugar no Apple Maps. Confirme a chegada ou conte o tempo de permanência até sair ou parar a visita. |
| Foto | Tire uma foto no iPhone ou no Mac. Na aba Fila do Mac, escolha o que analisar. |
| Vídeo | Use a webcam do Mac. Ao parar, a CLI avalia uma sequência de até 12 imagens. O app não cria um arquivo de vídeo. |
| Uso de aplicativos | Selecione os apps em cada aparelho. Ganhe ao atingir uma meta ou em proporção ao uso. |
| API | Registre a prática no app ou com um [agente conectado](docs/planner.md). |

## Quando usar Tarefas ou Hábitos

**Tarefas** guardam compromissos. Marcar o dentista é uma tarefa pontual. Arrumar a cama todo dia também pode ser uma tarefa se você quer acompanhar o que ficou por fazer. **Hábitos** incentivam práticas como ir à academia, editar vídeos ou ler e podem render bilhetes. A frequência sozinha não decide a categoria.

### Agenda de tarefas

<p>
  <img src="docs/screens/planner-dates.png" width="30%" alt="Escolha de uma ou mais datas específicas">
  <img src="docs/screens/planner-weekdays.png" width="30%" alt="Segunda e quinta, até a próxima ocorrência">
  <img src="docs/screens/planner-month.png" width="30%" alt="Repetir nos dias 15 e 31 de cada mês">
</p>

Em **Tarefas**, toque em **+**. Escreva o título, a descrição e o que a IA deve conferir. Para uma conta de luz, por exemplo, peça que o comprovante mostre o mês, o valor e o pagamento efetivado. A descrição de hábitos continua opcional.

Em **Recompensa**, o bilhete de **5 minutos** já vem selecionado. Escolha 3, 5, 10, 15 ou 30 minutos, defina um valor personalizado ou [escolha ganhar por minuto de atividade](docs/screens/planner-rate-26.png). Cada ocorrência pode render uma recompensa. As tarefas anteriores também receberam o padrão de cinco minutos para conclusões futuras.

<p>
  <img src="docs/screens/planner-tickets-26.png" width="30%" alt="Escolha da recompensa com o bilhete de bronze selecionado">
  <img src="docs/screens/planner-rejected-26.png" width="30%" alt="Motivo da recusa e botão para enviar nova prova">
  <img src="docs/screens/planner-approved-26.png" width="30%" alt="Tarefa aprovada com cinco minutos creditados">
</p>

Em **Agenda**, **Hoje** já vem marcado para criar uma tarefa única. Escolha **Datas específicas** para abrir o calendário ou configure uma repetição diária, semanal ou mensal. O dia 31 só aparece em meses que o têm. Uma tarefa que começa hoje aparece na hora em que foi criada. As próximas ocorrências começam à meia-noite no fuso da conta.

- **Pagar a luz** todo dia 15 pode acumular. Cada conta fica aberta até ser paga. Essa é a regra inicial.
- **Arrumar a cama** só vale no próprio dia. A pendência vence à meia-noite.
- **Limpar a cozinha** segunda e quinta pode ficar pendente até a próxima ocorrência. Na quinta começa uma nova e a de segunda fica como falha se ainda estiver aberta.

O prazo opcional pode incluir uma hora. Para repetições, indique quantos dias após cada início. Zero significa o dia da própria ocorrência. Sem hora, você tem até o fim desse dia. Se a regra de repetição encerrar a pendência antes, vale o primeiro limite.

Arraste a agenda para os lados para ver seis dias antes e seis depois da data central. Use as setas para mudar de semana, toque na data para ir mais longe ou em **Hoje** para voltar. No iPhone, use dois dedos no gráfico para ampliar ou reduzir. A linha marca a hora atual. As barras abertas continuam até a borda da agenda ou até o primeiro limite aplicável. As pendências mais antigas aparecem no alto. A parte pontilhada indica o tempo que resta e pode continuar além da tela. Toque em uma barra para ver os horários e a contagem regressiva.

Cinza indica uma pendência ou uma ocorrência futura, verde uma conclusão, vermelho uma falha e amarelo uma ocorrência removida por decisão sua. Ao escolher **Remover esta ocorrência**, confira o nome e a data no diálogo. **Cancelar** mantém a tarefa aberta. **Remover** mantém o registro amarelo no histórico, sem recompensa, e preserva as outras datas. **Encerrar repetição** pede uma confirmação separada e interrompe apenas as próximas ocorrências.

Abra a ocorrência para enviar a prova. Use texto, imagem ou ambos. Pelo menos uma das duas formas de prova é obrigatória. Se a recompensa for por minuto, [informe também os minutos trabalhados](docs/screens/planner-timed-proof-26.png). A prova precisa demonstrar a atividade e sua duração, por exemplo com um registro de início e fim. Digitar apenas os minutos não basta. Por exemplo, 15 minutos de atividade a 20 segundos por minuto rendem cinco minutos de tela.

Acompanhe a análise em **Fila** no Mac ou em **Ajustes** no iPhone. Deixe o Doom Ticket aberto no Mac com a IA conectada ou peça a um agente conectado que [analise a fila](docs/planner.md#fila-de-provas). O bilhete entra na carteira após a aprovação. Em caso de recusa, consulte o motivo e envie outra prova enquanto houver prazo. Uma falha técnica permite tentar a análise de novo. A decisão final apaga o texto de apoio e a imagem do servidor.

Pelo [MCP](docs/planner.md), o agente deve verificar a prova e, quando aplicável, a duração **antes** de confirmar a conclusão. O servidor confia nessa confirmação e libera a recompensa sem pedir outro anexo. Reabrir uma ocorrência concluída estorna seus bilhetes e só é possível enquanto nenhum deles foi usado.

### Frequência dos hábitos

Escolha todos os dias ou marque dias da semana. Se deixar de praticar numa segunda, o hábito pode continuar disponível na terça. Quando chega a próxima data marcada, a nova oportunidade substitui a anterior, sem empilhar nem registrar uma falha.

Em **Frequência** ou **Editar hábito**, ative **Meta diária** para escolher o mínimo que deseja cumprir. Se a meta for duas escovações e o máximo for três, o segundo registro confirmado leva o hábito para [**Metas batidas**](docs/screens/habit-met-28.png) no fim da lista. Expanda a seção para registrar a terceira. Uma foto aguardando análise ainda não conta. Se um limite impedir que você atinja a meta, procure o hábito em **Outros hábitos**.

Para hábitos por tempo, defina a meta em tempo de atividade. Por exemplo, 45 minutos de academia rendem 22 min 30 s de tela a uma taxa de 30 segundos por minuto. O limite diário controla o tempo de tela que você pode ganhar. Alterar a meta vale na hora e preserva o histórico e as recompensas.

Você pode combinar limites por dia, semana e mês. Sem meta explícita, concluir os registros disponíveis continua levando o hábito para **Metas batidas**. Expanda a seção para consultar ou editar o hábito. Na virada do dia, ele volta se estiver disponível. Hábitos fora da agenda ou com uma cota semanal ou mensal já atingida continuam em **Outros hábitos**. A semana começa na segunda-feira e o mês no dia 1, no fuso da conta.

Abra o hábito e toque em um círculo do [histórico](docs/screens/habit-history-24.png) para ver o total daquele dia. A sequência começa na criação e mostra até 30 dias. O primeiro registro acende a cor em 40%. Se o limite for cinco, o segundo chega a 55%, o terceiro a 70%, o quarto a 85% e o quinto a 100%. Para atividades por tempo, a cor começa em 40% no início e aumenta conforme a atividade confirmada se aproxima do limite diário de recompensa.

O histórico fica dentro do hábito. Toque no título do bilhete para abri-lo. No Mac, as duas grades se ajustam à largura da janela. Para trocar a barra lateral por abas horizontais, escolha **Ajustes → Navegação → Abas no topo**. No iPhone, arraste o detalhe do hábito para baixo para fechar.

Cada prática confirmada conta uma vez, mesmo que renda vários bilhetes ou nenhum. No uso de apps por tempo, cada dia de uso com crédito conta uma vez. Hábitos antigos por tempo com meta em dias mantêm essa contagem até você alterar os limites de frequência.

### Bilhetes por dia

Por conclusão, cada registro rende um bilhete. Use o [controle de 0 a 10 bilhetes](docs/screens/habit-ticks-21.png) ou toque no número para digitar até 100. Um valor positivo já limita os registros do dia, a menos que o hábito tenha uma cota de registros separada. Por exemplo, com 2 bilhetes por dia e [limites de 3 por semana e 5 por mês](docs/screens/habit-quotas-21.png), dois treinos na segunda deixam mais um naquela semana. Se fizer o terceiro, restarão dois no mês.

Com [zero bilhetes](docs/screens/habit-free-20.png), a prática conta sem gerar crédito. Nesse caso, você pode ativar **Limitar registros por dia**. Essa opção também aparece para sessões por tempo, porque o orçamento diário limita os segundos de tela ganhos e uma sessão pode render vários bilhetes. O uso contínuo de apps por tempo já conta uma vez por dia.

Use **Editar hábito** para mudar os dias e limites de registros, inclusive uma cota diária definida em uma versão anterior ou pela API. Com uma cota de três registros e apenas um bilhete por dia, por exemplo, os dois últimos registros contam sem crédito. Desmarque a cota para voltar a seguir o número de bilhetes. Em **Editar recompensa**, ajuste o bilhete, o intervalo ou o orçamento diário.

As cinco categorias são **cobre** (3 min), **bronze** (5 min), **prata** (10 min), **ouro** (15 min) e **diamante** (30 min). Bilhetes antigos ou personalizados mantêm o tempo exato. A aparência segue a categoria mais próxima. Em caso de empate, vale a maior. Por exemplo, um bilhete de 4 minutos aparece em bronze e dura 4 minutos.

### Forjar bilhetes

Em **Bilhetes**, toque no martelo e marque dois ou mais bilhetes. Confira a [conta da forja](docs/screens/conta-32.png) antes de confirmar. Três bilhetes de 3 minutos, por exemplo, geram uma sessão de **8 min 15 s**. A forja desconta 15 s por cobre, 30 s por bronze, 1 min por prata, 1 min 30 s por ouro e 3 min por diamante. Com a forja dourada você mantém todo o tempo. A lendária acrescenta o mesmo valor que a comum descontaria. As duas melhorias duram 24 horas.

Bilhetes comuns ficam disponíveis por 48 horas. Os que já estavam na carteira recebem 48 horas a partir da migração do servidor. Na fusão, cada bilhete pesa conforme sua duração original. A nova validade é a média ponderada do tempo que ainda restava, acrescida de 20%. Uma sessão iniciada antes do vencimento dura até o fim.

### Recompensas

Em **Objetivos**, toque no baú diário, acompanhe os três desafios do dia e consulte os critérios dos emblemas. Os baús conquistados continuam em **Resgates Pendentes** até serem abertos. Ao escolher um baú, você inicia o resgate em tela cheia. Toque em qualquer lugar da tela. Os três primeiros toques acendem mais feixes de luz e o quarto abre a tampa. Se o app fechar, ele recupera o mesmo prêmio e os toques já dados. Um bilhete vai direto para a carteira. Os outros prêmios ficam em **Modificadores**. Toque no item para ver o efeito e escolher onde aplicá-lo.

Em **Modificadores**, a quantidade aparece sobre cada ícone. Para prorrogar a validade, toque em **Escolher bilhetes** e selecione os bilhetes que quer manter. Cada relógio mostra as horas, os minutos e os segundos que restam. A seleção do último bilhete aplica a prorrogação imediatamente. Os relógios dos bilhetes escolhidos giram até os novos prazos. Escudos e aumentadores têm uma confirmação separada.

Nos cartões de hábito, toque na trilha diária fora dos baús para conferir o progresso, a meta e o limite. Toque em um baú liberado para abri-lo. Os outros mostram um balão com a condição e o progresso. Toque na chama para ver o dia da ofensiva e o bônus atual. Aumentadores mudam o percentual sem adiantar o dia. Metas e limites distintos rendem dois baús. A segunda barra tem marcos em 3, 6, 10, 15, 20 e 21%. A partir de 21%, há um baú por dia enquanto a ofensiva se mantiver. Os baús do cartão e os de Resgates Pendentes são os mesmos. Você pode abrir em qualquer dispositivo. Após a virada, os baús das metas e dos limites de dias anteriores ficam em Resgates Pendentes.

Puxe a lista para baixo a partir do topo para atualizar o iPhone. Abra **Ajustes → Análises → Ver mais** para o relatório completo. Em **Ajustes → Integração**, expanda cada opção individualmente.

### Ícones de hábitos

Ao criar ou editar um hábito, toque no ícone ao lado do título. Digite uma atividade, como “academia”, “escovar os dentes” ou [“violão”](docs/screens/habit-icons-29.png). A busca é local e reconhece sinônimos em português e inglês. **Padrão** recupera o símbolo do método de verificação. O ícone do hábito aparece como marca d’água no fundo do bilhete, atrás do título centralizado. O ícone pequeno à esquerda do código de barras identifica como registrar a prática.

### Tempo bônus e o fogo de cada hábito

A ideia do **Tempo bônus** veio de uma pergunta. Como fazer a prática de hoje valer um pouco mais para quem vem mantendo o hábito? Cada hábito tem sua própria porcentagem e todos alimentam um único bilhete roxo, chamado **Ametista** internamente. O limite de 21% para a progressão sem aumentadores se inspira no desafio popular de 21 dias. É uma escolha de incentivo do Doom Ticket. Cada pessoa pode levar um tempo diferente para formar um hábito.

| O que aconteceu no dia | Efeito na porcentagem do hábito |
| --- | --- |
| Bateu a meta diária ou, sem meta, atingiu o limite de recompensa | Sobe 1 ponto percentual até 21%. |
| Fez parte do hábito | Mantém a taxa, inclusive se já chegou a 21%. |
| Pulou um dia previsto em que podia praticar | Consome um escudo e preserva a taxa. Se não houver escudo, zera a taxa. O saldo já recebido continua na carteira. |
| Dia de descanso ou limite semanal ou mensal atingido em um dia anterior | A ofensiva fica igual e nenhum escudo é gasto. |

Por exemplo, se você bater a meta de segunda a sexta e atingir o limite de cinco vezes na semana, a sexta conta. Sábado e domingo ficam fora do cálculo. Na segunda seguinte, o hábito volta com a taxa que você conquistou até sexta. Se também houver um limite mensal já atingido, o hábito só volta quando houver vaga nos dois períodos. O Tempo de Uso continua no histórico, sem preencher a meta nos dias bloqueados.

A porcentagem dentro da chama mostra a taxa já consolidada. A chama fica escura nos dias de descanso ou antes do primeiro registro válido do dia. Quando há progresso, ela acende. Toque nela para consultar a ofensiva. Só aumentadores permitem passar de 21%. Você pode aplicá-los aos hábitos disponíveis que estejam até cinco pontos acima da menor taxa da conta.

Na primeira sincronização de um novo dia no fuso da conta, o servidor fecha os dias anteriores. Ele multiplica o **tempo bruto ganho em cada hábito** pela taxa atualizada daquele hábito e soma os resultados. Por exemplo, três bilhetes de 3 minutos a 21% rendem **1 min 53,40 s** de bônus, mesmo que algum bilhete já tenha sido gasto. Se outro hábito por tempo rendeu 10 minutos a 2%, entram mais 12 segundos. Pendências aprovadas depois podem complementar o saldo. Tarefas da agenda e o próprio bônus ficam fora do cálculo.

O resumo da primeira abertura diária mostra o saldo subindo. O bilhete acumula centésimos de segundo entre dias e só pode ser rasgado a partir de **1 minuto**. O uso libera os segundos inteiros e guarda a fração para depois. A Ametista nunca vence e fica fora da forja. Use **Pausar timer** e confirme para devolver o tempo restante à carteira. O botão fica indisponível nos últimos 20 segundos. É possível retomar um saldo pausado a partir de 1 segundo inteiro.

## Conectar seu agente ao Doom Ticket

O [servidor MCP](mcp/server.mjs) roda localmente por stdio e acessa a conta no Serverpod via HTTP. A [skill doom-ticket](skills/doom-ticket/SKILL.md) orienta o agente a distinguir compromissos de hábitos, respeitar verificações e evitar registros duplicados. Para ensinar uma rotina repetível ao agente, crie uma skill. Para acompanhar cada treino, crie um hábito. Para lembrar de renovar a matrícula, crie uma tarefa.

### Instalação no Codex

1. Instale Node.js 22 ou mais recente e a CLI do Codex. Faça o login no Doom Ticket no Mac. Em **Ajustes → Integração → Agente pessoal · MCP**, escolha **Conectar MCP neste Mac** e confirme. Também dá para conectar em **Conta** na tela de permissões.
2. Na raiz do clone, execute os comandos abaixo. Mantenha essa pasta no lugar enquanto usar o MCP e a skill. O link simbólico acompanha as atualizações do clone. Se já existir outra skill com esse nome, confira o destino antes de substituir qualquer arquivo.

```sh
npm ci --prefix mcp
codex mcp add doom_ticket -- "$(command -v node)" "$PWD/mcp/server.mjs"
mkdir -p "${CODEX_HOME:-$HOME/.codex}/skills"
ln -s "$PWD/skills/doom-ticket" "${CODEX_HOME:-$HOME/.codex}/skills/doom-ticket"
```

3. Abra uma nova conversa no Codex. Comece com uma consulta como `$doom-ticket O que tenho pendente hoje?`. Consulte a [configuração de MCP no Codex](https://developers.openai.com/codex/mcp/) para personalizar o cliente.

Experimente estes pedidos em uma conta de teste.

- “Crie uma tarefa para pagar a luz todo dia 15 até as 18h. Confira o mês e a confirmação de pagamento no comprovante. Recompensa de 5 minutos.”
- “Coloque limpar a cozinha na segunda e na quinta. Se chegar a próxima limpeza, deixe a anterior como perdida.”
- “Confira o comprovante anexo e só conclua a tarefa se ele confirmar o pagamento da luz deste mês.”
- “Desisti de lavar o carro hoje. Retire essa ocorrência e preserve as próximas.”
- “Crie o hábito de ler três vezes por semana, com um bilhete de cinco minutos por leitura.”
- “Troque o ícone do hábito de treino por um halter.”
- “Mostre meus hábitos, inclusive os que já atingiram o limite, e o total de tempo bônus.”
- “Mude o hábito de leitura para até duas vezes por dia e dez por mês, com um bilhete por dia.”
- “Acabei de ler. Registre uma leitura no meu hábito.”

### Dados e permissões

O agente consulta a agenda e todos os hábitos, cria e atualiza tarefas, cria hábitos de API e registra práticas desse tipo. Pode ajustar dias da semana, limites e recompensas de qualquer hábito da conta, inclusive os que não aparecem hoje. Aumentos de taxa aguardam 24 horas. O agente também pode inspecionar e decidir provas pendentes da agenda e fotos de hábitos. Local, captura, vídeos e uso de apps continuam sob controle do aplicativo. Só o app permite excluir hábitos. A [referência da API e das 17 ferramentas](docs/planner.md) traz exemplos JSON, paginação, períodos, erros e limites.

Uma rotina do agente pode consultar a fila periodicamente. O MCP não agenda execuções por conta própria. A consulta lista os envios e só a inspeção individual mostra a prova. O Mac pode assumir o item até a decisão.

A conexão do Mac grava a chave em `~/Library/Application Support/Doom Ticket/MCP/agent-key`, legível pelo seu usuário. Programas desse usuário podem usá-la mesmo depois de sair do app. Não envie a chave ao agente em mensagens. Para revogar o acesso, use **Trocar chave** no app. Para autorizar novamente, refaça a conexão. Para remover o servidor do Codex, use `codex mcp remove doom_ticket`.

Para outro cliente MCP, configure o comando `node` com o caminho absoluto de `mcp/server.mjs`. Se não usar o pareamento local ou se hospedar o próprio servidor, forneça `DOOM_TICKET_KEY` pelo gerenciador de segredos do cliente e `DOOM_TICKET_URL` com a base HTTPS terminada em `/v1/`. Para desenvolvimento, também é aceito HTTP em loopback. Nunca inclua a chave em argumentos ou no Git. Para o Codex, exponha as duas variáveis no ambiente do cliente e adicione `env_vars = ["DOOM_TICKET_KEY", "DOOM_TICKET_URL"]` em `[mcp_servers.doom_ticket]` no arquivo de configuração.

### Como verificar

```sh
Tests/Planner/run.sh
npm test --prefix mcp
npm run test:cloud --prefix mcp
```

O primeiro comando exercita a disposição das barras e o fuso horário. O segundo usa um servidor local de teste. O último cria uma conta temporária no servidor público, percorre as ferramentas e apaga a conta ao terminar. Para apontá-lo ao seu servidor, defina `DOOM_TEST_URL` com a base completa até `/v1/`.

## Editar e excluir hábitos

Abra o hábito e toque em **Editar hábito** para mudar o nome, a descrição ou a pergunta de uma análise por IA. A nova pergunta vale para os próximos envios. Fotos já enviadas mantêm os critérios originais.

Se a academia mudar de endereço, busque o novo local ou mova o pino no mapa e ajuste o raio. Encerre uma visita em andamento antes de mover o pino. As mudanças valem na hora e preservam o histórico, os bilhetes, o progresso diário e o prazo de qualquer aumento agendado.

Em **Editar recompensa**, você pode ajustar o intervalo, a recompensa e o limite diário. O limite muda na hora. Em hábitos por tempo, só os aumentos na proporção entre tempo ganho e tempo de atividade levam 24 horas. Para um hábito de 20 segundos por minuto, ganhar 40 segundos a cada dois minutos mantém a taxa e vale na hora. Ganhar 15 segundos a cada 30 segundos aumenta a taxa e exige a espera. Em hábitos de valor fixo, a espera só vale ao aumentar a recompensa. Você pode cancelar o aumento antes de o prazo terminar.

**Excluir hábito** pede confirmação e remove o hábito, o progresso e as análises do hábito em todos os dispositivos sincronizados. Os bilhetes que você já ganhou continuam disponíveis.

## Contas e privacidade

O servidor usa o provedor de e-mail do Serverpod e sessões revogáveis. Cada dispositivo guarda seu token no Keychain. **Sair** e **Excluir conta** pedem confirmação. **Sair** encerra a sessão atual. **Excluir conta** remove os dados do servidor e invalida as sessões dos dois clientes. Os UUIDs de automação autorizam ações por conta própria. Mantenha-os privados.

Em **Ajustes** no Mac, escolha [Codex](https://developers.openai.com/codex/cli/) ou [Claude Code](https://code.claude.com/docs/en/cli-reference), modelo e esforço. O Codex oferece também a opção de modo rápido. A configuração fica separada por conta do Doom Ticket. O login da CLI é o do perfil local do macOS. Usuários de um mesmo perfil compartilham essa sessão. O app verifica o login por assinatura e recusa os modos de chave de API. Ao revisar hábitos, o provedor recebe o critério e as imagens. Para tarefas, recebe o título, a descrição, o critério, a prova enviada e, quando houver, o tempo declarado. Os limites e condições do seu plano se aplicam.

No iPhone, a [câmera](docs/screens/photo-camera-22.png) começa pela frontal. Use o botão à direita do disparador para alternar entre as câmeras. O app lembra a última escolha neste aparelho. O visor preenche a tela e pode cortar as bordas. Ao tocar em [Enviar](docs/screens/photo-confirm-22.png), o app envia a foto inteira, compactada. A [foto ampliada](docs/screens/review-photo-22.png) mostra o enquadramento completo.

Para criar hábitos de foto ou enviar fotos no iPhone, o Mac ou o agente que consulta a fila deve ter estado ativo nas últimas 24 horas. Provas de tarefas podem entrar na fila a qualquer momento. Fotos são comprimidas, enviadas ao servidor e apagadas após aprovação ou recusa. Se a análise falhar, a foto continua na fila para nova tentativa. O Mac exibe o caminho do log local. Em hábitos de vídeo, apenas a duração, o estado da análise e o resultado chegam ao servidor.

O Guard aplica regras de rede a todos os usuários do Mac. Com permissão de Automação, ele troca as abas bloqueadas do Helium pela carteira. Depois da primeira sincronização, o agente usa a sessão salva no Keychain para resgatar bilhetes pela API até com o app fechado ou removido. O navegador não recebe a credencial. Se sair da conta ou a sessão expirar, entre de novo no app do Mac para reconectar a carteira. Para medir uso e bloquear aplicativos, mantenha o app aberto. No iPhone, o sistema controla a entrega dos eventos e o retorno ao app escolhido. Consulte as [limitações do Tempo de Uso](docs/ios.md#blocking-and-expiration) antes de testar.

## Desenvolvimento

Abra [DoomTicket.xcodeproj](DoomTicket.xcodeproj) no Xcode. Use o esquema `Phone` para iOS 18+ ou `Desktop` para macOS 15+. O projeto foi compilado com Xcode 27.3. O SDK deve incluir a resposta de bloqueio do iOS 26.5. Para regenerar o projeto depois de editar [project.yml](project.yml), execute `xcodegen generate`.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Desktop -configuration Debug \
  -destination 'platform=macOS' build
xcodebuild -project DoomTicket.xcodeproj -scheme Phone \
  -destination 'generic/platform=iOS Simulator' build
```

No Mac, `Debug` gera **Doom Ticket Debug**, com identificador e sessão próprios. Para instalar a versão de uso diário, compile `Release` com Apple Development e use o [instalador do Mac](docs/mac.md#atualizações-locais-no-mac). Se a chave já estiver ligada e o guia continuar aberto, veja [como renovar o acesso](docs/mac.md#a-chave-está-ligada-e-o-guia-continua-aberto). Para distribuição do iPhone, confira a [lista de verificação de assinatura e testes](docs/release.md). Em um fork, substitua o time, os identificadores do app e o grupo compartilhado nos arquivos de configuração e no código.

Os clientes deste repositório apontam para `https://doomticket.serverpod.space/v1/`. Para usar sua própria infraestrutura, configure o [servidor Dart e PostgreSQL](backend/backend_server/README.md), altere `API.base` em [Protocol.swift](Apple/Shared/Protocol.swift) e ajuste as URLs dos testes de integração. A [referência HTTP](docs/api.md) descreve as operações e seus limites.

## Verificação

Veja os [resultados da versão 1.0](docs/verification.md) e os testes pendentes em dispositivo físico.

Os [testes de integração no iPhone](docs/ios.md#signed-device-tests) verificam o App Group, o Keychain e as sessões no servidor. No modo de aparelho físico, o script substitui temporariamente o app instalado. Use um dispositivo de teste e tenha uma versão assinada para reinstalar.

Os testes locais de análise, tempo, seleção de domínios e câmera usam dados sintéticos. Os scripts em [Mac](docs/mac.md#verificação-local) incluem também testes do Guard com arquivos temporários e um perfil descartável do Helium.

```sh
Apple/Mac/Tests/run.sh
Apple/Mac/Tests/capture.sh
Tests/iOS/run.sh
swiftc -parse-as-library Apple/Shared/Protocol.swift Apple/Reviews/Reviewer.swift \
  Tests/ReviewerLogin.swift -o /tmp/doom-reviewer-login
/tmp/doom-reviewer-login
```

Os testes de interface abaixo acessam o servidor configurado, criam contas temporárias e as excluem ao terminar. Use um simulador separado, inicializado e sem sessão pessoal. O segundo comando monta a carteira em um alvo de teste isolado, sem autorização de Tempo de Uso. Ele testa o Apple Maps e usa coordenadas simuladas para verificar o crédito por localização. O teste restaura a localização anterior do simulador ao terminar.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Phone \
  -destination "id=$SIMULATOR_UDID" -parallel-testing-enabled NO test
Tests/Wallet/run.sh "$SIMULATOR_UDID"
```

O teste opcional `Tests/cloud-review.sh` envia [duas imagens de teste](docs/fixtures.md) ao servidor e consome duas análises da assinatura do Codex no Mac. Ele verifica a fila, os resultados e a revogação das sessões. Use `Tests/cloud-review.sh --planner` para testar seis análises de tarefas com provas fictícias de texto e imagem, incluindo uma duração sem comprovação e um critério que exige captura. Para testar o servidor sem consumir análises, siga o [guia do backend](backend/backend_server/README.md).

## Licença

O código original usa a [licença MIT](LICENSE). A narração foi gerada com ElevenLabs. As capturas do iOS, as imagens de teste e os recursos de terceiros continuam sujeitos aos termos dos respectivos fornecedores.
