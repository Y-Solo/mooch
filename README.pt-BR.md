<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · **Português (BR)** · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Seu PC gamer, discretamente fazendo as vezes de servidor de IA local.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Por que isto existe

Um PC gamer é um pequeno milagre da engenharia. Ele também passa a maior parte da vida a 3 % de
carga, esperando você ter tempo livre.

Enquanto isso, duas respostas caras estão sendo oferecidas a você: comprar um «PC de IA» — uma
segunda máquina que faz *só* inferência — ou alugar, por assinatura, um pedaço do data center de
outra pessoa que cobra por cada token que você digita. Duas contas a mais, para uma capacidade de
que você precisa só de vez em quando.

Isso é o inverso do bom senso: a máquina cara já está aí, embaixo da sua mesa, desligada.

Você já tem a parte cara. Uma GPU moderna é exatamente o hardware que um modelo de linguagem pequeno
quer. Então, em vez de comprar outra caixa, **deixe a que você já tem trabalhar enquanto você não a
usa**:

- Ninguém no teclado? Ela serve uma IA local pela sua rede.
- Você senta para jogar? Ela sai de cena na hora — a GPU é sua, sem discussão.
- Ninguém precisa dela por um tempo? Ela volta a dormir, e o seu medidor de energia para de notar
  que ela existe.

É a mesma ideia de alugar um quarto vago enquanto você trabalha — só que o inquilino é um modelo de
linguagem, nunca deixa migalhas no balcão e te paga em assinaturas economizadas.

## O que ele faz

- Roda um LLM local no seu próprio hardware — via [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) ou
  [llama.cpp](https://github.com/ggml-org/llama.cpp), você escolhe — e fala a **API da OpenAI**:
  o **Hermes Agent** da sua máquina sempre ligada usa como modelo — e qualquer outro cliente onde
  você possa definir uma URL base também.
- Acorda o PC sob demanda com um pacote Wake-on-LAN — no resto do tempo ele fica **desligado**.
- **Sai de cena no instante em que um humano faz login.** Jogar e servir uma IA não dividem uma GPU
  com elegância; esta sabe o seu lugar.
- **Desliga-se sozinho quando fica ocioso.** Se foi acordado para uma requisição e ninguém fez
  login, ele se desliga de novo após um tempo — nada de um daemon esquentando seu escritório às 2 da
  manhã.
- **Nada sai da sua casa.** Sem nuvem, sem conta, sem chave de API, ninguém contando seus tokens.
- Instalar exige `root` uma vez. Usar — escolher modelos, ver o status, desinstalar — não exige
  `root` de forma alguma.

## Um dia na vida

```
08:12  Voce liga o PC e faz login para ler as noticias.   -> a IA continua desligada, a GPU e sua
09:00  Voce sai para trabalhar.                           -> voce desliga ele mesmo; ele so se desliga
                                                             sozinho se ninguem tiver feito login
14:30  Seu mini-PC sempre ligado precisa de uma resposta. -> ele acorda o PC, que carrega o modelo,
                                                             responde e volta a dormir
21:04  Voce chega em casa e faz login para jogar.         -> a IA para na hora; a GPU e sua
22:40  Voce sai da conta e vai para a cama.               -> a IA volta em silencio, sem precisar reiniciar
```

## O quadro geral: reduzir o consumo de base

O número interessante numa casa não é o pico de consumo. É a *base* — os watts que você paga a cada
hora de cada dia, esteja alguém em casa ou não.

As casas modernas vão se enchendo, em silêncio, de máquinas sempre ligadas: um NAS, um host de
homelab, um servidor de automação residencial. Cada vez mais, isso é um pequeno Proxmox que você já
deixa ligado — e muitos deles rodam num **Intel N100 ou similar**, em repouso por volta de dez
watts. Uma luz de vigília com opiniões.

Coloque um agente nessa caixa e ela fica discretamente útil: um comando sobe um **Hermes Agent** em
LXC (helper mantido pela comunidade, abaixo), e você passa a ter um assistente sempre presente, pelo
preço de uma lâmpada.

Essa caixinha não consegue rodar um modelo sério, e não deveria tentar. É aí que o MOOCH entra: o
agente pede o seu modelo local, não obtém resposta, e um pequeno pedaço do MOOCH na máquina sempre
ligada acorda o PC gamer com um pacote mágico. A requisição passa, a resposta volta, e a máquina
grande volta a dormir na mesma hora.

Duas máquinas, cada uma fazendo o que faz bem:

- a pequena nunca dorme e mal consome;
- a grande só acorda para trabalhar.

O resultado é uma casa cujo piso de consumo fica onde você o colocou — e uma GPU de 400 watts que
funciona quando merece, não porque deixá-la ligada era o caminho mais fácil.

```bash
# No seu host Proxmox:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

Esse é o helper da comunidade do [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
um comando, e ele sobe um pequeno LXC **Debian 13** sem privilégios no Proxmox VE com o Hermes Agent
dentro. Ele pertence àquele projeto, não ao MOOCH, e o comando segue a sua branch `main` — veja a
página dele para a versão e os recursos que você vai realmente obter.

Depois aponte o modelo local desse agente para o MOOCH (veja o guia *Local Models* do Hermes Agent).

- Docs do Hermes Agent: <https://hermes-agent.nousresearch.com/docs>
- Script do Proxmox: <https://community-scripts.org/scripts/hermesagent>

## E a parte que ninguém deveria pular: privacidade

Um modelo local não é só uma questão de watts.

Um agente como o Hermes guarda seus arquivos, sua memória, sua agenda, seus acessos, sua casa. Ele
sabe muito sobre você e recebe muita confiança em termos de acesso. Mandar cada um desses
pensamentos para um data center de propriedade de uma das maiores empresas do mundo é, digamos, uma
troca *interessante*.

Rodar o modelo em casa mantém o pensamento em casa. A memória do agente fica no seu disco, as
perguntas nunca saem da sua rede local e não há medidor girando em segundo plano. Seu PC gamer pode
estar fazendo bico — mas está fazendo bico *para você*.

## Início rápido

Precisa de uma máquina Linux com um podman recente e uma GPU compatível. Ele só foi testado no
**Fedora Atomic «Bluefin»** — veja *Requisitos* para a versão honesta dessa afirmação. Numa máquina
nova:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Isso baixa a última **release** — um instantâneo lacrado, não um ramo, então o que você recebe não muda sob os seus pés. Você pode conferir antes de executar: veja *Cadeia de suprimentos* em [SECURITY.md](SECURITY.md).

Ou pegue o caminho longo — leia o código e execute-o a partir do repositório:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Se algo der errado depois, `sudo ./diag.sh` (no repositório) percorre a instalação inteira e diz, em palavras claras, o que encontrou.

O instalador explica cada passo pelo caminho, verifica seu hardware e — no final — imprime um
pequeno **prompt que você pode colar no Hermes Agent que você mesmo hospeda no seu mini-PC sempre
ligado**, para que ele aprenda sozinho a falar com esta máquina. Sem arquivos de configuração para
escrever à mão.

> **A única ressalva honesta.** Esse último passo é feito *pelo próprio agente*, então o agente
> precisa estar no ar e pensando — o que significa que ele ainda precisa de um modelo na nuvem
> nesse momento, porque ainda não existe um local. É o pequeno compromisso do projeto: um modelo na
> nuvem uma vez, para apresentar o modelo local. Foi testado com o **DeepSeek Flash**; ChatGPT,
> Gemini ou Claude devem funcionar igualmente bem. Quando o MOOCH estiver rodando, mude o agente para
> ele e ele fica no seu hardware.

Depois adicione um modelo à sua biblioteca, **no PC gamer** — qualquer um, sem root e sem editar nada:

```bash
mooch pull inkling-2-mini/SQ-10        # executar NO PC gamer
```

Esse é todo o ritual.

## Como funciona (versão curta)

```
   seu mini-PC (Hermes Agent)  ──pacote magico──▶  o PC gamer acorda
                              ──HTTP───────────▶  uma IA local responde
                              ──silencio───────▶  …e volta a dormir
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Dois contêineres pequenos rodam sob uma conta dedicada, sem privilégios. A IA vive numa caixa sem
acesso à sua pasta pessoal nem ao seu sistema; um pequeno controlador vigia o seu login e desliga a
IA no momento em que você entra. O corte usa um simples arquivo, não um socket — a menor superfície
possível.

**Falando com ele.** A API é a da OpenAI — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, com streaming — mais a `POST /v1/messages` da Anthropic. Qualquer cliente onde
você possa definir uma URL base vai funcionar; o nome do modelo é você quem escolhe, e a chave é a
que você configurou (ou qualquer coisa, se você não definiu nenhuma). Ele *não* é um substituto
completo da OpenAI: sem embeddings, sem geração de imagens, sem áudio. E o endereço do cliente
precisa estar na allowlist, como todo o resto.

Se quiser os detalhes, estão todos neste repositório: o modelo de segurança
([SECURITY.md](SECURITY.md)), as notas de compatibilidade ([docs/COMPAT.md](docs/COMPAT.md)), o
raciocínio de design ([PUBLISHING.md](PUBLISHING.md)) e o próprio instalador, que explica cada passo.

## Adicionar modelos

Pegue o que o seu hardware e a sua curiosidade aguentarem:

```bash
mooch pull qwen/IQ3_XXS        # baixar e trocar
mooch pull inkling-2-mini/SQ-15
mooch current                  # o que está carregado
mooch ls                       # o que está no disco, com tamanhos
mooch rm inkling-2-mini-SQ-15  # apagar (pede confirmação)
```

Execute-os no PC gamer: é a máquina que guarda os modelos. Eles baixam no primeiro início e a troca passa a valer sem reiniciar. Listar e apagar também não exigem `root`.

## Motores

O modelo roda num contêiner, e o MOOCH não se importa com qual motor há dentro dele. Três vêm
incluídos:

| Motor | O que é | Imagem |
|---|---|---|
| **strata** | os próprios packs do Strata — o caminho testado | pré-compilada, fixada |
| **polystrata** | o fork do Strata com o seu próprio motor (GGUF, mais modelos) | compilada na sua máquina a partir de uma ref fixada |
| **llamacpp** | o servidor do llama.cpp, qualquer GGUF do Hugging Face | pré-compilada, fixada por digest |

Um motor é um **arquivo**: `engines/<name>.conf`. Ele diz de onde vem a imagem e como iniciá-la —
nada sobre motores está codificado no MOOCH, então adicionar um (Ollama, digamos) é largar um
arquivo.

Escolha o que a sessão sempre ligada roda no momento da instalação, e veja ou mude a preferência
depois:

```bash
sudo ./install.sh --engine polystrata     # default: strata
mooch engines                             # what is installed, and what each one is
mooch set engine llamacpp                 # the preference (apply it with: mooch restart)
```

E compare-os **na sua própria sessão**, na GPU, sem root — um após o outro, com o ajuste que você
quiser:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Cada motor guarda os seus modelos num **único volume compartilhado** (`/var/lib/mooch/data`), então
há um só `mooch ls` e um só `mooch rm`. Motores que leem **GGUF** também compartilham uma pasta
(`/var/lib/mooch/data/gguf`): um `.gguf` colocado ali fica visível para todos eles.

## Experimentar um modelo na sua própria sessão

`mooch try` roda o *motor ativo* na sua própria sessão (o Strata por padrão — veja a seção
*Motores*), no mesmo armazenamento de modelos e com os mesmos ajustes — para você avaliar um modelo,
ou afiná-lo, enquanto está no teclado, e a sessão do LLM passa então a servir exatamente aquilo com
que você ficou:

```bash
mooch try inkling-2-mini/SQ-10   # inicie na sua sessão (GPU); imprime o endpoint e a chave
mooch try --stop                 # pare
```

É um contêiner rootless comum, rodado como um pequeno **serviço de usuário do systemd vinculado à sua
sessão gráfica**: o endpoint é `http://127.0.0.1:8090/v1` (compatível com a OpenAI) e ele é **parado
automaticamente quando você sai**, devolvendo a GPU direto para a sessão do LLM — que retoma sozinha,
sem reiniciar. Ele segura a GPU enquanto roda, então não o rode ao lado da sessão do LLM (que, de
qualquer forma, fica pausada enquanto você está logado). A primeira execução baixa a imagem do Strata
para o seu próprio armazenamento (~1,3 GB) e baixa o modelo, se ele ainda não estiver na biblioteca.

> **Um ajuste único.** O `mooch try` alcança o armazenamento compartilhado pelo grupo `mooch`, e esse
> grupo precisa estar presente na sua *sessão do systemd* — o que só acontece depois de um novo login
> completo. Então, uma vez após instalar: saia e entre de novo (ou reinicie). Um simples `newgrp` não
> basta para o serviço. Se o grupo estiver faltando, o `mooch try` avisa com clareza, em vez de falhar
> em silêncio.

## Ajustes (sem root, sem reiniciar)

Dois botões importam no dia a dia, e ambos ficam num arquivo simples que você pode mudar sem `sudo`
— a alteração é aplicada em segundos:

```bash
mooch config                 # mostrar os ajustes atuais
mooch set idle 300           # desligar apos 5 minutos ocioso (padrao: 60)
mooch set idle 0             # nunca desligar automaticamente
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # está no ar, e o que o agente remoto pode pedir
mooch logs                   # acompanhar o log do LLM + controlador
```

O instalador pergunta esse tempo durante a instalação; mude depois a qualquer momento com
`mooch set idle <segundos>`.

## Requisitos

- Linux com **podman ≥ 4.4** (rootless) — o instalador diz, em palavras claras, o que falta e
  exatamente como resolver.
- Uma GPU que o modelo local consiga usar (o instalador escolhe a variante de motor certa para você).

> **Aviso honesto.** Isto foi construído e testado no **Fedora Atomic «Bluefin»** — um sistema
> imutável baseado em bootc, com GNOME. Ele *foi projetado* para funcionar em outras distribuições
> (rolling, LTS, imutáveis) porque mantém tudo em contêineres e fora de `/usr`, mas isso não está
> comprovado. Se você testar em outro lugar, uma nota sobre como foi seria realmente útil.

## Desinstalar

Nada aqui foi feito para te prender:

```bash
mooch uninstall
```

Tudo o que o instalador criou é removido — a conta, as imagens, os modelos, o diretório
compartilhado e os dois arquivos de sistema. `KEEP_DATA=1 sudo ./uninstall.sh` mantém o modelo baixado
caso você pense em voltar.

## A segurança em um suspiro

Só a sua rede local alcança, e apenas a partir dos endereços que você autorizar. A IA roda isolada:
sem barramento do sistema, sem pasta pessoal, sistema de arquivos somente leitura. Uma regra de
polkit e um helper são todos os privilégios envolvidos. Os detalhes — e como verificar a assinatura
de uma release — estão em [SECURITY.md](SECURITY.md).

## Contribuir

Ideias, relatos de bugs e notas do tipo «funcionou na minha distro» são bem-vindos — abra uma issue
e diga olá. Se você está aqui porque também sentiu um pouco de culpa vendo uma boa GPU parada, você
está entre amigos.

## Licença

MIT — veja [LICENSE](LICENSE). Pegue, rode, mude, distribua. Só não nos culpe se a sua conta de luz
desenvolver personalidade.
