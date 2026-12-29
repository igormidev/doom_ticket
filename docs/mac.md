# Doom Ticket no Mac

<img src="screens/mac-guide.png" width="600" alt="Prévia da orientação narrada com a chave do Doom Ticket nos Ajustes de Acessibilidade">

## Janela e navegação

O app abre na área útil da tela. Arraste uma borda para redimensionar a janela. Um clique duplo no título da página alterna o tamanho. Em **Ajustes → Navegação**, escolha **Barra lateral** ou **Abas no topo**. O Mac lembra a escolha. Em janelas estreitas, a barra superior usa apenas os símbolos.

## Hábitos e bilhetes

Amplie a janela para ver mais colunas nas grades de Hábitos e [Bilhetes](screens/mac-wallet-24.png). O histórico de sete dias aparece depois do primeiro registro. Clique no hábito e escolha um dia para consultar até 30 dias de atividade. Pressione Esc para voltar à grade. Em **Editar hábito**, defina a meta diária em registros ou tempo de prática. Quando atingir a meta, abra **Metas batidas** para continuar registrando até o limite. Abaixo do pontilhado de cada hábito ficam o tipo de registro e a recompensa.

## Tarefas em análise

Crie a tarefa com descrição, critério de validação e recompensa. Para concluir pelo Mac, envie texto, imagem ou ambos. Se ganhar por minuto, informe o tempo e comprove a duração no texto ou na imagem. O Mac também analisa provas enviadas pelo iPhone quando o aplicativo está aberto e a IA está conectada. Abra **Fila** para consultar a decisão e o motivo de uma recusa. O bilhete só entra na carteira após a aprovação. Veja as [regras da agenda](planner.md).

## Fila de análises

Na aba **Fila**, clique em uma imagem para ampliá-la. Use **Rodar todos** para processar as pendências em ordem de chegada. Para um lote menor, clique em **Selecionar**, marque os itens e use **Rodar seleção**. As fotos marcadas ficam com borda dourada. É possível selecionar em mais de uma página.

<img src="screens/mac-queue-28.png" width="760" alt="Dois itens selecionados em uma fila de teste com fotos simuladas e histórico à direita">

Cada resultado gera um aviso. O histórico mostra os mais recentes no topo e fica abaixo da grade em janelas estreitas. Use **Tentar de novo** após corrigir um erro técnico. A aprovação e a recusa descartam a foto. A configuração do provedor continua em **Ajustes**.

## Configuração

1. Instale o Doom Ticket em Aplicativos, abra o app e entre na conta.
2. O app verifica a Acessibilidade ao abrir e ao voltar ao primeiro plano. Se o macOS confirmar o acesso, você entra direto na carteira. Se o guia aparecer, a chave ilustrada é apenas um exemplo. Use **Abrir Ajustes** e ative o Doom Ticket em **Privacidade e Segurança → Acessibilidade**. Se ele não estiver na lista, clique em **+** e selecione o app em Aplicativos. O guia fecha quando o macOS confirma o acesso.
3. Em **Ajustes → Bloquear neste Mac**, digite um domínio, como `youtube.com`, ou cole uma URL. A regra abrange o domínio e os subdomínios. O app descarta o caminho e os parâmetros da URL. Para bloquear aplicativos, selecione os arquivos `.app`.
4. Se quiser abrir o Doom Ticket ao iniciar a sessão, ative essa opção. O [macOS gerencia o item de início](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp).
5. Confira a lista antes de ativar **Proteger esta lista por 24 horas**. A confirmação suspende alterações da lista e a opção de limpar as regras da extensão pelo app. Os bilhetes continuam disponíveis. O contador avança durante o repouso. A data de fim fica nas preferências deste usuário do Mac e continua valendo depois de reiniciar ou sair da conta.

A narração em português e inglês fica no Mac. Você pode pausar, silenciar ou repetir o áudio. **Ajuda e privacidade** explica como adicionar o app à lista e quais dados são sincronizados. O menu de conta permite trocar de usuário antes de conceder o acesso.

Para conectar o [MCP do Doom Ticket](../README.md#instalação-no-codex), abra **Conta** no guia de permissões ou **Ajustes → Agente pessoal · MCP** no app. **Conectar MCP neste Mac** liga o agente à conta atual. A conexão funciona sem conceder Acessibilidade ao Doom Ticket. O acesso do MCP continua após sair. Para revogá-lo, use **Trocar chave** nos Ajustes.

A lista de bloqueios pertence ao dispositivo. As tarefas, os hábitos, os bilhetes e os registros enviados ao servidor pertencem à conta. Apagar a conta ou sair dela preserva as restrições locais.

## A chave está ligada e o guia continua aberto

Uma chave ligada pode estar associada a outro executável. Isso acontece, por exemplo, quando a autorização foi concedida a uma compilação ad hoc e depois você instalou uma versão assinada. O app verifica o acesso da cópia em execução antes de mostrar o guia, tocar a narração ou abrir os Ajustes. Se o macOS continuar negando acesso, confira a cópia e renove apenas a entrada do Doom Ticket.

1. Clique em **A chave já está ligada?** e confira o caminho. **Mostrar no Finder** revela a cópia em execução. Se abriu um backup, encerre-o com ⌘Q e abra `/Applications/Doom Ticket.app`.
2. Em **Privacidade e Segurança → Acessibilidade**, selecione a linha **Doom Ticket** e clique em **−**. Isso remove a permissão antiga e preserva o app e seus dados.
3. Clique em **+**, selecione o Doom Ticket em Aplicativos e ative a chave. Volte ao app. Se o macOS pedir, encerre e abra o app de novo.

## Atualizações locais no Mac

Use **Doom Ticket Debug** para testes locais. Ele usa assinatura ad hoc, identificador separado e outra entrada no Chaves. Para a versão de uso diário, mantenha o identificador, a equipe e a identidade de assinatura Apple Development da instalação anterior.

Encerre o app com ⌘Q antes de atualizar. O [instalador](../scripts/install-mac.sh) confere a assinatura e exige que cada cópia satisfaça o requisito de assinatura da outra. Se a validação falhar, ele preserva a instalação atual. Antes de substituir uma versão compatível, salva um ZIP em `build/`. O script não altera as permissões do macOS.

Para assinar uma compilação local, defina `IDENTITY_SHA1` com a impressão digital da identidade Apple Development instalada e `DEVELOPMENT_TEAM` com o identificador da equipe correspondente. Execute na raiz do projeto.

```sh
xcodebuild -project DoomTicket.xcodeproj -scheme Desktop -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build/mac CODE_SIGN_IDENTITY="$IDENTITY_SHA1" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" CODE_SIGN_STYLE=Manual build
scripts/install-mac.sh "build/mac/Build/Products/Release/Doom Ticket.app"
```

## Proteção adicional no Helium e Chrome

A extensão opcional redireciona as novas visitas bloqueadas para uma página local com as durações disponíveis. A confirmação de uso acontece no app. As regras já instaladas continuam no perfil do navegador mesmo quando o app fecha ou o usuário remove apenas o arquivo `.app`. Para isso, o navegador precisa manter a extensão ativa e a respectiva pasta.

1. Em **Ajustes → Proteção extra no Helium e Chrome**, clique em **Preparar pasta**. O Finder indica `~/Library/Application Support/Doom Ticket/Browser`.
2. Abra `chrome://extensions` no perfil que deseja proteger e ligue o modo de desenvolvedor.
3. Clique em **Carregar sem compactação** e escolha a pasta `Browser` indicada. Repita em cada perfil desejado. O modo anônimo depende de autorização separada no navegador.
4. Confira se o Doom Ticket aparece ativo na página de extensões. Abra um site escolhido para ver a carteira. Se atualizar o app, use **Mostrar pasta novamente** para copiar os recursos atuais e recarregue a extensão pelo navegador.

A extensão usa [regras dinâmicas](https://developer.chrome.com/docs/extensions/reference/api/declarativeNetRequest) persistentes e uma exceção temporária de sessão para o bilhete ativo. O navegador pode [adiar alarmes](https://developer.chrome.com/docs/extensions/reference/api/alarms) durante repouso ou alta carga. A extensão verifica as regras ao receber foco, ao trocar de aba, quando a carteira está visível e periodicamente. Uma mudança pode levar cerca de 30 segundos ou mais para aparecer se o navegador estiver em segundo plano.

A permissão para páginas HTTP e HTTPS permite aplicar uma lista editável. Em abas já abertas dos domínios escolhidos, a extensão usa a [API de scripts](https://developer.chrome.com/docs/extensions/reference/api/scripting) para cobrir a página e pausar áudio e vídeo quando o prazo termina, preservando formulários. Ela não lê textos digitados, envia dados pela rede ou mantém histórico de navegação. O arquivo local `policy.json` contém domínios selecionados, durações disponíveis, vencimento e idioma. A carteira pode estar desatualizada quando o app fica fechado. Abra o app para sincronizar.

## Alcance e recuperação

O objetivo é evitar desbloqueios por impulso. O [SelfControl](https://github.com/SelfControlApp/selfcontrol/tree/master/Block%20Management) foi uma referência de comportamento. O Doom Ticket mantém a proteção adicional nas regras do navegador. Os arquivos de hosts, o filtro de pacotes, o DNS e os certificados do sistema permanecem intactos.

- Mantenha o app aberto para proteger aplicativos e detectar sites via Acessibilidade. O Mac [oculta o aplicativo](https://developer.apple.com/documentation/appkit/nsrunningapplication/hide()) e mostra a carteira. O processo continua aberto, preservando os trabalhos em andamento.
- A leitura do domínio depende de o navegador disponibilizar a URL do documento ativo pela Acessibilidade. O painel nativo deixa a barra de abas acessível. Janelas especiais, conteúdo incorporado e navegadores sem essa informação têm cobertura parcial. A extensão funciona nos perfis compatíveis em que for carregada.
- Em uma emergência, encerre o app e desative a extensão em `chrome://extensions`. Uma aba coberta pode ser liberada com Escape. Quando a proteção da lista terminar, reabra o app e corrija as regras. Para remover a extensão de vez, remova-a em cada perfil. Depois, se desejar, apague apenas a pasta `Browser` do Doom Ticket.
- O dono do Mac mantém o controle das permissões, do navegador, das preferências e do relógio do sistema. A proteção local não garante resistência a alterações deliberadas nesses recursos. O servidor valida o gasto e o vencimento dos bilhetes.

## Tempo de uso e privacidade

O SDK marca [DeviceActivityCenter](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter) como indisponível em macOS nativo. O cliente Mac acompanha o [aplicativo em primeiro plano](https://developer.apple.com/documentation/appkit/nsworkspace/frontmostapplication) enquanto o Doom Ticket está aberto. Ele mede intervalos entre amostras consecutivas, desconsidera pausas maiores que três segundos, relógio regressivo e períodos após 90 segundos sem interação. Leitura passiva e vídeos longos podem ficar subestimados.

A contagem diária considera o fuso da conta e separa os intervalos na meia-noite. O cliente sincroniza os totais pendentes de hoje e ontem por tarefa. Um registro já confirmado só volta a ser enviado se o total aumentar. Não há reconstrução de períodos com o app encerrado. Durante um bilhete, a análise por destino envia segundos acumulados dos apps e domínios escolhidos. Um domínio correspondente tem prioridade sobre o identificador do próprio navegador para evitar duplicação.

A câmera é pedida ao abrir um hábito com comprovação visual. Revise a foto antes de enviá-la. O servidor a remove após uma decisão da IA. Para vídeo no Mac, o app mantém até 12 amostras JPEG ordenadas em memória e inicia a revisão ao parar. O provedor recebe imagens e o critério do hábito. A CLI pode usar arquivos temporários durante a análise. Não há gravação de áudio nem arquivo de filme.

## Verificação local

Execute os testes Swift a partir da raiz do repositório em um Mac com Xcode.

```sh
Apple/Mac/Tests/run.sh
DOOM_TICKET_TEST_HOVER=1 Apple/Mac/Tests/run.sh
Apple/Mac/Tests/capture.sh
DOOM_TICKET_TEST_HOVER=1 Tests/ReviewQueue/run.sh
Tests/ReviewQueue/run.sh --cloud
```

O teste da janela verifica a área útil na abertura, o tamanho após trocar de aba e o duplo clique para maximizar e restaurar. O teste de navegação usa preferências temporárias e verifica 270 cliques nas seis abas nos três formatos. A opção `DOOM_TICKET_TEST_HOVER=1` testa também o destaque em uma janela de teste posicionada sob o ponteiro. O script `capture.sh` usa dados sintéticos sem ligar a câmera. O teste da fila roda localmente por padrão. Com `--cloud`, ele usa uma conta descartável no servidor publicado, com anexos sintéticos e decisões simuladas.

Na verificação visual, percorra as seis abas em cada modo sem clicar. A [linha sob o ponteiro](screens/mac-sidebar-hover-23.png) deve clarear por inteiro, mantendo a página selecionada em dourado. Retire o ponteiro e confira se o destaque desaparece. Em cada linha, clique nas margens esquerda e direita, perto do topo e da base. Confira se o título da página corresponde à linha clicada.

Para testar a extensão com Node.js e Playwright instalados, use um Chromium compatível ou indique o executável do Helium. O teste abre um perfil temporário, usa sites `.test` servidos no loopback e encerra esse perfil ao terminar.

```sh
node Apple/Mac/Tests/browser.cjs
CHROMIUM_EXECUTABLE='/Applications/Helium.app/Contents/MacOS/Helium' node Apple/Mac/Tests/browser.cjs
```
