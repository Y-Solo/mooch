<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · **Français** · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Ton PC gamer, qui fait discrètement serveur d'IA local.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Pourquoi ce projet existe

Un PC gamer est un petit miracle d'ingénierie. Il passe aussi la majeure partie de sa vie à 3 %
de charge, à attendre que tu aies enfin du temps libre.

Pendant ce temps, on te propose deux réponses coûteuses : acheter un « PC IA » — une seconde machine
qui ne fait *que* de l'inférence — ou louer par abonnement une tranche du centre de données de
quelqu'un d'autre, facturée au token. Deux factures de plus, pour une capacité dont tu n'as besoin
que de temps en temps.

C'est l'inverse du bon sens : la machine chère est déjà là, sous ton bureau, éteinte.

Tu possèdes déjà la partie chère. Un GPU moderne est exactement le matériel qu'un petit modèle de
langue réclame. Alors plutôt que d'acheter une nouvelle boîte, **laisse celle que tu as
travailler pendant que tu ne l'utilises pas** :

- Personne au clavier ? Elle sert une IA locale sur ton réseau.
- Tu t'assois pour jouer ? Elle s'efface aussitôt — le GPU est à toi, sans discuter.
- Personne n'en a besoin un moment ? Elle se rendort, et ton compteur électrique cesse de
  remarquer qu'elle existe.

C'est l'idée de louer une chambre d'amis pendant que tu es au travail — sauf que le locataire est
un modèle de langue, qu'il ne laisse jamais de miettes sur le plan de travail, et qu'il te paie en
abonnements économisés.

## Ce qu'il fait

- Fait tourner un LLM local sur ton propre matériel — via
  [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) ou
  [llama.cpp](https://github.com/ggml-org/llama.cpp), au choix — et parle l'**API OpenAI**, pour que le
  **Hermes Agent** de ta machine toujours allumée s'en serve comme modèle — et n'importe quel autre
  client où tu peux régler une URL de base aussi.
- Réveille le PC à la demande par un paquet Wake-on-LAN — le reste du temps, il reste **éteint**.
- **S'efface dès qu'un humain se connecte.** Jouer et servir une IA ne se partagent pas un GPU
  avec élégance ; celui-ci connaît sa place.
- **S'éteint tout seul quand il ne sert à rien.** S'il a été réveillé pour une requête et que
  personne ne s'est connecté, il se remet en veille au bout d'un délai — aucun démon qui te chauffe
  le bureau à 2 h du matin.
- **Rien ne sort de chez toi.** Pas de cloud, pas de compte, pas de clé API, personne qui compte
  tes tokens.
- L'installation demande `root` une fois. L'usage — choisir un modèle, voir l'état, désinstaller —
  ne demande **aucun** `root`.

## Une journée dans la vie

```
08:12  Tu allumes le PC et te connectes pour lire les nouvelles.  -> l'IA reste éteinte, le GPU est à toi
09:00  Tu pars travailler.                                        -> tu l'éteins toi-même : il ne s'éteint
                                                                     seul que si personne ne s'est connecté
14:30  Ton mini-PC toujours allumé a besoin d'une réponse.        -> il réveille le PC, qui charge le
                                                                     modèle, répond, puis se rendort
21:04  Tu rentres et te connectes pour jouer.                     -> l'IA s'arrête net ; le GPU est à toi
22:40  Tu te déconnectes et tu vas te coucher.                    -> l'IA revient en silence, sans redémarrage
```

## La vue d'ensemble : réduire le talon

Le chiffre intéressant dans une maison, ce n'est pas la pointe de consommation. C'est le *talon* —
les watts que tu paies à chaque heure de chaque jour, que quelqu'un soit là ou pas.

Les maisons modernes se remplissent discrètement de machines toujours allumées : un NAS, un hôte
homelab, un serveur de domotique. De plus en plus, c'est un petit Proxmox que tu laisses déjà
tourner — et beaucoup d'entre eux tournent sur un **Intel N100 ou équivalent**, à une dizaine de
watts au repos. Une veilleuse avec des opinions.

Mets un agent sur cette boîte et elle devient discrètement utile : une commande y monte un
**Hermes Agent** en LXC (helper communautaire ci-dessous), et tu as un assistant toujours présent,
pour le prix d'une ampoule.

Cette petite boîte ne peut pas faire tourner un vrai modèle, et elle ne devrait pas essayer. C'est
là que MOOCH joue son rôle : l'agent demande son modèle local, n'obtient pas de réponse, et un
petit morceau de MOOCH sur la machine toujours allumée réveille le PC gamer par un paquet magique.
La requête passe, la réponse revient, et la grosse machine se rendort aussitôt.

Deux machines, chacune à son métier :

- la petite ne dort jamais, et sirote à peine ;
- la grosse ne se réveille que pour travailler.

Résultat : une maison dont le plancher de consommation reste où tu l'as fixé — et un GPU de
400 watts qui tourne quand il gagne sa vie, pas parce que le laisser allumé était la solution de
facilité.

```bash
# Sur ton hôte Proxmox :
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

C'est le helper communautaire de [community-scripts.org](https://community-scripts.org/scripts/hermesagent) :
une commande, et il monte un petit LXC **Debian 13** non privilégié sur Proxmox VE, avec Hermes Agent
dedans. Il appartient à ce projet-là, pas à MOOCH, et la commande suit sa branche `main` — va voir sa
page pour la version et les ressources que tu obtiendras réellement.

Puis pointe le modèle local de cet agent vers MOOCH (voir le guide *Local Models* de Hermes Agent).

- Docs Hermes Agent : <https://hermes-agent.nousresearch.com/docs>
- Script Proxmox : <https://community-scripts.org/scripts/hermesagent>

## Et la partie que personne ne devrait sauter : la confidentialité

Un modèle local, ce n'est pas qu'une histoire de watts.

Un agent comme Hermes détient tes fichiers, ta mémoire, ton agenda, tes identifiants, ta maison. Il
sait énormément de choses sur toi, et on lui confie énormément d'accès. Envoyer chacune de ces
pensées vers un centre de données appartenant à l'une des plus grandes entreprises du monde, c'est,
disons, un *drôle* de compromis.

Faire tourner le modèle à la maison garde la réflexion à la maison. La mémoire de l'agent reste sur
ton disque, les questions ne quittent jamais ton réseau local, et aucun compteur ne tourne en
arrière-plan. Ton PC gamer travaille peut-être au noir — mais il travaille *pour toi*.

## Démarrage rapide

Il faut une machine Linux avec un podman récent et un GPU compatible. Il n'a été testé que sur
**Fedora Atomic « Bluefin »** — voir *Prérequis* pour la version honnête de cette affirmation. Sur
une machine vierge :

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Ça télécharge la dernière **release** — un instantané scellé, pas une branche : ce que tu obtiens ne peut pas changer sous tes pieds. Tu peux le vérifier avant de l'exécuter : voir *Chaîne d'approvisionnement* dans [SECURITY.md](SECURITY.md).

Ou prends le chemin long — lis le code, puis exécute-le depuis le dépôt :

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Si quelque chose cloche ensuite, `sudo ./diag.sh` (dans le dépôt) parcourt toute l'installation et dit, en clair, ce qu'il a trouvé.

L'installeur explique chaque étape en chemin, vérifie ton matériel, et — à la fin — affiche un
petit **prompt à coller dans le Hermes Agent que tu auto-héberges sur ton mini-PC toujours
allumé**, pour qu'il apprenne tout seul à parler à cette machine. Aucun fichier de configuration à
écrire à la main.

> **Le seul vrai compromis.** Cette dernière étape, c'est l'agent lui-même qui l'exécute : il doit
> donc être opérationnel et « pensant » à ce moment-là, ce qui suppose encore un modèle dans le
> cloud — il n'y a pas encore de modèle local vers qui basculer. C'est le petit compromis du
> système : un modèle cloud une fois, pour présenter le modèle local. Testé avec **DeepSeek Flash** ;
> ChatGPT, Gemini ou Claude devraient fonctionner tout aussi bien. Une fois MOOCH en place, tu
> bascules l'agent dessus et il reste sur ton matériel.

Ensuite, ajoute un modèle à ta bibliothèque, **sur le PC gamer** — n'importe lequel, sans root et sans rien éditer :

```bash
mooch pull inkling-2-mini/SQ-10        # à exécuter SUR le PC gamer
```

Tout le rituel tient là.

## Comment ça marche (version courte)

```
   ton mini-PC (Hermes Agent)  ──paquet magique──▶  le PC gamer se réveille
                               ──HTTP───────────▶  une IA locale répond
                               ──silence────────▶  …et il se rendort
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Deux petits conteneurs tournent sous un compte dédié, sans privilèges. L'IA vit dans une boîte sans
accès à ton home ni à ton système ; un petit contrôleur surveille ta connexion et coupe l'IA à
l'instant où tu te connectes. La coupure passe par un simple fichier, pas par un socket — la plus
petite surface possible.

**Comment on lui parle.** L'API, c'est celle d'OpenAI — `POST /v1/chat/completions`,
`POST /v1/responses`, `GET /v1/models`, streaming compris — plus `POST /v1/messages` d'Anthropic.
N'importe quel client où tu peux régler une URL de base fonctionnera : le nom du modèle est libre,
et la clé est celle que tu as configurée (ou n'importe quoi, si tu n'en as pas mis). En revanche, ce
n'est *pas* un remplacement complet d'OpenAI : pas d'embeddings, pas de génération d'images, pas
d'audio. Et l'adresse du client doit être dans l'allowlist, comme tout le reste.

Si tu veux les détails, tout est dans ce dépôt : le modèle de sécurité
([SECURITY.md](SECURITY.md)), les notes de compatibilité ([docs/COMPAT.md](docs/COMPAT.md)), le
raisonnement de conception ([PUBLISHING.md](PUBLISHING.md)) et l'installeur lui-même, qui explique
chaque étape.

## Ajouter un modèle

Prends ce que ton matériel et ta curiosité peuvent porter :

```bash
mooch pull qwen/IQ3_XXS        # télécharger et basculer
mooch pull inkling-2-mini/SQ-15
mooch current                  # ce qui est chargé
mooch ls                       # ce qui est stocké sur le disque, avec les tailles
mooch rm inkling-2-mini-SQ-15  # supprimer (demande confirmation)
```

À lancer sur le PC gamer : c'est lui qui garde les modèles. Ils se téléchargent au premier démarrage, et le changement prend effet sans redémarrage. Lister et supprimer ne demandent pas de `root` non plus.

## Les moteurs

Le modèle tourne dans un conteneur, et MOOCH se moque de savoir quel moteur est dedans. Trois sont fournis :

| Moteur | Ce que c'est | Image |
|---|---|---|
| **strata** | les packs de Strata — le chemin testé | préconstruite, épinglée |
| **polystrata** | le fork de Strata avec son propre moteur (GGUF, plus de modèles) | construite chez toi depuis un ref épinglé |
| **llamacpp** | le serveur de llama.cpp, n'importe quel GGUF de Hugging Face | préconstruite, épinglée par digest |

Un moteur est un **fichier** : `engines/<nom>.conf`. Il dit d'où vient l'image et comment le lancer —
rien des moteurs n'est codé dans MOOCH, donc en ajouter un (Ollama, tiens) revient à déposer un fichier.

Choisis celui que la session permanente lance à l'installation, et vois ou change la préférence ensuite :

```bash
sudo ./install.sh --engine polystrata     # défaut : strata
mooch engines                             # ce qui est installé, et ce que c'est
mooch set engine llamacpp                 # la préférence (à appliquer avec : mooch restart)
```

Et compare-les **dans ta propre session**, sur le GPU, sans root — l'un après l'autre, avec le réglage
que tu veux :

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Chaque moteur range ses modèles dans **un volume partagé** (`/var/lib/mooch/data`) : un seul `mooch ls`
et un seul `mooch rm`. Les moteurs qui lisent du **GGUF** partagent en plus un dossier
(`/var/lib/mooch/data/gguf`) : un `.gguf` posé là est visible de tous.

### Quand un téléchargement rame

Une seule connexion vers un CDN lointain est souvent plafonnée — parfois brutalement. Mesuré ici sur
une route abîmée : **34 Ko/s sur un flux, 57 Mo/s sur six**, même fichier, même minute. `mooch fetch`
télécharge un `.gguf` **en parallèle** dans le dossier partagé, et le moteur charge ensuite un fichier
local — plus aucun réseau au chargement :

```bash
mooch fetch Qwen/Qwen2.5-0.5B-Instruct-GGUF:Q8_0     # 6 connexions par défaut
mooch fetch ggml-org/models:stories15M --parts 12    # en demander plus
mooch try --engine llamacpp file:qwen2.5-0.5b-instruct-q8_0.gguf
```

La taille est vérifiée avant de garder le fichier, et une seule copie sert tous les moteurs GGUF.

## Essayer un modèle dans ta propre session

`mooch try` lance le moteur actif (Strata par défaut — voir *Les moteurs*) dans ta session, sur le même store et avec les mêmes réglages :
tu peux donc tester un modèle (ou un réglage) en étant devant l'écran, et la session LLM servira
ensuite exactement ce que tu as retenu :

```bash
mooch try inkling-2-mini/SQ-10   # lancer dans ta session (GPU) ; affiche l'endpoint et la clé
mooch try --stop                 # arrêter
```

C'est un simple conteneur rootless, lancé comme un petit **service systemd lié à ta session
graphique** : l'endpoint est `http://127.0.0.1:8090/v1` (compatible OpenAI) et il est **arrêté
automatiquement à ta déconnexion**, rendant aussitôt le GPU à la session LLM — qui reprend d'elle-même,
sans redémarrage. Il occupe le GPU tant qu'il tourne : ne le fais pas tourner en même temps que la
session LLM (qui, de toute façon, est en pause quand tu es connecté). Au premier lancement tu tires
l'image Strata dans ton propre stockage (~1,3 Go), et le modèle est téléchargé s'il n'est pas déjà là.

> **À finir une seule fois.** `mooch try` atteint le store partagé via le groupe `mooch`, et ce
> groupe doit être présent dans ta *session systemd* — ce qui n'arrive qu'après une reconnexion
> complète. Donc, une fois après l'installation : déconnecte-toi et reconnecte-toi (ou redémarre).
> Un simple `newgrp` ne suffit pas pour le service. Si le groupe manque, `mooch try` le dit
> clairement au lieu d'échouer en silence.

## Réglages (sans root, sans redémarrage)

Deux leviers comptent au quotidien, et les deux vivent dans un simple fichier que tu peux modifier
sans `sudo` — la modification est prise en compte en quelques secondes :

```bash
mooch config                 # afficher les réglages actuels
mooch set idle 300           # éteindre après 5 min d'inactivité (défaut : 60)
mooch set idle 0             # ne jamais éteindre automatiquement
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # est-ce que ça tourne, et ce que l'agent distant peut demander
mooch logs                   # suivre le journal du LLM + du contrôleur
```

L'installeur demande ce délai pendant l'installation ; modifie-le ensuite à tout moment avec
`mooch set idle <secondes>`.

## Prérequis

- Linux avec **podman ≥ 4.4** (rootless) — l'installeur te dit, en clair, ce qui manque et
  exactement comment le corriger.
- Un GPU que le modèle local peut utiliser (l'installeur choisit la bonne variante de moteur pour
  toi).

> **Avertissement honnête.** Ce projet a été construit et testé sur **Fedora Atomic « Bluefin »** —
> un système immuable à base de bootc, sous GNOME. Il est *conçu* pour fonctionner sur d'autres
> distributions (rolling, LTS, immuables) parce qu'il garde tout dans des conteneurs et hors de
> `/usr`, mais ce n'est pas prouvé. Si tu l'essaies ailleurs, un mot sur ce que ça a donné serait
> vraiment utile.

## Désinstaller

Rien ici n'est conçu pour te piéger :

```bash
mooch uninstall
```

Tout ce que l'installeur a créé est retiré — le compte, les images, les modèles, le dossier partagé
et les deux fichiers système. Si tu penses revenir, l'installeur du dépôt
(`KEEP_DATA=1 sudo ./uninstall.sh`) sauvegarde d'abord ton modèle téléchargé.

## La sécurité en une respiration

Seul ton réseau local peut l'atteindre, et seulement depuis les adresses que tu autorises. L'IA
tourne isolée : pas de bus système, pas de home, système de fichiers en lecture seule. Une règle
polkit et un helper, voilà tous les privilèges impliqués. Les détails — et comment vérifier une
signature de release — sont dans [SECURITY.md](SECURITY.md).

## Contribuer

Idées, rapports de bug et notes « ça marche sur ma distro » sont les bienvenus — ouvre une issue et
dis bonjour. Si tu es là parce que toi aussi tu as eu un pincement en regardant un bon GPU ne rien
faire, tu es parmi les tiens.

## Licence

MIT — voir [LICENSE](LICENSE). Prends, exécute, modifie, distribue. Ne nous reproche juste pas à ta
facture d'électricité de développer une personnalité.
