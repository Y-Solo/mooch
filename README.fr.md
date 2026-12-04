<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · **Français** · [Español](README.es.md) · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Ton PC gamer, qui fait discrètement serveur d'IA local.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Pourquoi ce projet existe

Un PC gamer est un petit miracle d'ingénierie. Il passe aussi la majeure partie de sa vie à 3 %
de charge, à attendre que tu aies enfin du temps libre.

Pendant ce temps, on te vend un « PC IA » — une seconde machine coûteuse qui ne fait *que* de
l'inférence — ou un abonnement mensuel qui te loue une tranche du centre de données de quelqu'un
d'autre et compte discrètement chaque token que tu tapes. Les deux coûtent de l'argent. Le second
coûte même l'électricité deux fois : une fois pour faire tourner ta tour de jeu à l'arrêt, et une
fois pour faire tourner la machine que tu as achetée parce que la première ne faisait rien.

Ça, c'était à l'envers.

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

- Fait tourner un LLM local sur ton propre matériel (via
  [Strata](https://github.com/Niko1221/Strata)), joignable par n'importe quel client compatible
  OpenAI sur ton réseau local.
- Réveille le PC à la demande par un paquet Wake-on-LAN — le reste du temps, il reste **éteint**.
- **S'efface dès qu'un humain se connecte.** Jouer et servir une IA ne se partagent pas un GPU
  avec élégance ; celui-ci connaît sa place.
- **S'éteint tout seul quand il ne sert à rien.** Aucun démon qui te chauffe le bureau à 2 h du
  matin.
- **Rien ne sort de chez toi.** Pas de cloud, pas de compte, pas de clé API, personne qui compte
  tes tokens.
- L'installation demande `root` une fois. L'usage — choisir un modèle, voir l'état, désinstaller —
  ne demande **aucun** `root`.

## Une journée dans la vie

```
08:12  Tu allumes le PC et te connectes pour lire les nouvelles.  -> l'IA reste éteinte, le GPU est à toi
09:00  Tu pars travailler.                                        -> le PC s'éteint tout seul
14:30  Ton autre machine a besoin d'une réponse.                  -> elle envoie un paquet magique ; le PC
                                                                     se réveille, charge le modèle, répond,
                                                                     puis se rendort
21:04  Tu rentres et te connectes pour jouer.                     -> l'IA s'efface en pleine phrase
21:05  Ton jeu occupe tout le GPU.                                -> comme il se doit
23:40  Tu éteins pour la journée.                                 -> tout dort déjà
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
là que MOOCH joue son rôle : le petit agent toujours allumé **réveille le PC gamer seulement quand
un vrai modèle est nécessaire**, obtient sa réponse, et la grosse machine se rendort aussitôt.

Deux machines, chacune à son métier :

- la petite ne dort jamais, et sirote à peine ;
- la grosse ne se réveille que pour travailler.

Résultat : une maison dont le plancher de consommation reste où tu l'as fixé — et un GPU de
400 watts qui tourne quand il gagne sa vie, pas parce que le laisser allumé était la solution de
facilité.

```bash
# Sur ton hôte Proxmox — une commande, helper maintenu par la communauté :
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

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

Il faut une machine Linux avec un podman récent et un GPU compatible (voir *Prérequis*). Sur une
machine vierge :

```bash
curl -fsSL https://raw.githubusercontent.com/Y-Solo/mooch/main/install.sh | sudo bash
```

Ou, si tu préfères lire avant d'exécuter (c'est conseillé) :

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

L'installeur explique chaque étape en chemin, vérifie ton matériel, et — à la fin — affiche un
petit **prompt à coller dans le Hermes Agent que tu auto-héberges sur ton mini-PC toujours
allumé**, pour qu'il apprenne tout seul à parler à cette machine. Aucun fichier de configuration à
écrire à la main.

Ensuite, choisis un modèle. N'importe lequel. Sans root, sans édition, sans liste de choix
« approuvés » :

```bash
mooch pull inkling-2-mini/SQ-10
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

Si tu veux les détails, tout est dans ce dépôt : l'architecture, le contrat d'API, le modèle de
sécurité et le raisonnement derrière chaque décision.

## Choisir un modèle

Il n'y a volontairement **aucun catalogue à maintenir et aucun modèle livré**. Prends ce que ton
matériel et ta curiosité peuvent porter :

```bash
mooch pull qwen/IQ3_XXS          # télécharger et basculer
mooch pull inkling-2-mini/SQ-15
mooch current                    # ce qui est chargé
mooch ls                         # ce que tu as tiré
```

Les modèles se téléchargent au premier démarrage. Le changement prend effet sans redémarrage et
sans root.

## Réglages (sans root, sans redémarrage)

Deux leviers comptent au quotidien, et les deux vivent dans un simple fichier que tu peux modifier
sans `sudo` — la modification est prise en compte en quelques secondes :

```bash
mooch config                 # afficher les réglages actuels
mooch set idle 300           # éteindre après 5 min d'inactivité (défaut : 60)
mooch set idle 0             # ne jamais éteindre automatiquement
mooch set clients 192.168.1.20,127.0.0.1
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
sudo ./uninstall.sh         # ou, une fois installé :  mooch uninstall
```

Tout ce que l'installeur a créé est retiré — le compte, les images, les modèles, le dossier partagé
et l'unique règle système. `KEEP_DATA=1 sudo ./uninstall.sh` conserve ton modèle téléchargé si tu
penses revenir.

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

---

*Traduction française de [README.md](README.md). Le reste de la documentation (`SECURITY.md`,
`docs/`) est en anglais — dis-moi si tu veux une version française.*
