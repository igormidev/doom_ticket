# Publicação e testes obrigatórios do Doom Ticket

**Igor é o único usuário do Doom Ticket. Ele autorizou expressamente os testes em produção, o deploy do servidor quando necessário e a distribuição pelo TestFlight. Essa autorização vale para os próximos pedidos de teste deste projeto.**

- Sempre que Igor pedir para testar, publique uma nova versão no TestFlight para ele testar no próprio iPhone. Verifique o último build no App Store Connect, use um número inédito, valide o IPA assinado e acompanhe o processamento até confirmar a disponibilidade no grupo interno. O envio do arquivo por si só não conclui a tarefa.
- Se o teste depender de mudanças no servidor ou no banco, **faça deploy no projeto de produção `doomticket` do Serverpod Cloud**. Valide as migrações com dados anteriores, confira que a implantação terminou com sucesso e teste os fluxos afetados na URL de produção. Não peça novamente autorização para esse deploy. Em alterações só do cliente, confira a compatibilidade com o servidor ativo.
- Teste primeiro no simulador. Depois, atualize o iPhone de Igor pelo TestFlight, confira o número instalado e teste os fluxos no aparelho físico. Preserve a instalação, a sessão, os dados, os bilhetes e os baús pessoais. Para gravações de teste, gastos e exclusões, use uma conta descartável e confirme a limpeza.
- Informe separadamente o resultado do servidor, do TestFlight, da instalação e dos testes no aparelho. Se houver um bloqueio real, explique a etapa pendente e continue o que for possível. Siga qualquer exceção explícita dada por Igor no pedido atual.

# Integração do Doom Ticket com o Codex

Quando o usuário pedir uma atualização no MCP ou na skill do Doom Ticket, mantenha o repositório e as duas instalações locais sincronizados na mesma tarefa.

- Confira `mcp/`, `skills/doom-ticket/`, os testes e a documentação afetada. Preserve a configuração do usuário, as credenciais e as alterações locais que não fazem parte do pedido.
- Confira em privado o comando cadastrado em `codex mcp get doom_ticket --json` e o destino de `${CODEX_HOME:-$HOME/.codex}/skills/doom-ticket`. Se apontarem para o clone, as alterações já se aplicam a novas sessões. Se forem cópias, sincronize os arquivos correspondentes. Para instalar, siga o README. Nunca imprima a configuração bruta, chaves ou tokens.
- Rode `npm test --prefix mcp`, valide a skill com `quick_validate.py` do skill-creator e consulte `listTools` em um processo novo do MCP instalado. Informe o que foi sincronizado e se é preciso reabrir a conversa. Para testar gravações, use uma conta descartável.

## Navegação no Mac

- Faça cada linha da barra lateral responder ao clique em toda a largura e altura, inclusive nas margens e nos espaços vazios. Destaque a linha inteira sob o ponteiro e mantenha a seleção atual distinguível.
- Ao testar a navegação, percorra as seis abas na barra lateral e na barra superior, com e sem texto. Confira que o destaque acompanha o ponteiro, desaparece ao sair e mantém a página atual até o clique. Clique fora do texto e do ícone, perto das quatro bordas, e confira qual página abriu. Inclua essa verificação nas regressões da interface do Mac.

## Resposta imediata da interface

- Para alterações reversíveis, atualize a interface no toque, sincronize em segundo plano e restaure apenas o trecho afetado se houver erro. Mostre o motivo e respeite respostas mais recentes, inclusive de outro aparelho. Isole cada operação pela sessão que a iniciou.
- Aguarde a confirmação do servidor quando uma prévia puder simular acesso ou crédito inexistente, duplicar um resgate, perder dados ou interromper o envio de provas. Use o mesmo identificador em novas tentativas da mesma operação. O sorteio de baús, o saldo e os prazos pertencem ao servidor.

## Diretriz permanente de interface do Doom Ticket

- Todo cartão de conteúdo deve parecer um bilhete, inclusive em Ajustes. Reutilize `.ticketSurface()` ou o desenho do bilhete da tela para criar dois recortes laterais, um à esquerda e outro à direita, unidos por uma linha pontilhada suave. Componha o fundo em camadas, como um `ZStack`. Texto, ícones, contadores e ações podem ficar por cima da linha. Ela não deve reservar espaço, bloquear toques nem reduzir a legibilidade.
- Na grade de modificadores, mostre os itens diretamente no fundo e a quantidade grande com contorno. Apresente o detalhe e a escolha dos alvos em tela cheia. Indique a seleção dos bilhetes pela opacidade e pelo estado acessível, sem círculos ou caixas de seleção.
- Nos hábitos, a trilha de ofensiva começa sob o símbolo nativo `flame.fill`, pouco maior que o baú, com o percentual dentro dele. Mantenha o cartão compacto e sem círculos de histórico. Meça cada avanço pelo espaço visível entre os ícones. Com 4% de ofensiva, um terço do intervalo visível entre 3 e 6 deve estar preenchido.
- A trilha diária ocupa a linha inteira. Coloque os números abaixo, inclusive nos passos intermediários quando couberem. Mostre um baú por marco distinto de meta ou limite.
- Ao tocar em um baú disponível no próprio hábito, abra-o diretamente em tela cheia, sem dica intermediária. Use a mesma concessão do servidor e o mesmo fluxo de abertura de Recompensas. Para um baú bloqueado ou já resgatado, mostre a situação, a condição e o progresso atual.
- Nas trilhas e na chama, use um único balão cinza nativo com a ponta voltada para o toque. Não sobreponha um segundo fundo. Na chama, explique primeiro o máximo natural de 21% e que só aumentadores de porcentagem podem superá-lo. Mostre o dia da ofensiva e o bônus atual. Combine texto, símbolo e cor para distinguir os estados do dia. Use vermelho sem registro, azul em andamento, amarelo na meta com limite por atingir e verde no último marco. Trate o descanso por cota como neutro.
- Nas cinco abas do iPhone, aplique a margem superior ao início do conteúdo rolável. Ao abrir a tela, deixe título e controles abaixo da barra de status e da Dynamic Island. Ao rolar, deixe o título acompanhar a lista por trás da barra de status. Ele volta com o início da lista, sem ficar fixo nem reaparecer ao inverter o gesto no meio da página.
- No iPhone, a barra de abas flutua sobre as páginas, à frente dos botões de ação. A rolagem segue até a borda da tela e passa por trás do Liquid Glass. Nunca desenhe um rodapé opaco por baixo da barra. Confira o vidro com um bilhete passando atrás dele e verifique que, no fim da lista, o último item fica acessível acima dos controles.
