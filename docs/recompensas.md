# Doom Ticket 1.0

## Conferência dos requisitos

Este roteiro relaciona o [pedido](../follow_up_prompt.md) ao código. Os resultados de execução estão separados na [verificação](verification.md). Os itens abaixo registram o que foi conferido na implementação. A execução do app de teste usa contas descartáveis ou dados simulados.

| Área | Critérios conferidos | Onde conferir |
| --- | --- | --- |
| Atualização manual | Cinco telas no iPhone, gesto a partir do topo, lista curta, atualização sem perder a sessão, comando manual preservado no Mac | WorkspaceMotion, DoomTicketApp, PlannerView, RewardsView |
| Título | Nas cinco abas do iPhone, começa abaixo da barra de status e rola junto com o conteúdo. No Mac, o título volta ao inverter a direção ou chegar ao topo. | DoomTicketApp, WorkspaceMotion, WorkspaceTests |
| Retorno ao app | Reativa no iOS e ao ganhar foco no Mac, sincroniza saldo, hábitos, agenda, recompensas e relatório, repete quando já havia leitura em andamento | DoomTicketApp, Account, PlannerStore |
| Primeira abertura | Carteira primeiro, hábitos e tarefas em paralelo, recompensas independentes, depois análises e credenciais. Estados de espera e de erro por área | Account, snapshot.dart, PlannerPreloadChecks |
| Ações flutuantes | Criação e forja do mesmo tamanho, martelo à direita, transição, espaço rolável depois do último hábito e dentro das colunas da agenda | WorkspaceChrome, PlannerLayout, PlannerView |
| Análises | Resumo dos últimos sete dias e acesso ao relatório completo em Ajustes. O acesso conta para o emblema | Reviews, Analytics, Account |
| Conta | Ícone e exclusão à esquerda, saída e ícone à direita, fora do cartão. Confirmação preservada | Reviews |
| Ametista | Sem vencimento. Pausa com confirmação, corte de 20 s na UI, aviso se terminar na confirmação, acerto em centésimos e retomada | Wallet, forge.dart, Guard, forge_test |
| Integração | Último cartão. MCP e API antiga em áreas internas independentes e recolhidas. Setas com maior contraste | Reviews, AgentSettings |
| Aplicativos bloqueados | Ícones recolhidos, nomes e quantidade na expansão, transição de posição e opção de reduzir movimento | ScreenTimeViews, MacFocusViews |
| Editar aplicativos | Acesso direto ao seletor, cancelamento e confirmação separados da introdução | ScreenTimeViews, MacFocusViews |
| Forja | Lista compacta com seleção múltipla, dois ou mais bilhetes, exclusão da Ametista, valores individuais, resultado e validade antes da confirmação. Martelo, faíscas e transição de cor | Forge, forge.dart, RewardRenders |
| Baú | Tela cheia com entrada e som. Os três primeiros toques acendem 6, 12 e 18 feixes. O quarto abre a tampa. A consulta começa na entrada. O mesmo identificador recupera o prêmio se o app fechar. | ChestSheet, RewardArt, RewardSound, rewards.dart |
| Validade | 48 h, prorrogações, média ponderada por segundos originais mais 20%, recusa de bilhete vencido no servidor e preservação de sessão já iniciada | forge.dart, snapshot.dart, migração rewards |
| Modificadores | 26 resultados com peso total de 83.200. Cinco bilhetes diretos. Inventário sem cartões, explicação em tela cheia e alvos em formato de bilhete. A última seleção de prazo dispara a ativação atômica. Somente os contadores confirmados giram até a nova validade | RewardLibrary, UseModifier, rewards.dart, forge.dart |
| Emblemas | Baú grátis e três missões diárias. 90 marcos permanentes em 27 trilhas, níveis equidistantes, progresso fracionário, critérios ao toque, 3 linhas de emblemas e resgates até a última abertura | GameState, RewardsView, RewardTrail, rewards.dart |
| Navegação | Contador total e por seção, carga visível só antes da primeira contagem, prioridade de objetivos, memória por conta, marca de novidade na primeira visita, confirmação de leitura por versão | WorkspaceChrome, RewardsView, Account, AGENTS.md |
| Hábitos | Meta e limite proporcionais inclusive por tempo. Ofensiva em 3, 6, 10, 15, 20 e 21+, percentual dentro da chama e escudo apenas com saldo. Baús disponíveis abrem no cartão. Os demais mostram a condição e o progresso. | Goals, RewardTrail, RewardLibrary, HabitIcons, amethyst.dart, rewards.dart |

### Regras conferidas separadamente

- A taxa varia conforme o dia da conta. Descanso preserva, dia parcial mantém e meta aumenta até 21%. Falta consome um escudo ou zera a taxa. Aumentadores de 1, 2, 3 ou 5 pontos podem ultrapassar 21%. A elegibilidade é calculada **antes** do uso e inclui o limite de cinco pontos acima da menor taxa.
- Escudos acumulam. Bronze atua em um hábito, prata em três, ouro dá um para todos e diamante dá dois para todos. Os efeitos de validade de 48 h ou 7 dias também usam um ou três alvos distintos. O servidor recusa a seleção parcial para evitar o gasto de um item de três alvos em apenas um ou dois.
- O multiplicador seguinte de 2, 3 ou 5 vezes fica reservado para a próxima virada. O multiplicador atual de 1,5, 2 ou 3 vezes mostra o saldo antes e depois. A conversão transfere os segundos de um bilhete, com partículas e dois contadores. O saldo e a baixa do original acontecem na mesma transação.
- As melhorias dourada e lendária duram 24 h. A primeira zera o custo e a segunda o inverte. Para valores personalizados vale o metal mais próximo, com pelo menos um segundo preservado.
- Uma meta igual ao limite dá um baú. Duas metas distintas, uma de prática e outra de limite, dão dois. A combinação de dois bilhetes de 30 minutos tem um baú porque o pedido não define quantidade. O catálogo de validade identifica separadamente os dois itens de sete dias.
- O histórico disponível permite reconhecer hábitos, atividades confirmadas, tarefas, taxas e marcos anteriores. Não há como provar logins antigos ou recuperar registros já apagados. Abrir um baú é uma ação explícita. A migração não abre baús nem apaga os bilhetes antigos. As 48 horas destes começam quando ela é aplicada.
- Uma visita ativa sorteia as missões uma vez por dia. O servidor guarda essa seleção, a meta e o limite do dia para as provas aprovadas após a virada. Os baús antigos continuam disponíveis em Resgates Pendentes. O fechamento de uma janela ou a consulta automática do Mac em segundo plano preserva os avisos de novos itens.
- Operações reversíveis atualizam a tela de imediato. Desbloqueios, créditos, sorteios e provas dependem de confirmação. O servidor controla a versão do inventário e a identidade de cada resgate.
- O app continua nativo em SwiftUI. A animação usa o relógio de renderização e efeitos sonoros originais curtos. O mascote fica para uma versão futura.

## Hábitos e aprovações depois da meia-noite

Em **Editar hábito**, ajuste a meta e o limite diário. Abaixo dos dias da semana, escolha os limites semanal e mensal. Se houver só uma meta, a trilha termina nela. Para uma meta de 2 e um limite de 4, aparecem os números de 1 a 4, com baús no 2 e no 4. Se os dois valores coincidirem, o marco vale um baú. Nos hábitos por tempo, a trilha usa a duração da atividade.

Toque em um baú disponível no cartão do hábito para abrir a tela de resgate. É o mesmo prêmio de **Recompensas**. Se o baú estiver bloqueado ou já tiver sido resgatado, um único balão cinza aponta para o marco e mostra a condição e o progresso atual. Para conferir os registros de hoje, a meta e o limite, toque na trilha diária fora dos baús.

Toque na chama para ver como funciona o máximo natural de 21%, o dia da ofensiva e seu bônus atual. Só aumentadores de porcentagem permitem passar de 21%. A barra mede cada trecho pelo espaço visível entre os ícones. Com 4% de ofensiva, por exemplo, ela preenche um terço do trecho entre 3 e 6.

Nos balões da chama e da trilha diária, o símbolo e o texto acompanham a cor. Vermelho indica que ainda não houve registro. Azul mostra progresso parcial. Amarelo indica que você atingiu a meta e ainda pode chegar ao limite. Verde indica o limite atingido ou a meta alcançada quando ela é o único marco. O descanso por cota aparece em cinza.

A aprovação de uma foto ou de um vídeo conta no dia do envio. Se a ofensiva já tinha zerado, o servidor refaz os dias seguintes e reaplica os modificadores na ordem de uso, sem descontá-los novamente. Um dia em que o hábito já estava indisponível por limite semanal ou mensal preserva os pontos e os escudos. Uma falta real posterior ainda pode consumir um escudo ou zerar a ofensiva.

## Rolagem no iPhone

Nas cinco abas, o título começa abaixo dos indicadores do sistema. Ao rolar, ele se move com o primeiro item e passa por trás da barra de status e da Dynamic Island. Inverter o gesto no meio da lista mantém a posição relativa do título. A barra de abas continua flutuando sobre a lista e o último item pode ser rolado para cima dos controles.

## Rasgo no iPhone, build 36

Ao tocar no bilhete, você vê o próprio cartão subir até o centro, girar e ficar em pé com o código de barras no topo. As palavras de **Rasgue para começar** entram em sequência. Siga o brilho da esquerda para a direita pelo pontilhado. **Voltar** devolve o cartão ao lugar de origem. Veja o [gesto completo](screens/rasgo-36.mp4).

## Novidades do build 35

A barra flutua acima do conteúdo e acompanha as cores durante a rolagem. O indicador de recompensas conserva a última contagem conhecida até a próxima resposta. O cartão tem recortes nas duas laterais e o pontilhado é desenhado atrás do texto, inclusive nos Ajustes.

Se a resposta de um modificador se perder, a nova tentativa na mesma tela consulta o recibo original. O multiplicador mantém o saldo que você confirmou, mesmo depois de uma sincronização.

O pacote [RollingNumbers](../Apple/Package.swift) fornece o relógio com horas totais. Os alvos XcodeGen compilam a mesma fonte do pacote diretamente. Para verificar os dígitos, as transições de 48 e 168 horas e o tamanho renderizado, rode `swift test --package-path Apple --scratch-path /tmp/doom-numbers`.

## Como reproduzir

No diretório `backend/backend_server`, rode `dart analyze` e `dart test -r expanded`. Para ligar a interface ao mesmo ambiente isolado dos testes HTTP, defina `DOOM_UI_SIMULATOR` com o identificador de um simulador ligado, `DOOM_UI_TESTS=testTitlesScrollWithContentOnAllTabs,testWorkspaceNavigation,testForgeAndClaim,testExtraRegistrationAfterTarget,testUsageAfterQuotaKeepsStreakAtRest` e rode `dart test -r expanded test/integration/apple_ui_test.dart`. Execute as duas suítes separadamente. Elas usam o mesmo PostgreSQL local de testes. Para renderizar os quadros use `Tests/iOS/render-rewards.sh /tmp/doom-frames` na raiz.

### Cobertura da interface no simulador

A suíte usa o aplicativo de teste e um segundo cliente HTTP que acessa a mesma conta descartável. A tabela lista os 39 cenários disponíveis. As execuções por versão estão em [Verificação](verification.md). Para rodar a suíte inteira, use o comando acima com `DOOM_UI_SIMULATOR` definido e sem `DOOM_UI_TESTS`.

| Arquivo | Casos | O que foi verificado |
| --- | ---: | --- |
| [WalletTests](../Tests/Wallet/UI/WalletTests.swift) | 11 | Carteira, rasgo em português e inglês, rolagem, cancelamento, saldo mínimo, fontes maiores, edição, mapa e visitas |
| [HabitTests](../Tests/Wallet/UI/HabitTests.swift) | 8 | Edição conjunta de meta e limites, limites simultâneos, meta por tempo, histórico, registro após a meta e balões de progresso e ofensiva |
| [PlannerTests](../Tests/Wallet/UI/PlannerTests.swift) | 5 | Agenda, zoom, prova cronometrada, ações e alcance do último item |
| [ReviewQueueTests](../Tests/Wallet/UI/ReviewQueueTests.swift) | 3 | Fotos, provas e paginação da fila |
| [RewardTests](../Tests/Wallet/UI/RewardTests.swift) | 7 | Forja, abertura direta pelo hábito, dica após resgate, recuperação após interrupção, contador, três alvos, prévia lenta e crédito atrasado |
| [WorkspaceTests](../Tests/Wallet/UI/WorkspaceTests.swift) | 5 | Retomada, atualização por gesto, erro durante a abertura, navegação e rolagem do título nas cinco abas |

No Mac, rode `DOOM_TICKET_TEST_HOVER=1 DOOM_TICKET_TEST_MENU=1 Apple/Mac/Tests/run.sh` na raiz. Para os controles de tempo e a agenda use `Tests/iOS/run.sh`, `Apple/Guard/Tests/run.sh`, `Tests/Planner/run.sh` e `Tests/ReviewQueue/run.sh`. A [verificação](verification.md) distingue os testes com banco local, as simulações de foco e as interações no aparelho físico.

## Revisões independentes do build 32

Cada revisor leu o pedido, examinou a implementação e consultou referências externas. A tabela registra a avaliação da sua seção, com a evolução da nota quando houve nova revisão.

| Seção | Nota em 10 | Evidência e referência consultada |
| --- | --- | --- |
| Atualização manual | 9,2 | A lista trouxe um hábito criado em outra sessão. A espera agora acompanha a rodada iniciada pelo gesto, mesmo durante uma busca anterior. [Apple, refreshable](https://developer.apple.com/documentation/swiftui/view/refreshable%28action%3A%29) |
| Título | 9,1 | O título voltou no meio da lista, sem aguardar o topo. A camada do título ganhou fundo próprio durante a transição. [Apple, hidesBarsOnSwipe](https://developer.apple.com/documentation/uikit/uinavigationcontroller/hidesbarsonswipe) |
| Retomada | 8,0 → 9,3 | Separei consultas do Mac sem foco de visitas diárias. Uma segunda sessão alterou um hábito e uma tarefa. Ao voltar do início do iOS, o detalhe aberto mostrou o novo estado sem gesto. [iOS](https://developer.apple.com/documentation/swiftui/scenephase) e [Mac](https://developer.apple.com/documentation/appkit/nsapplication/didbecomeactivenotification) |
| Pré-carregamento | 8,5 → 9,3 | A abertura por link passou a selecionar o bilhete na primeira resposta da carteira. Com atraso de 15 s e falha de Hábitos, a tela de rasgar abriu e as estatísticas carregaram. [Apple, Loading](https://developer.apple.com/design/human-interface-guidelines/loading) |
| Botões flutuantes | 9,4 | Forja e criação medem 56 pt. A lista e a agenda reservam 88 pt para o último item sem interromper as colunas. [Apple, Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) |
| Análises em Ajustes | 9,1 | O resumo e o relatório completo passaram a usar a hora da resposta de eventos, inclusive na virada do dia. [Apple, Design an effective chart](https://developer.apple.com/videos/play/wwdc2022/110342/) |
| Ações da conta | 9,6 | Linha com ícones externos, confirmação específica para cada ação e empilhamento com fontes de acessibilidade. [Apple, Account deletion](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion) |
| Ametista | 9,3 | O teste de servidor devolveu 17,65 s e retomou 17 s no outro dispositivo, mantendo o restante. O aviso de pausa tardia informa a causa diretamente. [Nielsen Norman Group](https://www.nngroup.com/articles/confirmation-dialog/) e [W3C](https://www.w3.org/WAI/WCAG21/Understanding/status-messages) |
| Integração | 9,5 | As duas opções abrem e fecham de forma independente. A seta respeita Reduzir Movimento e as margens internas também respondem ao toque. [Apple, Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls) |
| Ícones bloqueados | 9,0 | Oito apps no Mac mantiveram a identidade e a ordem ao expandir. O iPhone usa rótulos do sistema. A captura do simulador tem a seleção vazia. [Apple, Family Controls](https://developer.apple.com/documentation/familycontrols/displayingactivitylabels) |
| Edição direta | 9,0 | Nos Ajustes, a edição apresenta o seletor com a seleção salva e preserva o guia separado. No Mac, a confirmação nativa preservou os oito apps ao cancelar e removeu um ao confirmar. No iPhone, falta conferir essa etapa com autorização do Tempo de Uso. [Apple, FamilyActivityPicker](https://developer.apple.com/documentation/familycontrols/familyactivitypicker) |
| Forja | 9,3 | Os 91 quadros mostram o impacto do martelo e a mudança de metal. A mesma seleção rendeu 16 min 15 s na versão comum e 19 min 45 s na lendária. A confirmação agora atualiza a validade e detecta se a oferta mudou. [Apple, Motion](https://developer.apple.com/design/human-interface-guidelines/motion) |
| Baú e som | 8,8 → 9,2 | Conferidos 36 quadros de toques e 61 da abertura. Com [seis segundos de espera](screens/bau-espera-32.png), o prêmio chegou por [aviso](screens/bau-aviso-32.png) após fechar. A sessão de áudio agora permite ouvir outras fontes e preserva gravações. [Apple, AVAudioSession](https://developer.apple.com/documentation/avfaudio/avaudiosession/category-swift.struct/soloambient) |
| Validade | 9,2 | Conferi 49 h no Mac e 57 h 35 min no iPhone, a migração com três tipos de saldo e a preferência do Guard pelo vencimento mais próximo. A prévia usa os prazos atualizados e as datas seguem o idioma do app. [Apple, TimelineView](https://developer.apple.com/documentation/swiftui/timelineview) |
| Modificadores | 8,7 → 9,4 | O fechamento da conversão passou após montar o botão ao fim da animação. Conferi o saldo de 3 → 6 min e o aviso de multiplicador já escolhido. Uma confirmação repetida após duas respostas perdidas consumiu um escudo. [Apple, Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets) e [AWS, idempotência](https://aws.amazon.com/builders-library/making-retries-safe-with-idempotent-APIs/) |
| Objetivos e emblemas | 8,6 → 9,2 | O fechamento do dia passou a computar registros do MCP após a última visita e aprovações tardias, inclusive após abrir o baú grátis. Conferi vídeos antigos em análise e alterações de meta e limite entre o envio e a aprovação. [Duolingo, emblemas](https://blog.duolingo.com/achievement-badges/) e [Apple, Game Center](https://developer.apple.com/design/human-interface-guidelines/game-center) |
| Nova aba | 8,6 → 9,3 | A entrada respeita a prioridade de objetivos e o último segmento visitado. No Mac, minimizar, cobrir ou tirar o foco da janela preserva as novidades. A restauração habilita a leitura da mesma versão. [Apple, abas](https://developer.apple.com/design/human-interface-guidelines/tab-bars) e [visibilidade da janela](https://developer.apple.com/documentation/appkit/nswindow/occlusionstate-swift.property) |
| Cartões dos hábitos | 8,6 → 9,4 | O baú da meta agora só recebe o sinal de resgate quando o servidor o confirma. Os baús diários antigos ficam nos pendentes. Conferi o cartão por toque direto e o uso passivo após a cota semanal com e sem consulta antes da meia-noite. [Apple, feedback](https://developer.apple.com/design/human-interface-guidelines/feedback) e [Duolingo, marcos de ofensiva](https://blog.duolingo.com/streak-milestone-design-animation/) |
| Introdução e identidade visual | 9,2 | A carteira, as trilhas e os prêmios compartilham metais, cores e estados. A conclusão de todos os hábitos ganhou uma mensagem diferente daquela de agenda vazia. Revisei as animações quadro a quadro e conferi a versão isolada no iPhone. [Duolingo, redesenho das abas principais](https://blog.duolingo.com/core-tabs-redesign/) |
