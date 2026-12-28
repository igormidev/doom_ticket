# Integração do Doom Ticket com o Codex

Quando o usuário pedir uma atualização no MCP ou na skill do Doom Ticket, mantenha o repositório e as duas instalações locais sincronizados na mesma tarefa.

- Confira `mcp/`, `skills/doom-ticket/`, os testes e a documentação afetada. Preserve a configuração do usuário, as credenciais e as alterações locais que não fazem parte do pedido.
- Confira em privado o comando cadastrado em `codex mcp get doom_ticket --json` e o destino de `${CODEX_HOME:-$HOME/.codex}/skills/doom-ticket`. Se apontarem para o clone, as alterações já se aplicam a novas sessões. Se forem cópias, sincronize os arquivos correspondentes. Para instalar, siga o README. Nunca imprima a configuração bruta, chaves ou tokens.
- Rode `npm test --prefix mcp`, valide a skill com `quick_validate.py` do skill-creator e consulte `listTools` em um processo novo do MCP instalado. Informe o que foi sincronizado e se é preciso reabrir a conversa. Para testar gravações, use uma conta descartável.
