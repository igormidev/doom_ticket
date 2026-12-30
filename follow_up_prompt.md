# Introdução
Vamos fazer um re-branding completo do app.
Vai ser uma tarefa altamente complexa, porfavor teste tudo quando terminar (inclusive no dispositivo fisico).

Quero criar uma gameficação do app com mecanica de drops.
Também quero adicionar outras coisas no app pra fazer ele ser mais "addictive" pros usuários — como o duolingo é (vai ser uma referencia máxima pra nós)...

Inclusive, teremos um mascote (NÃO AGORA, somente no futuro... mas já avisando)...
Isso fará parte do re-branding que vamos fazer na UI do app.
Esse prompt vai ser gigante.
Eu vou separar esse prompt ele por "sessões"...
Eu quero que cada sessão tenha MAXIMA DA SUA ATENçÃO.
Eu espero que você crie agentes para revisarem cada uma das sessões. Para cada uma das sessões, eu quero que você crie um agente que vai ser responsável por ler a sessão. Ou seja, ele vai ler esse markdown inteiro e ele vai entender aquele segmento daquela área, por exemplo, a área de gamificação. Ele vai ver o que foi implementado e dar uma nota de 0 a 10 se a implementação foi boa. Essa instância deve procurar referências na internet e pesquisas do que deixa as coisas mais interessantes, tal e como fazer uma UI que tem intenção. Isso é uma grande diferença em fazer para o app não parecer vibe coldado. Ele tem que parecer um app feito com intenção. Eu quero que ele revise tela por tela. Você já pode abrir todas as telas e dar esses sprints para ele revisar, em vez dele ter que abrir todos os lugares relevantes, e comentar sobre animação. Essa instância deve olhar o código, tudo relacionado àquela sessão. Lembrando: para cada sessão, vai ter uma IA para revisar o que foi feito e dar uma nota de 0 a 10, olhando a implementação tanto da UI quanto do servidor, vendo se, no lado do servidor, pode eventualmente acarretar problemas e esse tipo de coisa. Não tem problema se isso gastar muitos tokens. Eu não estou me importando. Eu quero algo com qualidade, então não precisa rushar. Cada IA vai rodar uma por uma, a IA de revisão, e somente quando uma IA de revisão terminar que você vai passar para a próxima sessão do readme para a proxima ia revisar.

Então, em síntese, você vai fazer a task inteira de uma vez, óbvio. Você vai fazer etapa por etapa: quebre tudo em tarefas, faça da forma que você sabe, e você deve ultra thinkar para cada tarefa. Você deve pensar muito.
Estou realmente pensando para caralho nessa task ou estou sendo preguiçoso? Eu quero ver isso na sua cadeia de pensamento, tá? Eu quero literalmente ver você se perguntando se você está sendo preguiçoso na sua implementação.
Após você implementar tudo que está nesse readme, antes de passar para nenhum revisor, você vai revisar tudo e tentar quebrar tudo em mini pedacinhos, mini checklists, para ver se teve qualquer coisinha de nada no prompt que você esqueceu. Até mesmo uma frase que foi bem curta no prompt: se naquela frase eu mencionei algo que deve ser feito e que não foi feito, você deve ir lá e refazer.
Somente após isso, você vai criar instâncias para revisar bloco por bloco, né? Então vai ter uma para revisar mecânica de drops, outra para revisar o rebranding etc etc... Todas marcadas com "#" aqui nesse markdown.
Todos têm que dar uma nota de 0 a 10, e somente no momento que a IA de revisão deu uma nota 9, você pode ir pro próximo. Enquanto ela não der uma nota 9, ela vai te dar feedbacks, e você vai ter que iterar nesses feedbacks para tentar melhorar e, assim, ganhar uma nota maior.

Outra coisa; somente pra sessão "# Tasks menores mas importante" eu quero que você crie revisores que revisem cada "##" subsessão... pois são muitas tasks.

E sobre as animações que eu vou mencionar nesse prompt (como o da forja entre outros): Elas não precisam ser computadas na hora com elementos do flutter, isso deixaria muito pesado... você pode criar um asset rive (melhor que lottie) e usar — muito melhor em questão de performance eu acho... 

Cara, você tem que testar de forma obrigatória no dispositivo físico, meu iPhone, porque eu vou deixar ele aqui e você pode controlar lá ele com o Computed Use. Mas, claro, antes, teste no emulador e só depois parta pro iPhone, pra algo que você julgue que ainda precisa ser validado num dispositivo real.

Então, valide o máximo que der com dispositivo físico e com o dispositivo real, apenas o que faltar, que não deu para testar com o dispositivo físico. Lembrando que você tem a minha conta logada, então, no final, garanto que está logado, mas eu não quero que você delete coisas minhas ou algo do tipo, porque eu estou usando a minha conta. Por favor, tome cuidado com isso.

Você pode criar contas de teste para testar no emulador e no desktop, mas, quando for para minha conta, tome bastante cuidado para não deletar nada. Se você criar algo depois, tente ir no banco de dados e talvez apagar para não ficar na análise ou algo do tipo. De forma geral, evite o máximo que der, porque eu estou usando o app.

Por enquanto, só eu uso o app, mas eu não quero que o app quebre, porque senão vou perder até onde eu já fui. Inclusive, algo importante é que você pode testar nas minhas contas se os badges aparecem, porque eu quero que eu possa ir lá e abrir todos os baús que eu tenho direito de tasks que eu já concluí.

Perfeito, então não vai ser só as próximas pessoas que vão ver. Eu também já vou ver, porque os baús vão estar lá na trilha e eu vou poder clicar nos que eu já fiz. 

# Tasks menores mas importante
Aqui, eu vou listar algumas tasks menores que eu quero que você faça. Inclusive, você pode começar fazendo elas primeiro, porque elas estão relacionadas ao estado atual do app, antes de começar a iterar nas próximas coisas. 

## Remover refresh fixo na appbar
Todas as tabs do app têm um botão de refresh lá em cima, e esse botão não precisa existir na versão mobile. Eu quero que você, para cada tela, faça com que, se eu arrastar para cima, ele já comece a recarregar automaticamente, claro, se eu estiver no topo. Isso é um comportamento que já existe em outros apps. 

## Melhorar comportamento da "appbar"
A app bar atualmente fica fixa no topo. Eu não gosto disso. Eu queria que, quando eu scrollasse para baixo, ela automaticamente desaparecesse e, quando eu desse um tapinha para cima, ela automaticamente aparecesse de novo. Claro, não um tapinha leve, né? Mas, enfim, você entendeu? Começasse a scrollar para cima, ela já aparecesse. Mas não precisa ser só um tapinha, não, ok? Porque isso fica melhor, né? Porque a app bar não tem que ser sempre fixa ali em cima, sempre aparecendo. 

## Fazer fetch de forma mais constante
Eu quero que você faça outra coisa. É muito comum que eu, por exemplo, esteja com o celular desligado e, quando eu ligo, ele ainda está no aplicativo. Eu quero que, quando eu fizer isso, o aplicativo estava em background e foi selecionado de novo. Eu quero que você automaticamente faça um fetch de todas as informações de todas as tabs, ok, para garantir que a gente está atualizado, principalmente da tab de bilhete, hábitos e tarefas e análise. Essas três tabs têm que estar sincronizadas.
Atualmente, no desktop, você já faz isso, mas somente para a tab de fila. Quando eu entro na fila, você sempre busca os dados mais atuais, mas eu quero que você faça isso em todas as tabs agora, tanto mobile quanto desktop. Se o app não estava focado no desktop, eu cliquei nele, ele tem que fazer uma busca rapidinha, claro, no background, e aí atualizar os ítens na minha frente.

## Pre-loading das telas
Quando o aplicativo abre, ele sempre abre na tab de bilhetes, mas tem um problema. Quando eu clico para ir para a tab de tarefas, ele sempre demora um pouquinho mais a carregar. Eu gostaria que você já carregasse essas coisas em background.

Claro, a prioridade sempre, sempre vai ser carregar os bilhetes, a tab de bilhetes, mas eu queria que, em background, você carregasse os dados da outra tab. Inclusive, isso é algo importante de ser feito até para melhorar a experiência do app na primeira abertura.
Quando eu estou vindo de um aplicativo, por exemplo, eu cliquei para abrir o Instagram e ele me redirecionou para o aplicativo. Como ele tem que fazer o loading de outras tabs, isso faz demorar um pouquinho mais para aparecerem meus bilhetes, e eu não gosto disso.
O que eu prefiro que você faça no lugar disso é: você vai separar o loading de cada tab. Faça com que tenha carregamentos separados e não precise carregar todas as tabs para mostrar. O loading do bilhete é feito primeiro. Todas as dependências que precisa para o loading da tela de bilhetes aparecer vão ser feitas primeiro. Assim que elas terminarem, você vai, em background, fazer o loading das outras tabs, sendo a ordem: hábitos e tarefas. Você pode rodar em paralelo para buscar os dois ao mesmo tempo e, depois, você faz o loading da tela de análises.
Note: se eu clicar na outra tab, nada deve bugar. Eu devo ver apenas o loading, porque, por exemplo, a tela de análise não está carregada ainda, mas nada deve quebrar.
Por último, você faz o loading da tela de settings, porque, se eu abrir o aplicativo e clicar em settings, imediatamente ele já abre de cara. Eu acho que você está colocando ele como loading requerido para o app abrir. Não é. A única coisa requerida para o app mostrar algo logo é a tab de bilhetes, porque, igual eu falei, muitas vezes vai ter o comportamento do usuário tentar abrir um aplicativo, ser redirecionado para o app onde ele tem que rasgar um bilhete. Isso tem que ser muito rápido para ele poder rasgar e voltar para o app logo.
Para isso ser muito rápido, a gente tem que carregar a tela de bilhetes em velocidade recorde. Por isso, otimize para caramba isso. 

## Mover o botão da appbar e transforma-lo em um FAB...
Isso está no mesmo esforço da outra task, onde a gente removeu o botão de refresh da app bar. Eu quero deixar essa app bar o mais clean possível. Eu quero que você mova o botão de adicionar para ele ser um floating action button nas telas em que ele aparece. Quando eu mudar para a tela, deve ter uma animaçãozinha dele aparecendo e sumindo quando eu vou para outra tab em que ele não existe.

Agora, a gente tem que ter um cuidado. Na tela de hábitos, eu consigo scrollar até embaixo. Eu preciso que você adicione, dentro da listagem, dentro do list view, um sized box no final, do tamanho mais ou menos do floating action button. Assim, se eu scrollar até o final, vai ter um espaço pro floating action button aparecer tranquilamente, sem estar na frente de nada. Isso é bem importante.

Da mesma forma, na tela de tarefas, nessa grid, no final dela, tem que ter uma forma de você mostrar mais no fundo para que o floating action button não fique em cima de nada na tela de tarefas também...
Lembrando, cara: não adicione um pad embaixo, não, porque, porra, vai quebrar a experiência. Eu quero que as linhas que separam as divisórias continuem indo até o fim, ok? Então, vai ter um espaço vertical ali que vai estar vazio em todas as colunas, mas a experiência de navegar nessa tela não vai ser quebrada, ok? 

## Quero mover a tab de "Análises" pra dentro do ajustes
A tela de análise vai ficar dentro do ajuste, e ela não vai mostrar tudo o que existe na tela de análise. Na verdade, ela vai ser um card que vai mostrar alguns dados. Selecione alguns dados para mostrar, os que você achar mais interessantes. Talvez uns três cards dessa tela de análise e um botão de "Ver mais" que o usuário pode clicar, e aí sim vai abrir essa tela, onde ele vai conseguir ver todas as análises.
Claro, o loading pode ser mais rápido por conta disso. Você pode carregar somente os dados dessas coisas que você vai mostrar e não necessariamente tudo, porque o resto você carrega quando ele de fato clicar para entrar na tela de análise. Dá para otimizar também nesse sentido, mas, claro, os dados que você vai mostrar você já pode pré-carregar, como eu mencionei na task lá de pré-carregamento. 

## Tire o "Excluir conta" e o "Sair" de cards...
Deixe os botões no final, mas faça eles estarem, não em cards, e sim numa linha normal, uma row. Por favor, coloque o Sair mais à direita e o Excluir conta à esquerda da linha. Coloque um ícone em ambos deles, ok? No caso do Excluir conta, que vai estar à esquerda, o ícone fica à esquerda, e, no Sair, que vai à direita, coloca o ícone à direita.

## Fazer bonûs nunca expirar
Então eu quero que o bônus seja totalmente diferente de todos os outros cards no seguinte sentido: quando eu ativar o bônus, ele vai começar a correr, mas ele é o único que eu posso ir lá e pausar. Eu posso ir lá e parar de usar. Isso faz ele ser bem diferente dos outros. Ele é mais especial no sentido de que eu controlo quanto que eu vou estar usando dele e, portanto, ele vale mais do que os outros tickets nesse sentido. É melhor ter 10 minutos em um ticket que eu posso pausar quando eu quero e usar somente o que eu preciso, do que outro em que, mesmo que eu não use os 10 minutos, eu gasto ele por inteiro.

Outra coisa que eu quero que você tenha em mente é que, para o Wi-Fi ficar fácil de entender, você sabe que, quando eu uso um ticket, os outros tickets ficam cinza.

Como esses outros tickets ficam cinza e o atual fica colorido, eu quero que apareça um botão bem grande nele, que vá de ponta a ponta dentro dele, claro ainda, com um botão "Pausar timer". Quando pausar, vai ter um botão de confirmação, e aí ele vai pausar o tempo.

A nível de UI, eu quero que você não deixe o cara pausar caso esteja faltando menos de 20 segundos, mas isso é apenas a nível de UI, ok? A nível de API, nada deve proibir explicitamente isso, claro. Caso dê um erro, por exemplo, eu abrir lá o diálogo de confirmar e aí o tempo acabou, aí só eu quem confirmo.

Primeiro, no app, o app deve fechar o diálogo automaticamente caso o timer acabe, mas, ainda que eu clique faltando alguns milésimos, ele vai chegar a enviar a requisição pro servidor. Aí apenas deve dar um erro, e tudo deve ser tratado tranquilamente, sem explodir nada ou o usuário ficar sem feedback. Mostre um toast que indique o que aconteceu. 

## Criar card "Integrações"
Atualmente, você colocou API anterior e agente pessoal MCP em dois cards diferentes, e eu quero mudar isso. Eu quero que eles sejam um único card. Por favor, coloque ele em um card chamado "Integração", que vai ser o último card, porque isso é a coisa menos relevante, e vai ter lá ambas as opções para expandir. O usuário ainda tem que clicar para expandir para ver. Por favor, faça o botão de expansão, e aí eu estou falando do aplicativo todo ser um pouco mais visível, porque isso aí está bem difícil de enxergar. Somente nesse card, não faça isso em outros lugares. Coloque essa opção como se fosse um pouquinho mais escuro, como se fosse um card dentro de um card. Aí vai separar bem: vai ter o título e o card dentro do card para ele poder ver. 

## Escolher apps pra bloquar tem que mostrar os icones do app
No card que mostra os apps para bloquear, você precisa colocar o ícone dos apps em vez de colocar o texto "5 itens selecionados", por exemplo. Você vai remover esse texto e vai colocar os cards. Caso ele clique para expandir, aí sim vai mostrar a lista embaixo, e os ícones vão automaticamente, numa animação muito bonitinha, para os respectivos lugares deles dentro dessa lista. Onde estava a linha dos ícones, vai aí sim aparecer o texto que aparece hoje. Vai ser uma animação bem bonitinha. Dessa forma, somente pelo ícone, ele consegue ver o que está bloqueado, e ele pode entrar caso ele queira. Ele pode expandir para ver os nomes dos apps. 

## Melhorar tela editar apps que bloqueiam
Quando eu clico para editar os apps que bloqueiam, ele mostra literalmente a mesma tela do onboarding, e isso não faz sentido, porque eu não estou fazendo onboarding. Eu já sei usar o app, então deve ser bem mais direto. Talvez já abrir a seleção de apps diretamente, sem precisar de mais nada, onde eu vou poder selecionar os apps, e aí eles já aparecem. Acho que assim pode ser melhor. 

# Mecanica de forja
Eu quero que eu consiga "juntar" tickets...
Às vezes é muito ruim ficar fazendo uma sessão de 3 minutos e ficar voltando e usando vários tickets de 3 minutos. Eu quero poder fundir esses tickets de 3 minutos em um ticket maior e para isso é que vai servir a Forja.

O que vai acontecer vai ser o seguinte: você vai adicionar um segundo floating action button. Esse floating action button vai ter um ícone de Forja. Ele vai estar no lado direito, mas ele vai ter o mesmo tamanho do outro floating action button. Quando o usuário clicar nele, ele vai poder fundir os tickets. Isso é bem importante.

Basicamente vai abrir um button sheet que vai ter a listagem de todos os tickets, só que aqui ela vai ser bem mais simples, no seguinte sentido: vai ser várias rows, várias linhas. Cada linha vai ter um radio button que eu consigo selecionar. Eu consigo selecionar mais de um e, do lado, o ticket não vai ter toda aquela glamourização. Vai ser basicamente um card com aquela UI daquela parte do ticket embaixo e com um pontilhado atravessando.

O texto vai estar acima desse pontilhado porque vai estar centralizado dentro do card, mesmo que fique acima desse pontilhado, até porque a gente tem pouco espaço. Vai ficar o tamanho de uma linha, porque vai ficar mais compacto.

Nesse texto a única coisa que vai ter são os minutos, que vão estar em bold, numa fonte maiorzinha, para dar para entender, e depois uma divisão e os nomes do título da tarefa que foi feita para pegar aquele bilhete. Eu vou conseguir fundir vários e eles vão virar um único bilhete só.

Lembrando: o esquema de cores continua no sentido de que ele vai mostrar a cor à qual ele está mais próximo. Por exemplo, se, depois de juntar 3 tickets de 3 minutos, eu somar 9 minutos, ele vai ficar da cor prata, porque a cor prata é de 10 minutos, se eu não me engano. Ele está mais perto de 10 minutos do que, por exemplo, de 5 minutos.

Eu vou poder clicar rapidamente e selecionar quais que eu quero. Assim que eu selecionar 2, o botão de juntar vai aparecer. Eu quero que você faça uma animação lot bem bonita de uma forja e um martelo batendo. Talvez possa mostrar 2 tickets vindo junto, um martelo batendo, e eles virando 1 ticket só de outra cor, a cor indo lentamente mudando para outro ticket.

Faça essa animação e, embaixo, um texto escrito: "Combine o tempo de tickets para criar um ticket com uma sessão de tempo maior".

Só que vai ter uma perda em fazer isso. 
Cada ticket fundido perde alguns segundos;
- Ticket de 3m  perde 15seg
- Ticket de 5m  perde 30seg
- Ticket de 10m perde 1m
- Ticket de 15m perde 1m e 30seg
- Ticket de 30m perde 3m

Inclusive, quando eu clicar no botão de confirmar, ele vai mostrar um dialog que vai mostrar um breakdown. Ele vai mostrar como se fosse uma conta, mostrando o que cada um perde. Embaixo, um texto em cinza, mas opaco, mas que o usuário ainda assim consiga ler com facilidade, que fala que a forja é imperfeita e que, ao juntar tickets, você perde um pouco do tempo que eles te dão (algo assim, escreva melhor).

Lembrando que o ticket bônus nem aparece como opção para ser misturado, ok, porque ele não entra nesse meio. 

# "Game-ficação" do app
Eu quero fazer o app ser prazeroso de usar... Então vai ter mecanicas de jogo. Todas BEM intuitivas, nada complicado pra, assim, até pessoas que nunca jogaram um video game na vida conseguirem entender.

Quero colocar a mecanica de baús, pro usuário se sentir motivado a fazer as coisas pois tem um baú com várias possíveis recompensas.

A animação do baú tem que ser perfeita. Eu quero que você veja quadro por quadro e veja se não tem nenhum quadro que é estranho. É para você ter extrema atenção nos detalhes para que essa animação fique legal, ok?

O item tem que sair de dentro do baú de forma natural, como se ele estivesse dentro do baú e não estivesse saindo por fora dele de uma forma estranha. Também faça aquela UI gostosa em que eu tenho que clicar três vezes no baú para ele abrir. Cada vez que eu clico, tem um feedback de áudio, e ele fica um pouco maior e balança, e algo do tipo.

Lembrando que você tem um MCP do Epidemic Sound, então você pode baixar músicas de lá e colocar. Eu não tô falando só aqui, mas em todo o app, para o app parecer mais vivo. Por favor, faça os ticks do som alinharem com o que está acontecendo, ok? Isso é de suma importância.

Claro, não garanto que não tenha som tocando enquanto, por exemplo, a animação já acabou. Você tem que ter atenção nesses detalhes para todas, 100%, das animações. 

# Mecânica de expiração
Os tickets agora vão expirara depois de um tempo.
Todos, menos o de ametista (que é o bonûs).
Esse nunca expira e nem tem data de expiração.
Os tickets expiram em 48hrs por padrão (drops podem aumentar esse tempo).

Detalhe: quando eu uso a forja, o ticket gerado pela mescla de tickets vai ter a media de todos os tickets — mas vai ser uma média ponderada onde quanto mais minutos tem o ticket mais o tempo pra aquele ticket expirar pesa na conta... E no final, adicione +20% no tempo também.

# Mecanica de drops
O drop nada mais é que o baú. Vamos chamar isso de modificador pro usuário.

Essa tela vai ser interessante...
Na tela, vai ter basicamente um grid mostrando cada um dos itens. No mobile, provavelmente vai ser um grid de 3 na horizontal, mas, no desktop, pode ser um grid maior, né? 
Ali vai mostrar todos os itens que eu tenho. Muito importante.
Eu posso clicar em qualquer um, e vai abrir um button sheet que vai explicar o que aquele item faz. Vai ter um botão para eu usar o item, e assim ele vai ir para a próxima fase, onde vai abrir um button sheet, que vai perguntar quais são os tickets em que eu quero usar o efeito etc (caso seja esse tipo de tarefa).
Mas vale lembrar que nem todos vão ficar nessa tela, porque, por exemplo, o de ticket, ele vai ir para a tela de bilhetes, ok? Ele vai ser tratado como bilhete normal. 

Eu coloquei uma lista abaixo de todos os modificadores que tem em formato bullet point, e eu quero que você faça alguns serem mais raros que outros. Eu coloquei o peso de cada um na frente.

Tem o bullet point na frente, tem o número. Esse é qual que deve ser o peso dele? Quanto maior o número, maior a chance dele sair, porque ele tem um peso maior na estatística de chance de sair, mas, claro, todos eles podem sair. 

Drops possíveis:
- 7984    Aumentador de ofensiva 1%
- 2769    Aumentador de ofensiva 2%
- 1279    Aumentador de ofensiva 3%
- 832     Aumentador de ofensiva 5%
- 3514    Escudo de ofensiva bronze
- 2024    Escudo de ofensiva prata
- 1279    Escudo de ofensiva ouro
- 832     Escudo de ofensiva diamante
- 6494    Dobro de tempo quando receber próximo bonus
- 2769    Triplo de tempo quando receber próximo bonus
- 416     Quintoplo de tempo quando receber próximo bonus
- 10219   Ticket de 3 min
- 7239    Ticket de 5m
- 4259    Ticket de 10m
- 2769    Ticket de 15m
- 1279    Ticket de 30m
- 4259    Upgrade Forja dourada
- 2024    Upgrade Forja lendária
- 2769    +50% (1.5x) o tempo de bonus atual
- 1726    2x o tempo de bonus atual
- 1130    3x o tempo de bonus atual
- 1577    Conversão de tempo de ticket pra bonûs
- 7239    Aumenta o tempo de expiração de um ticket em 48 horas (versão bronze)
- 2769    Aumenta o tempo de expiração de 3 tickets em 48 horas (versão prata)
- 2471    Aumenta o tempo de expiração de um tickets em 7 dias (versão ouro)
- 1279    Aumenta o tempo de expiração de 3 tickets em 7 dias (versão ouro)


PS: A soma dos pesos dá 83.200.

Explicação dos drops:
### Ticket de X
O mais simples de todo: o usuário simplesmente ganha um ticket que vai ficar lá na tab de bilhetes dele de X minutos, quanto mais minutos vale o ticket, menor a change de vir no drop.

### X de tempo bonus
Esse é bem autoexplicativo também pelo seu nome. Basicamente, quando eu for ganhar o bônus, eu vou dobrar, triplicar ou quintuplicar o valor que eu irei receber.
Vamos supor que o meu hábito está até o nível 5% de ofensiva. Caso eu tenha ativado o dobro de tempo, ele vai dobrar: em vez de 5%, vai virar 10%. Caso eu tenha 20%, ele vai virar 40%, e por aí vai.
Agora eu quero que você note uma coisa. Quando eu clico lá nos botões de ver os drops e eu escolho para usar esse tipo de drop, no momento em que ele for usar, você tem que deixar bem claro para o usuário: o efeito vai ser ativado no próximo dia, quando for recalculado o quanto eu vou ganhar por aquele hábito, ok? Não é ativado imediatamente. Ele vai ser ativado apenas depois, no próximo dia, quando for recalculado o quanto eu vou ganhar de bônus por ofensiva. 

Lembrando que, no momento que eu usar esse item, os outros itens do tipo devem ficar cinzas, ok? O item que eu usei, ele vai ficar soltando um brilho e vai ficar com uma borda dourada em volta dele, ok? Por favor, faça a borda em volta dele, não em volta de um card.

Quando eu clicar em outros itens, vai mostrar um toast falando que eu já usei um item desse tipo e que ele vai ser ativado amanhã. Caso eu clique no item que eu efetivamente ativei, vai falar que o efeito dele vai acontecer amanhã, quando não virá o dia. 

### X de tempo bonus atual
Isso é basicamente um multiplicador no tempo de bônus que eu tenho atualmente. Veja: atualmente eu tenho o tempo bônus, correto? Quando eu uso esse modificador, ele vai simplesmente, na hora, no mesmo instante, duplicar aquele bônus. Supondo: se eu tenho, no meu ticket de bônus, que é ametista, 5 minutos e eu uso o de 3x, ele vai automaticamente triplicar para 15 minutos. O de 2x iria para 1 minuto. O que só aumenta em 50% iria para 7 minutos e meio, se eu não me engano. É basicamente isso: ele vai alterar o tempo já atual do bônus, e eu quero que, quando eu clico para usar, eu vou ter que confirmar. Na verdade, todos vão ter esse comportamento: eu clico no bônus, abre um bottomsheet, e aí eu vou ver as informações daquele bônus. Eu clico em ativar, e aí vai para a próxima tela, onde eu vou escolher quais os tickets, caso seja o caso de usar ticket. Mas, nesse caso aqui do bônus atual, eu não vou ter que escolher nada: é ele, mas ele vai mostrar o quanto que está o meu atual e quanto que ele vai ficar se eu usar esse ticket.

### Aumenta o tempo de expiração de X ticket(s) em X horas
Isso é bem fácil de entender. Como eu disse, os tickets têm um tempo em que eles expiram. Então, com isso aqui, você pode só aumentar o tempo de expiração dos seus tickets. 

### Conversão de tempo de ticket pra bonûs
Ao usar esse item, você escolhe um ticket e o tempo dele é adicionado no ticket ametista bonus.
Isso precisa ser claro pro usuário com uma animação que mostra os numeros de um diminuindo e aumentando no outro de ametista e particulas saindo de um pro outro como se o de ametista tivesse "sugando" aquele ticket...
O ticket então é destruido (já que ele foi "transferido" pro ticket bonus)

### Upgrade de forja
Como eu mencionei anteriormente, agora a gente vai ter uma forja em que a gente pode juntar tickets para assim ter uma sessão de doom scrolling maior. Eu quero aumentar, eu quero fazer, só que o problema é que essa forja faz a gente perder alguns minutos ao ser usada. Mas, quando a gente usa, ganha uma forja dourada ou lendária. Ela fica ativa durante 24 horas, e isso vai mitigar este efeito. No caso da Forja Dourado, a gente não perde minutos ao usar a forja para fundir tickets. Aquele desconto que a gente tinha em cada ticket não vai ser aplicado quando usamos a Forja Dourada, e a Forja Lendária vai ainda aumentar. Aquele mesmo valor que seria diminuído, na verdade, vai ser acrescido, e vão ser exatamente os mesmos números, só que ao contrário. Em vez de diminuir, vai acrescer. Então o usuário vai ganhar minutos ao fundir tickets.

### Escudos
Essa é uma mecânica fundamental para o aplicativo, para ele ser viável, porque é inviável ter um sistema de gerenciador de tarefas que não funcione, por exemplo, quando você estiver viajando. Simplesmente não tem como isso ser feito, porque, quando eu estiver viajando, por exemplo, se eu tiver uma task que é trocar o lixo da minha cozinha, obviamente eu não vou fazer isso quando eu estiver em um resort viajando.
Portanto, os escudos servem para que eu não perca minha ofensiva. A ideia é que o usuário vá acumular escudos e que ele não os use de imediato, e que ele guarde o uso para um momento em que ele for tirar férias, por exemplo, para que assim ele possa aplicar escudos em hábitos que ele sabe que não vai conseguir fazer durante as férias, para que assim ele não perca os bonus de ofensiva de cada hábito.
E existem alguns tipos de escudo. Quanto melhor o escudo, mais dificil é de tirar ele no drop.
Então, a idea é que quando um hábito não é feito e a ofensiva iria ser resetada o que vai acontecer invez disso é que o contador de escudos vai diminuir em 1 (caso tenha). Mas se não tiver nenhum escudo ai sim o hábito simplesmente reseta.

- Primeiro, o escudo de bronze — o mais fraco.
Selecione apenas 1 hábito pra ganhar um escudo.
- Segundo, o escudo de prata
Selecione 3 hábitos para ganhar um escudo.
- Terceiro, o escudo de ouro
Todos os hábitos ganham 1 de escudo
- Quarto, o escudo de diamante
Todos os hábitos ganham 2 de escudo

Lembrando que escudos vão ser acumulativos, ok? Então, eu posso adicionar mais de um escudo em cada um dos meus hábitos. Por exemplo, se eu apliquei o escudo de bronze em um dos meus hábitos e, logo após, eu apliquei um escudo de prata em três outros hábitos (incluindo aquele que eu tinha inicialmente selecionado de bronze), o que vai acontecer é que o contador de escudos vai para cima. Então, sempre vai ter o ícone de escudo e o contador acima dele, igual é com a ofensiva, e esse número vai para cima quando eu uso escudos e ele é o algo de qualquer escudo.

### Aumentadores
Esse drop é bem autoexplicativo pelo nome. Ele vai basicamente aumentar a minha ofensiva na quantidade de porcentagem indicada ali no drop. Isso vai me ajudar a bater aquela meta de 21% mais rápido, que é o máximo que eu consigo subindo organicamente as minhas ofensivas.
Antes de implementar isso, entenda profundamente como funcionam as ofensivas, ok, para que assim não tenha nenhum desentendimento e nenhum bug seja causado ao implementar essa feature. Note aqui, e somente aqui, usando o aumentador, que você consegue passar de 21, porque, se você bem lembrar, a lógica é:
- Caso eu não faça nenhuma instância daquela meta, eu perco a ofensiva caso eu não tenha escudo.
- Se eu tiver escudo, eu perco um de escudo.
- Caso eu tenha feito pelo menos uma vez aquele hábito, mesmo não batendo a meta, eu pelo menos mantenho o minha ofensiva como esta
- Caso eu tenha batido a meta, eu aumento em 1% a minha ofensiva até o maximo de 21%
E, como você pode ver pela lógica, a forma tradicional de aumentar só permite eu ir até 21%, mas, com os aumentadores, eu consigo passar de 21%. E, claro, acima de 21%, eu só consigo aumentar através de aumentadores e, de nenhuma outra forma, eu consigo fazer isso.

Mas tem um detalhe importante que você deve mostrar na área onde o cara seleciona quais aumentadores ele tem. Eu quero que você coloque duas sessões. Claro, o cara scrolla para baixo e ele consegue ver a segunda sessão.

A primeira sessão mostra os tickets que ele pode selecionar para aplicar aumentadores e, embaixo, os que ele não pode. Quais são os que ele não pode? Os que já estão muito à frente. Por quê? Eu quero evitar que o cara sempre coloque aumentadores em um único hábito, que é aquele hábito que está mais upado possível, que é o que mais dá minutos para ele. Senão, ele vai ficar focando apenas naquele hábito e não vai aumentar os outros. Eu quero que ele vá aumentando todos em simultâneo.

Portanto, eu quero que você olhe qual é o hábito com menos porcentagem na ofensiva, e esse número de porcentagem vai ser o nosso guia. Ele só pode usar os aumentadores em números que sejam iguais ou até 5 pontos maiores que aqueles. Se for mais de 5 pontos, ele não pode, porque significa que ele está em um tier que já está muito mais upado que o outro.

Por baixo das pan dos pandas, a gente vai criar aquela mecânica: o elo mais fraco da corrente é tão forte quanto o seu elo mais fraco. Isso significa que, se tiver um hábito que você está deixando para trás, esse hábito vai impedir você de usar aumentadores nos hábitos que você quer de fato. Você tem que upar ele também para ele ficar igual aos outros, porque, se os outros hábitos estiverem 5% à frente dele, que é o pior hábito, você não vai conseguir usar aumentadores nele.

Caso você já tenha batido os 21%, que podem ser batidos de forma orgânica, a única forma de aumentar é com aumentadores. Você só vai conseguir usar caso você corretamente equilibre todos os tickets numa porcentagem mais ou menos parecida, como eu disse, no máximo 5% de diferença. 

# Objetivos e sistema de emblemas
O usuário pode cumprir objetivos pra ganhar baús.
Os objetivos variam bastante.

1 deles sempre vai ser o "baú grátis" que o usuário vai ganhar só de abrir o app. Isso é para incentivar ele a entrar no app todo dia, porque pelo menos uma das missões, na verdade, nem vai ser uma missão. Vai estar ali só para ele resgatar. Inclusive, o nome pode ser "Baú Diário", algo do tipo, para ele entender que ele vai ganhar todos os dias. Inclusive, todos os objetivos vão ter um título e uma descrição. Aí, na descrição, você pode colocar que, só de abrir o app, ele sempre vai ter esse baú ali para abrir. Rapidamente, o usuário vai entender o padrão: todo dia tem um baú grátis ali pra ele pegar. 

Os outros 3, vão ser sorteados entre várias possíveis missões que envolvem os hábitos...

Cada um desses desafios libera um emblema...

Os emblemas são:
- Entre 3 dias seguidos no aplicativo: 1 baús
- Entre 7 dias seguidos no aplicativo: 2 baús
- Entre 21 dias seguidos no aplicativo: 3 baús
- Entre 30 dias seguidos no aplicativo: 3 baús
- Entre 45 dias seguidos no aplicativo: 5 baús
- Tenha uma ofensiva de 3%: 2 baús
- Tenha uma ofensiva de 5%: 3 baús
- Tenha uma ofensiva de 10%: 2 baús
- Tenha uma ofensiva de 15%: 2 baús
- Tenha uma ofensiva de 20%: 2 baús
- Tenha uma ofensiva de 21%: 2 baús
- Tenha uma ofensiva de 25%: 3 baús
- Tenha uma ofensiva de 3% em 2 hábitos ao mesmo tempo: 2 baús
- Tenha uma ofensiva de 3% em 3 hábitos ao mesmo tempo: 2 baús
- Tenha uma ofensiva de 5% em 2 hábitos ao mesmo tempo: 2 baús
- Tenha uma ofensiva de 5% em 3 hábitos ao mesmo tempo: 2 baús
- Tenha uma ofensiva de 10% em 2 hábitos ao mesmo tempo: 3 baús
- Tenha uma ofensiva de 10% em 3 hábitos ao mesmo tempo: 3 baús
- Tenha uma ofensiva de 21% em 2 hábitos ao mesmo tempo: 3 baús
- Tenha uma ofensiva de 21% em 3 hábitos ao mesmo tempo: 3 baús
- Use a forja pela primeira vez: 2 baús
- Use a forja pela terceira vez: 1 baús
- Use a forja pela quinta vez: 2 baús
- Use a forja pela décima vez: 2 baús
- Use a forja pela vigésima vez: 3 baús
- Use a forja dourada pela primeira vez: 3 baús
- Use a forja dourada pela segunda vez: 2 baús
- Use a forja dourada pela terceira vez: 2 baús
- Use a forja dourada pela quinta vez: 2 baús
- Use a forja lendária pela primeira vez: 2 baús
- Use a forja lendária pela segunda vez: 3 baús
- Use a forja lendária pela terceira vez: 3 baús
- Misture 3 bilhetes na forja: 2 baús
- Misture 5 bilhetes na forja: 3 baús
- Misture 7 bilhetes na forja: 4 baús
- Ao usar a forja, entre os outros bilhetes, use 2 bilhetes de 30m
- Crie seu primeiro hábito: 1 baú
- Crie seu segundo hábito: 2 baú
- Crie seu terceiro hábito: 3 baú
- Crie seu quinta hábito: 4 baús
- Crie sua primeiro tarefa: 1 baú
- Crie sua segundo tarefa: 2 baú
- Crie sua terceiro tarefa: 2 baú
- Crie sua quinta tarefa: 3 baús
- Crie sua décima tarefa: 3 baús
- Crie sua vigésima tarefa: 4 baús
- Crie sua 30th tarefa: 5 baús
- Crie sua 50th tarefa: 5 baús
- Crie uma hábito do tipo "Ir a um local": 1 baú
- Crie uma hábito do tipo "Fazer algo — Foto": 1 baú
- Crie uma hábito do tipo "Fazer algo — Video": 2 baú
- Crie uma hábito do tipo "Usar um app": 2 baú
- Entre na tela de analises pra ver suas estatisticas: 1 baú
- Adicione 5 apps pra sua lista de apps bloquedos: 1 baú
- Adicione 8 apps pra sua lista de apps bloquedos: 2 baú
- Abra seu primeiro baú: 1 baú
- Abra seu quinto baú: 2 baú
- Abra seu décimo baú 3 baús
- Abra seu 25th baús: 4 baús
- Abra seu 50th baús: 5 baús
- Abra seu centessimo baú: 6 baús
- Tenha um hábito com 2 de escudo: 1 baús
- Tenha um hábito com 3 de escudo: 2 baús
- Tenha um hábito com 5 de escudo: 3 baús
- Tenha dois hábitos com 2 de escudo: 1 baús
- Tenha dois hábitos com 3 de escudo: 2 baús
- Tenha dois hábitos com 5 de escudo: 3 baús
- Tenha três hábitos com 2 de escudo: 2 baús
- Tenha três hábitos com 3 de escudo: 3 baús
- Tenha três hábitos com 5 de escudo: 3 baús
- Use o aumentador de ofensiva pela primeira vez: 1 baú
- Use o aumentador de ofensiva pela segunda vez: 1 baús
- Use o aumentador de ofensiva pela terceira vez: 2 baús
- Use o aumentador de ofensiva pela 5th vez: 3 baús
- Use o aumentador de ofensiva pela 10th vez: 3 baús
- Use o aumentador de ofensiva pela 25th vez: 4 baús
- Use o aumentador de ofensiva pela 50th vez: 5 baús
- Use o aumentador de 5% pela primeira vez: 2 baús
- Usar o item que quintuplica o próximo bônus pela primeira vez: 2 baús
- Aumente o tempo de expiração de 5 tickets: 1 baú
- Aumente o tempo de expiração de 10 tickets: 1 baú
- Aumente o tempo de expiração de 20 tickets: 2 baús
- Aumente o tempo de expiração de 40 tickets: 2 baús
- Aumente o tempo de expiração de 75 tickets: 2 baús
- Aumente o tempo de expiração de 100 tickets: 3 baús
- Aumente o tempo de expiração de 150 tickets: 3 baús
- Crie pelo menos 1 tarefa por 3 dias seguindos: 1 baú
- Crie pelo menos 1 tarefa por 5 dias seguindos: 1 baú
- Crie pelo menos 1 tarefa por 10 dias seguindos: 2 baú
- Crie pelo menos 1 tarefa por 15 dias seguindos: 2 baú

Eu quero que você note que muitas dessas tarefas são basicamente a mesma tarefa, em que vai aumentando o nível de dificuldade. Para essas tarefas, eu quero que você crie apenas um card com a barra de progresso e que, em cada ponto, vai ter um bau.

Lembrando que você deve dividir exatamente igual, ok? Não vai ser proporcional ao número de dias seguidos ou nem nada do tipo. Vai ser sempre proporcional à quantidade de itens daquela instância. Se tiver 5 tasks do mesmo tipo, você vai pegar a barrinha e dividir em 5 espaços, e cada espaço vai ter um baú. No final da barrinha, vai ter um baú também.
Lembrando que, no início da barrinha, não vai ter, porque é para indicar que eu estou zerado e eu vou ir até o primeiro baú, né? É isso.

E agora eu quero que você pense numa lógica que indica que você sempre vai mostrar os mais fáceis de atingir em cima. Para ser bem honesto, não sei como você vai fazer isso, então talvez você precise escrever um script de modelo estatístico para determinar quais são mais fáceis de conseguir. Ou você pode pensar por você mesmo e os que você considera mais fáceis, você deixar por cima. São os primeiros a aparecerem, e os mais difíceis ficam mais embaixo. Claro, isso muda conforme eu for liberando. Talvez você dê uma pontuação de dificuldade para cada estágio ou algo do tipo, e aí as mais fáceis ficam sempre em cima.
Agora eu vou explicar como vai ser visualmente essa tab. Quando eu entrar na tab, a tab vai ter basicamente duas partes:
1. A parte onde ele mostra todos os emblemas que eu já consegui. Vai ser basicamente uma parte que vai ter o título e, logo embaixo, vai ter uma coluna de três itens. Sempre vai mostrar três emblemas por coluna e, na horizontal, vai mostrar até mostrar todos. Lembrando: vai ser um scroll horizontal, então eu vou ter que scrollar horizontalmente para ver todos os emblemas.
2. Quando eu clico nele, vai aparecer um tooltip do que precisa ser feito para conseguir aquele emblema, independente de eu ter conseguido ele ou não. Os emblemas que eu já consegui vão aparecer com opacidade de 100%. Os que eu não consegui ainda vão aparecer com opacidade de 35%.
De novo, eu quero que você coloque o primeiro item sempre como o item mais fácil e assim vai. A primeira coisa que o usuário vai ver vai ser sempre os itens mais fáceis, emblemas mais fáceis, porque aí vai ter uma sensação de que está preenchendo rapidamente, porque ele está fazendo os mais fáceis. Claro, se ele scrollar pro lado, ele vai ver que tem mais difíceis.
Lembrando de sempre mostrar uma pontinha do próximo emblema para o usuário, de forma intuitiva, para entender que tem como scrollar pro lado. Lembrando que o scroll deve sempre tocar na borda, ok? Ele deve até a borda do aplicativo, mas, claro, com aquele padding no início e fim da list view horizontal. Na verdade, seria um sized box, talvez.
Logo abaixo disso, porque vai ter bastante espaço abaixo, levando em conta que, como eu disse, vai ser uma coluna de só 3 itens de emblema, e o resto vai estar do lado por um scroll horizontal. A gente vai ter a próxima seção, que vai ter um título escrito "Resgates Pendentes", onde vão aparecer as tasks que eu já fiz.
Por favor, faça o card mostrar que elas estão feitas. Vai ser basicamente o mesmo card, só que com a linha preenchida até o ponto que eu já fiz, o baú lá brilhando. Se eu clicar em qualquer lugar do card, ele vai abrir a UI de abrir o baú.
E, por último, vai ter um título, e esse título vai basicamente informar que ali é a área de objetivos não feitos. Ele vai conseguir ver todos.

Lembrando que a área onde tem os objetivos que eu já fiz, mas ainda não colhi a recompensa, ao momento em que eu colher todas as recompensas, essa área vai sumir. Isso é bem importante, e assim eu vou conseguir ver todos os meus objetivos. Eu quero que a barrinha sempre se atualize de cada uma.

Supondo que tenha um objetivo que é, por exemplo, aumentar o tempo de expiração de 100 tickets e eu estou com 80: se, em algum momento, eu subir para 90, a barrinha deve andar. Mesmo que ela não chegue no próximo presente ainda, ela sempre deve ir andando.

Claro, isso é para o caso que é mais granular, porque tem alguns casos em que, quando ela anda, ela já pega o próximo baú. Mas, para os casos em que dá para fazer essa granularidade, eu quero que você faça.

Agora vamos conversar um pouco sobre loading. Você tem que fazer esse loading mega otimizado. Não pode demorar para carregar essa tela, e use skeleton loading para mostrar as coisas enquanto não carrega. Você pode carregar coisas separadas. Por exemplo, os emblemas, você pode carregar de forma separada, porque assim pode aparecer mais rápido, e depois vão aparecendo os outros. Faça o loading extremamente otimizado. Se precisar, adicione indexes no banco de dados para a query ficar mais rápida. 

# Nova tab
Vai ter uma nova tab no app que vai ter 2 tanto os objetivos quanto os modificadores.
Eu quero que você use aquele padrão de UI de sempre mostrar uma bolinha de notificação para indicar quando tem algo novo. Você vai mostrar isso na barra de navegação quando, nessa tab, tiver algum baú para ser aberto ou modificador novo que o usuário ganhou e ainda não viu.

Ao clicar na tab, nós vamos ter duas tabs aqui dentro, e eu quero que você faça o seletor de tabs ser grande, porque os outros seletores de tab que você usa no aplicativo são pequenos e difíceis de ver. Inclusive, eu quero ter aquela animação em que troca de um pro outro, bem bonita, em que o quadradinho onde mostra qual está selecionado literalmente desliza pro outro lado. Faça essa UI desse seletor ser linda, para deixar bem claro.

Uma delas vai mostrar os modificadores, e a outra tab vai mostrar os objetivos e os baús também. Quando eu clicar nessa tab para navegar, ele vai usar o seguinte comportamento: ele vai ver se, dessas duas tabs, tem alguma que está com notificação. Se sim, sempre navega para ela. Caso só tenha uma tab com notificação, agora, para o caso de ter duas telas com notificação (isto é, as duas telas têm algo novo), eu quero que você sempre navegue para a tela dos objetivos e sistema de emblemas. Para o caso de não ter nenhuma nova notificação em nenhuma das duas tabs, sempre vá para a última tab em que o usuário estava. Assim, vai ter um sentido de continuidade. Se eu trocar de tab e voltar, ele vai voltar exatamente para a última tab em que eu estava. 

Então, lembrando: pode ter dois indicadores de notificação, tanto uma notificação ali na bottom navigation bar quanto nas tabs que vão estar dentro dessa tab, porque ela vai ser uma tab com duas tabs dentro. No topo de cada uma dessas tabs, vai ter a notificação com o número correto.

Ok? Suponha: se eu abrir três maus e vierem três itens novos que eu não tinha visto ainda, vai ficar uma notificação de três na tab dos modificadores. Quando eu clicar, os modificadores vão estar lá com label de "new". Se eu trocar e voltar, eles vão simplesmente desaparecer, porque agora eles não são mais novos. No momento que eu entrar, o ícone de coisinha nova já vai desaparecer.

Da mesma forma, para a tela onde tem os baús, para cada baú que eu possa abrir, vai aparecer lá um indicador com o número de baús que eu possa abrir. Na barra de navegação, o indicador que vai aparecer vai ser a soma de todas as coisas novas que tem naquela tab.

Eu sei que isso vai ser algo assíncrono. No caso, o usuário vai abrir o app e, como eu disse, primeiro carrega o bilhete. De imediato, talvez não tenha a bolinha vermelha, mas ela vai aparecer logo depois.

No local onde ficaria a bolinha vermelha, eu quero que você coloque aquele spinner do iOS, que é clássico, que é basicamente um monte de linhas e fica rodando. Mostre exatamente no mesmo tamanho da bola e, sem considerar padding, tanto da bola quanto de tudo. Eu quero que você mostre exatamente do mesmo tamanho do que seria a bola, esse spinner do iOS. Depois, ela vai ser substituída pela bola da notificação, caso exista uma notificação. Caso não exista, não vai ser substituída.

Lembrando que aquela mecânica de fechar e abrir o app, no caso, tirar ele de foco e pôr ele de foco de novo, isso também vai fazer recarregar e ver de novo se tem alguma notificação agora. Pode ser que não tinha, mas depois passou a ter. Lembrando que isso deve ser integrado entre PC e celular.

Vamos usar a UI, o design pattern do optimistic first, que significa primeiramente otimista. Ou seja, sempre que eu fizer algo no app, eu quero que você dê uma geral no app e procure outros lugares em que você pode aplicar isso. Sempre que eu fizer algo no app, primeiro você mostra como feito e, por background, você envia para PI e deixa isso rodando em segundo plano.

Por favor, coloque nas guias de agente para os agentes usarem nesse padrão também, a não ser em casos em que realmente o usuário não pode fechar o aplicativo enquanto está tendo loading. Por exemplo, no caso em que ele envia uma foto para PI, a gente realmente tem que esperar antes de indicar para ele que está tudo correto, a imagem de ser enviada de fato. 

# Nova UI da tela de "hábito"
Vamos mudar totalmente como se parece os cards.
Tipo, totalmente. 
Então tenta me acompanhar: Como você bem sabe, pelo código, tem uma barra de progressão, e essa barra de progressão basicamente mostra até minha meta. Só que existem duas variáveis: a minha meta e o máximo que eu posso fazer no dia, e eu quero mostrar ambas nessa barra.
Portanto, eu quero que o final da barra seja o limite e, no momento da meta na barra, de forma proporcional, vai ter um claro indicador, talvez um traçado ali no meio, que indica qual é a meta, que claramente vai ficar antes do limite. Caso seja uma task que não tem meta, então ela só tem limite, ou vice-versa. Nesse caso, vai ser uma barra contínua. Isso inclusive serve para tasks de minuto.
Nesses dois pontos, tanto na meta quanto no final, vai ter um ícone de um baú, indicando para o usuário que, caso eu chegue ali, eu vou ganhar aquilo. Caso eu não tenha meta e eu tenha apenas limite, eu vou ganhar apenas um baú naquela task. Isso é um incentivo direto para o usuário criar metas e limites de forma diferente, porque, assim, na trilha, isso dobra a possibilidade de coisas que ele pode ganhar.

E eu quero adicionar uma nova linha, que vai indicar a ofensiva do hábito até o dia 21.

Assim, tem MAIS UM incentivo pra ele continuar mantendo a ofensiva.
Ele vai ver uma trilha e na trilha vai ter os baús que, quando ele passa por cima, vai ficar iluminado pra ele poder selecionar e abrir (a tela de objetivos e sistemas, a linha dos cards lá vai seguir o mesmo padrão de ui também em que tem que clicar no baú que vai estar com borda brilhando — uma borda envolta do baú exatamente).

Vai ser nos dias:
- Dia 3
- Dia 6
- Dia 10
- Dia 15
- Dia 20
- Dia 21 em diante todo dia dá 1 baú... sempre o último baú da trilha vai ficar iluminado assim que ele abrir o app e não fiver perdido a ofensiva.

Porfavor, faça o icone da ofensiva ser melhor... não combina nada com o app e ta muito grande... Diminui um pouco

E adicione no lugar onde fica o atual icone de ofensiva (que vai ser movido pra mesma linha onde tem a barra da ofensiva) o icone do escudo com um contador dentro que mostra quandos escudos tem (não mostre icone nenhum se não tiver nenhum escudo naquilo).