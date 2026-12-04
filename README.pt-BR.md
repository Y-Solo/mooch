<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Deutsch](README.de.md) · **Português (BR)** · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Seu PC gamer, discretamente fazendo as vezes de servidor de IA local.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Por que isto existe

Um PC gamer é um pequeno milagre da engenharia. Ele também passa a maior parte da vida a 3 % de
carga, esperando você ter tempo livre.

Enquanto isso, estão te vendendo um «PC de IA» — uma segunda máquina cara que faz *só* inferência —
ou uma assinatura mensal que aluga um pedaço do data center de outra pessoa e, em silêncio, conta
cada token que você digita. Os dois custam dinheiro. O segundo ainda custa energia duas vezes: uma
para manter seu gabinete de jogos ligado sem fazer nada e outra para manter a máquina que você
comprou porque a primeira não fazia nada.

Isso estava de cabeça para baixo.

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

- Roda um LLM local no seu próprio hardware (via [Strata](https://github.com/Niko1221/Strata)),
  acessível por qualquer cliente compatível com OpenAI na sua rede local.
- Acorda o PC sob demanda com um pacote Wake-on-LAN — no resto do tempo ele fica **desligado**.
- **Sai de cena no instante em que um humano faz login.** Jogar e servir uma IA não dividem uma GPU
  com elegância; esta sabe o seu lugar.
- **Desliga-se sozinho quando fica ocioso.** Nada de um daemon esquentando seu escritório às 2 da
  manhã.
- **Nada sai da sua casa.** Sem nuvem, sem conta, sem chave de API, ninguém contando seus tokens.
- Instalar exige `root` uma vez. Usar — escolher modelos, ver o status, desinstalar — não exige
  `root` de forma alguma.

## Um dia na vida

```
08:12  Voce liga o PC e faz login para ler as noticias.  -> a IA continua desligada, a GPU e sua
09:00  Voce sai para trabalhar.                          -> o PC se desliga sozinho
14:30  Sua outra maquina precisa de uma resposta.        -> ela envia um pacote magico; o PC acorda,
                                                            carrega o modelo, responde e volta a
                                                            dormir
21:04  Voce chega em casa e faz login para jogar.        -> a IA sai de cena no meio da frase
21:05  Seu jogo domina a GPU inteira.                    -> como deve ser
23:40  Voce desliga por hoje.                            -> tudo ja esta dormindo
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
pequeno agente sempre ligado **acorda o PC gamer só quando um modelo de verdade é necessário**,
obtém a resposta e a máquina grande volta a dormir na mesma hora.

Duas máquinas, cada uma fazendo o que faz bem:

- a pequena nunca dorme e mal consome;
- a grande só acorda para trabalhar.

O resultado é uma casa cujo piso de consumo fica onde você o colocou — e uma GPU de 400 watts que
funciona quando merece, não porque deixá-la ligada era o caminho mais fácil.

```bash
# No seu host Proxmox — um comando, helper mantido pela comunidade:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Precisa de uma máquina Linux com um podman recente e uma GPU compatível (veja *Requisitos*). Numa
máquina nova:

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Ou, se preferir ler antes de executar (por favor faça isso):

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

O instalador explica cada passo pelo caminho, verifica seu hardware e — no final — imprime um
pequeno **prompt que você pode colar no Hermes Agent que você mesmo hospeda no seu mini-PC sempre
ligado**, para que ele aprenda sozinho a falar com esta máquina. Sem arquivos de configuração para
escrever à mão.

Depois escolha um modelo. Qualquer um. Sem root, sem editar nada, sem lista de opções «aprovadas»:

```bash
mooch pull inkling-2-mini/SQ-10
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

Se quiser os detalhes, estão todos neste repositório: a arquitetura, o contrato da API, o modelo de
segurança e o raciocínio por trás de cada decisão.

## Escolher modelos

Não há, de propósito, **nenhum catálogo a manter e nenhum modelo incluído**. Pegue o que seu
hardware e sua curiosidade aguentarem:

```bash
mooch pull qwen/IQ3_XXS          # baixar e trocar
mooch pull inkling-2-mini/SQ-15
mooch current                    # o que está carregado
mooch ls                         # o que você já baixou
```

Os modelos são baixados no primeiro start. A troca tem efeito sem reiniciar e sem root.

## Ajustes (sem root, sem reiniciar)

Dois botões importam no dia a dia, e ambos ficam num arquivo simples que você pode mudar sem `sudo`
— a alteração é aplicada em segundos:

```bash
mooch config                 # mostrar os ajustes atuais
mooch set idle 300           # desligar apos 5 minutos ocioso (padrao: 60)
mooch set idle 0             # nunca desligar automaticamente
mooch set clients 192.168.1.20,127.0.0.1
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
sudo ./uninstall.sh         # ou, depois de instalado:  mooch uninstall
```

Tudo o que o instalador criou é removido — a conta, as imagens, os modelos, o diretório
compartilhado e a única regra de sistema. `KEEP_DATA=1 sudo ./uninstall.sh` mantém o modelo baixado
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

---

*Tradução em português (Brasil) de [README.md](README.md). O restante da documentação
(`SECURITY.md`, `docs/`) está em inglês.*
