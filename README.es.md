<p align="center"><img src="docs/assets/logo.svg" alt="MOOCH — Model On Otherwise-Chill Hardware" width="460"></p>

> 🌐 [English](README.md) · [Français](README.fr.md) · **Español** · [Deutsch](README.de.md) · [Português (BR)](README.pt-BR.md) · [Italiano](README.it.md) · [Nederlands](README.nl.md) · [Polski](README.pl.md)

# MOOCH

> Tu PC gaming, haciendo discretamente de servidor de IA local.

<p align="center"><img src="docs/assets/hero.svg" alt="An always-on mini-PC wakes a sleeping gaming PC on demand" width="100%"></p>

---

## Por qué existe esto

Un PC gaming es un pequeño milagro de la ingeniería. También pasa la mayor parte de su vida al 3 %
de carga, esperando a que por fin tengas tiempo libre.

Mientras tanto, te ofrecen dos respuestas caras: comprar un «PC de IA» — una segunda máquina que
hace *solo* inferencia — o alquilar por suscripción una porción del centro de datos de otro que
cuenta cada token que escribes. Dos facturas extra, para una capacidad que solo necesitas de vez en
cuando.

Es al revés. La máquina cara ya está bajo tu escritorio, apagada.

Ya tienes la parte cara. Una GPU moderna es exactamente el hardware que quiere un modelo de
lenguaje pequeño. Así que, en lugar de comprar otra caja, **deja que la que ya tienes trabaje
mientras tú no la usas**:

- ¿Nadie en el teclado? Sirve una IA local por tu red.
- ¿Te sientas a jugar? Se aparta al instante — la GPU es tuya, sin discutir.
- ¿Nadie la necesita un rato? Se vuelve a dormir, y tu contador eléctrico deja de notar que existe.

Es la misma idea que alquilar una habitación libre mientras trabajas, salvo que el inquilino es un
modelo de lenguaje, nunca deja migas en la encimera y te paga en suscripciones ahorradas.

## Qué hace

- Ejecuta un LLM local en tu propio hardware — vía [Strata](https://github.com/Niko1221/Strata),
  [PolyStrata](https://github.com/simplexai-labs/PolyStrata) o
  [llama.cpp](https://github.com/ggml-org/llama.cpp), tú eliges — y habla la **API de OpenAI**, así
  que el **Hermes Agent** de tu máquina siempre encendida puede usarlo como su modelo — y también
  cualquier otro cliente donde puedas ajustar una URL base.
- Despierta el PC a demanda con un paquete Wake-on-LAN — el resto del tiempo permanece **apagado**.
- **Se aparta en el instante en que un humano inicia sesión.** Jugar y servir una IA no comparten
  una GPU con elegancia; esta sabe cuál es su sitio.
- **Se apaga solo cuando está inactivo.** Si se despertó para una petición y nadie inició sesión,
  se vuelve a apagar tras un tiempo — ningún demonio calentando tu despacho a las 2 de la mañana.
- **Nada sale de tu casa.** Sin nube, sin cuenta, sin clave de API, nadie contando tus tokens.
- Instalar requiere `root` una vez. Usarlo — elegir modelos, ver el estado, desinstalar — no
  requiere `root` en absoluto.

## Un día en la vida

```
08:12  Enciendes el PC y entras para leer las noticias.  -> la IA sigue apagada, la GPU es tuya
09:00  Te vas a trabajar.                                -> lo apagas tú; solo se apaga solo si nadie ha
                                                            iniciado sesión
14:30  Tu mini-PC siempre encendido necesita respuesta.  -> despierta el PC, que carga el modelo,
                                                            responde y vuelve a dormirse
21:04  Vuelves a casa y entras para jugar.               -> la IA se detiene en seco; la GPU es tuya
22:40  Te desconectas y te vas a la cama.                -> la IA vuelve discretamente, sin reiniciar
```

## El panorama general: recortar el consumo base

El número interesante en una casa no es el pico de consumo. Es la *base* — los vatios que pagas
cada hora de cada día, haya alguien en casa o no.

Las casas modernas se llenan discretamente de máquinas siempre encendidas: un NAS, un servidor
homelab, un servidor de domótica. Cada vez más, eso es un pequeño Proxmox que ya dejas encendido —
y muchos funcionan con un **Intel N100 o similar**, en reposo alrededor de diez vatios. Una luz de
noche con opiniones.

Pon un agente en esa caja y se vuelve discretamente útil: un solo comando levanta un **Hermes
Agent** en LXC (helper mantenido por la comunidad, abajo), y ya tienes un asistente siempre
presente, por el precio de una bombilla.

Esa caja diminuta no puede ejecutar un modelo serio, y no debería intentarlo. Aquí es donde MOOCH
hace su parte: el agente pide su modelo local, no obtiene respuesta, y un pequeño trozo de MOOCH en
la máquina siempre encendida despierta el PC gaming con un paquete mágico. La petición pasa, la
respuesta vuelve, y la máquina grande vuelve a dormirse de inmediato.

Dos máquinas, cada una haciendo lo que se le da bien:

- la pequeña nunca duerme y apenas consume;
- la grande solo se despierta para trabajar.

El resultado es una casa cuyo suelo de consumo sigue donde tú lo pusiste — y una GPU de 400 vatios
que funciona cuando se lo gana, no porque dejarla encendida fuera lo más fácil.

```bash
# En tu host Proxmox:
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/hermesagent.sh)"
```

Ese es el helper de la comunidad de [community-scripts.org](https://community-scripts.org/scripts/hermesagent):
un solo comando, y levanta un pequeño LXC **Debian 13** sin privilegios en Proxmox VE con Hermes
Agent dentro. Pertenece a ese proyecto, no a MOOCH, y el comando sigue su rama `main` — consulta su
página para ver la versión y los recursos que obtendrás realmente.

Luego apunta el modelo local de ese agente a MOOCH (consulta la guía *Local Models* de Hermes
Agent).

- Documentación de Hermes Agent: <https://hermes-agent.nousresearch.com/docs>
- Script de Proxmox: <https://community-scripts.org/scripts/hermesagent>

## Y la parte que nadie debería saltarse: la privacidad

Un modelo local no va solo de vatios.

Un agente como Hermes guarda tus archivos, tu memoria, tu calendario, tus accesos, tu casa. Sabe
muchísimo sobre ti, y se le confía muchísimo acceso. Enviar cada uno de esos pensamientos a un
centro de datos propiedad de una de las mayores empresas del mundo es, digamos, un *intercambio*
curioso.

Ejecutar el modelo en casa mantiene el pensamiento en casa. La memoria del agente se queda en tu
disco, las preguntas nunca salen de tu red local y no hay ningún contador girando de fondo. Tu PC
gaming quizá trabaje en la sombra — pero trabaja *para ti*.

## Inicio rápido

Necesitas una máquina Linux con un podman reciente y una GPU compatible. Solo se ha probado en
**Fedora Atomic «Bluefin»** — consulta *Requisitos* para la versión honesta de esa afirmación. En
una máquina recién instalada:

```bash
d=$(mktemp -d) && curl -fsSL https://github.com/Y-Solo/mooch/releases/latest/download/mooch.tar.gz | tar xz -C "$d" && sudo "$d/mooch/install.sh"
```

Eso descarga la última **release**: una instantánea sellada, no una rama, así que lo que recibes no puede cambiar bajo tus pies. Puedes comprobarlo antes de ejecutarlo: ver *Cadena de suministro* en [SECURITY.md](SECURITY.md).

O toma el camino largo: lee el código y ejecútalo desde el repositorio:

```bash
git clone https://github.com/Y-Solo/mooch
cd mooch
less install.sh
sudo ./install.sh
```

Si algo va mal después, `sudo ./diag.sh` (en el repositorio) recorre toda la instalación y dice, en palabras claras, lo que ha encontrado.

El instalador explica cada paso sobre la marcha, comprueba tu hardware y — al final — imprime un
pequeño **prompt que puedes pegar en el Hermes Agent que autoalojas en tu mini-PC siempre
encendido**, para que aprenda por su cuenta a hablar con esta máquina. Sin archivos de
configuración que escribir a mano.

> **El único pero honesto.** Ese último paso lo hace *el propio agente*, así que el agente tiene que
> estar levantado y pensando — lo que significa que todavía necesita un modelo en la nube en ese
> momento, porque aún no hay uno local. Ese es el pequeño compromiso del diseño: un modelo en la
> nube una vez, para presentar el local. Se probó con **DeepSeek Flash**; ChatGPT, Gemini o Claude
> deberían funcionar igual de bien. Una vez que MOOCH esté en marcha, cambia el agente a él y se
> queda en tu hardware.

Luego añade un modelo a tu biblioteca, **en el PC gaming** — cualquiera, sin root y sin editar nada:

```bash
mooch pull inkling-2-mini/SQ-10        # ejecútalo EN el PC gaming
```

Ese es todo el ritual.

## Cómo funciona (versión corta)

```
   tu mini-PC (Hermes Agent)  ──paquete mágico──▶  el PC gaming se despierta
                              ──HTTP────────────▶  una IA local responde
                              ──silencio────────▶  …y vuelve a dormirse
```

<p align="center"><img src="docs/assets/flow.svg" alt="On-demand cycle: asleep, waking, serving, back to sleep" width="100%"></p>

<p align="center"><img src="docs/assets/architecture.svg" alt="Architecture: two rootless containers sharing a control directory" width="100%"></p>

Dos contenedores pequeños se ejecutan bajo una cuenta dedicada sin privilegios. La IA vive en una
caja sin acceso a tu carpeta personal ni a tu sistema; un pequeño controlador vigila tu inicio de
sesión y apaga la IA en el momento en que lo haces. El corte usa un simple archivo, no un socket —
la superficie más pequeña posible.

**Hablar con él.** La API es la de OpenAI — `POST /v1/chat/completions`, `POST /v1/responses`,
`GET /v1/models`, streaming incluido — más `POST /v1/messages` de Anthropic. Cualquier cliente donde
puedas ajustar una URL base funcionará; el nombre del modelo es cosa tuya, y la clave es la que
configuraste (o cualquiera, si no pusiste ninguna). *No* es un reemplazo completo de OpenAI: sin
embeddings, sin generación de imágenes, sin audio. Y la dirección del cliente tiene que estar en la
lista de permitidos, como todo lo demás.

Si quieres los detalles, están todos aquí en este repositorio: el modelo de seguridad
([SECURITY.md](SECURITY.md)), las notas de compatibilidad ([docs/COMPAT.md](docs/COMPAT.md)), el
razonamiento de diseño ([PUBLISHING.md](PUBLISHING.md)) y el propio instalador, que explica cada
paso.

## Añadir modelos

Coge lo que tu hardware y tu curiosidad puedan soportar:

```bash
mooch pull qwen/IQ3_XXS        # descargar y cambiar
mooch pull inkling-2-mini/SQ-15
mooch current                  # lo que está cargado
mooch ls                       # lo que hay en disco, con tamaños
mooch rm inkling-2-mini-SQ-15  # borrar (pide confirmación)
```

Ejecútalos en el PC gaming: es la máquina que guarda los modelos. Se descargan en el primer arranque y el cambio se aplica sin reiniciar. Listar y borrar tampoco necesitan `root`.

## Motores

El modelo se ejecuta en un contenedor, y a MOOCH le da igual qué motor haya dentro. Vienen tres:

| Motor | Qué es | Imagen |
|---|---|---|
| **strata** | los propios packs de Strata — la ruta probada | precompilada, fijada |
| **polystrata** | el fork de Strata con su propio motor (GGUF, más modelos) | compilada en tu máquina desde una ref fijada |
| **llamacpp** | el servidor de llama.cpp, cualquier GGUF de Hugging Face | precompilada, fijada por digest |

Un motor es un **archivo**: `engines/<name>.conf`. Dice de dónde viene la imagen y cómo arrancarla —
nada sobre los motores está programado dentro de MOOCH, así que añadir uno (Ollama, por ejemplo) es
dejar caer un archivo.

Elige el que ejecutará la sesión siempre encendida al instalar, y consulta o cambia la preferencia
después:

```bash
sudo ./install.sh --engine polystrata     # por defecto: strata
mooch engines                             # qué está instalado, y qué es cada uno
mooch set engine llamacpp                 # la preferencia (aplícala con: mooch restart)
```

Y compáralos **en tu propia sesión**, sobre la GPU, sin root — uno tras otro, con el ajuste que
quieras:

```bash
mooch try --engine strata    inkling-2-mini/SQ-10
mooch try --engine llamacpp  ggml-org/Qwen3-0.6B-GGUF:Q8_0
mooch try --engine llamacpp --env LLAMA_ARG_CTX_SIZE=8192 --env LLAMA_ARG_N_GPU_LAYERS=99  <repo>:Q8_0
mooch try --stop
```

Cada motor guarda sus modelos en **un único volumen compartido** (`/var/lib/mooch/data`), así que hay
un solo `mooch ls` y un solo `mooch rm`. Los motores que leen **GGUF** también comparten una carpeta
(`/var/lib/mooch/data/gguf`): un `.gguf` colocado ahí es visible para todos ellos.

## Probar un modelo en tu propia sesión

`mooch try` ejecuta el *motor* activo en tu propia sesión (Strata por defecto — consulta la sección
*Motores*), sobre el mismo almacén de modelos y con los mismos ajustes — así puedes medir un modelo,
o afinarlo, mientras estás al teclado, y la sesión del LLM servirá después exactamente lo que hayas
decidido:

```bash
mooch try inkling-2-mini/SQ-10   # arráncalo en tu sesión (GPU); imprime el endpoint y la clave
mooch try --stop                 # detenerlo
```

Es un contenedor rootless corriente, ejecutado como un pequeño **servicio de usuario de systemd
ligado a tu sesión gráfica**: el endpoint es `http://127.0.0.1:8090/v1` (compatible con OpenAI) y se
**detiene automáticamente cuando cierras la sesión**, devolviendo la GPU directamente a la sesión
del LLM — que se reanuda por su cuenta, sin reiniciar. Retiene la GPU mientras se ejecuta, así que no
lo ejecutes junto a la sesión del LLM (que de todos modos queda en pausa mientras estás conectado).
La primera ejecución descarga la imagen de Strata en tu propio almacenamiento (~1,3 GB) y descarga
el modelo si aún no está en la biblioteca.

> **Un último paso, una sola vez.** `mooch try` llega al almacén compartido a través del grupo
> `mooch`, y ese grupo tiene que estar presente en tu *sesión de systemd* — lo que solo ocurre tras
> volver a iniciar sesión por completo. Así que, una vez después de instalar: cierra la sesión y
> vuelve a entrar (o reinicia). Un simple `newgrp` no basta para el servicio. Si falta el grupo,
> `mooch try` lo dice claramente en lugar de fallar en silencio.

## Ajustes (sin root, sin reinicio)

Dos mandos importan a diario, y ambos viven en un simple archivo que puedes modificar sin `sudo` —
el cambio se aplica en unos segundos:

```bash
mooch config                 # mostrar los ajustes actuales
mooch set idle 300           # apagar tras 5 minutos inactivo (por defecto: 60)
mooch set idle 0             # no apagar nunca automáticamente
mooch set clients 192.168.1.20,127.0.0.1
mooch status                 # ¿está en marcha?, y qué puede pedir el agente remoto
mooch logs                   # seguir el registro del LLM + el controlador
```

El instalador pregunta este tiempo durante la instalación; cámbialo después cuando quieras con
`mooch set idle <segundos>`.

## Requisitos

- Linux con **podman ≥ 4.4** (rootless) — el instalador te dice, con palabras claras, qué falta y
  exactamente cómo arreglarlo.
- Una GPU que el modelo local pueda usar (el instalador elige la variante de motor adecuada por ti).

> **Aviso honesto.** Esto se ha construido y probado en **Fedora Atomic «Bluefin»** — un sistema
> inmutable basado en bootc, con GNOME. Está *diseñado* para funcionar en otras distribuciones
> (rolling, LTS, inmutables) porque mantiene todo en contenedores y fuera de `/usr`, pero eso no
> está probado. Si lo pruebas en otro sitio, una nota sobre cómo fue sería realmente útil.

## Desinstalar

Nada aquí está diseñado para atraparte:

```bash
mooch uninstall
```

Se elimina todo lo que creó el instalador — la cuenta, las imágenes, los modelos, el directorio
compartido y los dos archivos de sistema. `KEEP_DATA=1 sudo ./uninstall.sh` conserva tu modelo
descargado si piensas volver.

## La seguridad en una frase

Solo tu red local puede alcanzarlo, y solo desde las direcciones que autorices. La IA se ejecuta
aislada: sin bus del sistema, sin carpeta personal, sistema de archivos de solo lectura. Una regla
de polkit y un helper son todos los privilegios implicados. Los detalles — y cómo verificar una
firma de release — están en [SECURITY.md](SECURITY.md).

## Contribuir

Ideas, informes de errores y notas tipo «funciona en mi distro» son bienvenidos — abre un issue y
saluda. Si estás aquí porque tú también sentiste un poco de culpa viendo una buena GPU parada, estás
entre amigos.

## Licencia

MIT — ver [LICENSE](LICENSE). Cógelo, ejecútalo, cámbialo, distribúyelo. Solo no nos culpes si tu
factura de la luz desarrolla una personalidad.
