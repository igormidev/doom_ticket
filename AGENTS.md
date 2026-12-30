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
