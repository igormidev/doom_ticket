# Mascotes para o Doom Ticket

## Nove personagens em pixel art

![Picote, Trinco e Breu na primeira fileira. Lume, Pausa e Vira em pixels na segunda. Bip, Brasa e Gema na terceira.](pixels.gif)

Os três personagens da primeira fileira são os originais. Os outros seis usam a mesma grade de 32 × 32, com silhuetas de uma cor e movimentos em pequenos saltos.

| Personagem | Gesto |
| --- | --- |
| [Lume](svg/pixel/lume.svg) | A mariposa recolhe as asas de bilhete e pisca ao pousar. |
| [Pausa](svg/pixel/pausa.svg) | Uma barra cutuca a outra até as duas ficarem alinhadas. |
| [Vira](svg/pixel/vira.svg) | Os olhos atravessam o gargalo da ampulheta antes da virada. |
| [Bip](svg/pixel/bip.svg) | O despertador acorda com o próprio alarme. |
| [Brasa](svg/pixel/brasa.svg) | A chama dos hábitos segue uma fagulha com o olhar. |
| [Gema](svg/pixel/gema.svg) | A pedra do tempo bônus flutua e pisca quando aparece um brilho. |

## Seis versões do Picote

![O mesmo bilhete amarelo com broto, fones, orelhas de gato, boné, óculos e coroa.](picotes.gif)

Abra o [provador](provador.html) no navegador. Escolha um acessório, mude as cores do bilhete e do detalhe e confira a miniatura de 32 px. Use **Baixar SVG animado** para guardar sua combinação. O provador funciona sem internet e as escolhas duram até fechar ou recarregar a página.

| Versão | Gesto |
| --- | --- |
| [Broto](svg/picote/broto.svg) | Segue com os olhos as folhas que crescem. |
| [Fone](svg/picote/fone.svg) | Fecha os olhos e marca o ritmo com os pés. |
| [Gato](svg/picote/gato.svg) | Mexe a orelha ao ver o canhoto escapar. |
| [Boné](svg/picote/bone.svg) | Dá dois passos e levanta a aba. |
| [Óculos](svg/picote/oculos.svg) | Dá um pulo para ajustar a armação que escorregou. |
| [Coroa](svg/picote/coroa.svg) | Pisca quando a coroa sobe e brilha. |

Cada SVG tem fundo transparente. O atributo `data-parte` separa bilhete, canhoto, olhos, pés e detalhe. Para manter o provador portátil, os seis SVGs também estão nos elementos `template` de `provador.html`, cada um com o nome do arquivo sem a extensão.

Os dois GIFs acima foram renderizados a partir dos SVGs animados. A opção de reduzir movimento do sistema mantém os SVGs e o provador na pose de repouso. Os GIFs repetem a animação de quatro segundos.

## Estudo inicial

![Picote destaca o canhoto, Trinco abre e Breu flutua. Lume bate as asas, Pausa junta as barras e Vira dá meia-volta.](movimentos.gif)

Minha escolha é o **Picote**. Ele tem a cor e os recortes do bilhete do ícone. O canhoto funciona como uma orelha. Dá para perceber que ele ouviu alguma coisa só de levantar um pouquinho essa ponta.

### Um gesto para cada personagem

| SVG animado | Quando apareceria | Ação |
| --- | --- | --- |
| [Picote](svg/picote.svg) | Ao rasgar um bilhete | Olha para o pontilhado e dá um pulo quando o canhoto se solta. |
| [Trinco](svg/trinco.svg) | Ao liberar o acesso | A haste do cadeado salta e ele pisca um olho. |
| [Breu](svg/breu.svg) | Na fila de análise | O fantasma de papel flutua e espia a fila. |
| [Lume](svg/lume.svg) | Ao receber um bilhete | A mariposa atraída pela luz da tela abre as asas em forma de bilhete e pousa na carteira. |
| [Pausa](svg/pausa.svg) | Quando o tempo acaba | Uma barra cutuca a outra e as duas ficam em posição de pausa. |
| [Vira](svg/vira.svg) | Ao começar um novo dia | Os olhos caem como areia. A ampulheta vira e eles voltam ao lugar. |

## Como eu animaria o Picote no app

- **Ao ganhar tempo**, o canhoto se levanta antes do salto, como se ele tivesse ouvido o crédito cair.
- **Ao rasgar**, os olhos seguem o dedo ou o ponteiro. Se a pessoa soltar cedo, ele volta a olhar para a frente. O canhoto só voa depois da confirmação do uso, junto com o movimento que o bilhete já faz. A área do gesto continua livre.
- **No resumo de tempo bônus**, os três furos acendem em lilás, um de cada vez, acompanhando a contagem do saldo.
- **Em dia de descanso**, ele recolhe os pés e fecha os olhos. O descanso faz parte da rotina.

Os movimentos se repetem a cada quatro segundos para facilitar a comparação. No produto, eu usaria uma reação curta por acontecimento. O usuário poderia continuar sem aguardar o fim da animação.

### Arquivos do estudo inicial

Os estudos de [pixel art](pixel.png) e [formas arredondadas](curvas.png) foram gerados com o imagegen integrado. Os [prompts](prompts.md) registram as duas direções. Os seis SVGs foram desenhados em uma grade de 32 × 32 com uma cor por personagem, olhos vazados e fundo transparente. Cada arquivo abre sozinho no navegador. As partes móveis têm identificadores próprios. Com a preferência de reduzir movimento ativada, o SVG mostra a pose de repouso.

O GIF é uma prévia dos SVGs. Estes estudos são independentes das telas do app.
