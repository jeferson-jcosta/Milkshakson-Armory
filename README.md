# 🛡️ Milkshakson - Armory

> **The right gear for each dungeon and raid in WoW: Forever**: mark what each item and equipment set is for, and get a warning when you walk in with the wrong ones.

![WoW: Forever](https://img.shields.io/badge/WoW-Forever%201.60.1-orange) ![License: MIT](https://img.shields.io/badge/license-MIT-blue) ![Languages](https://img.shields.io/badge/lang-English%20%7C%20Portugu%C3%AAs-green)

## 🛡️ Gear warning
- Only inside dungeons and raids: **worn, but not for this place or spec**, **for this place, but in your bags**, and **the set of this place is not all on**.
- **Swap** changes the gear with one click, out of combat. **Not now** keeps it quiet until you leave.

## 📋 Your rules
- **Items:** drag an item to the window, mark its dungeons and raids and its spec. Or mark several in a list: worn, bags and bank (as of your last visit). The trinket against undead only in the places with undead.
- **Sets:** the game's own equipment sets, each with its places and spec, plus a default one for the other places. Mark all places, all dungeons or all raids with one click.
- **Your character in the window**, with the gear in its slots: click a slot for its items, or a set to see it. The set you are wearing is marked in green. Click a set's icon to pick another one from its items.
- Saved **per character**. You choose the places: the game does not tell addons which creatures a dungeon has.

## 🎨 Your way
- **Alliance / Horde** colors, **What's new** after each update, English and Português.

## 🤝 Fair play
This addon follows the game's rules: it only shows what the game already tells you, and every action needs your own click. No automation, no unfair advantage: play fair and respect the other players.

## ⌨️ Commands
| Command | |
| --- | --- |
| `/arm` (`/marm`, `/armory`, `/marmory`) | show / hide the window |
| `/arm test` | test warning (drag it where you want) |
| `/arm config` | options |
| `/arm reset` | reset positions |

Every command is also a button in the addon's window or options page (Options > AddOns > Milkshakson).

## 🔌 Optional integrations
Milkshakson-Phone (messages in its chat). Everything works with the game alone.

## 📦 Install
Download the zip from [Releases](../../releases) and extract it into `World of Warcraft\_forever_\Interface\AddOns`.

---

## 🇧🇷 Português (Brasil)

**O equipamento certo para cada masmorra e raide no WoW: Forever**: marque para que serve cada item e conjunto, e receba um aviso ao entrar com o errado.

### 🛡️ Aviso de equipamento
- Só dentro de masmorras e raides: **equipado, mas não serve para o lugar ou a spec**, **serve aqui, mas está na bolsa** e **o conjunto do lugar está incompleto**.
- **Trocar** muda o equipamento com um clique, fora de combate. **Agora não** silencia até você sair.

### 📋 Suas regras
- **Itens:** arraste um item para a janela, marque as masmorras e raides e a spec. Ou marque vários numa lista: equipados, bolsas e banco (da última visita). O berloque contra mortos-vivos só nos lugares com mortos-vivos.
- **Conjuntos:** os conjuntos do próprio jogo, cada um com seus lugares e spec, e um padrão para os outros lugares. Marque todos os lugares, todas as masmorras ou todas as raides com um clique.
- **Seu personagem na janela**, com o equipamento em cada espaço: clique num espaço para ver os itens dele, ou num conjunto para vê-lo.
- Salvo **por personagem**. Você escolhe os lugares: o jogo não informa aos addons quais criaturas há numa masmorra.

### 🎨 Do seu jeito
- Cores da **Aliança / Horda**, **Novidades** a cada atualização, inglês e português.

### 🤝 Jogo limpo
Este addon segue as regras do jogo: só mostra o que o próprio jogo já informa, e toda ação precisa do seu clique. Sem automação, sem vantagem injusta: jogue limpo e respeite os outros jogadores.

**Comandos:** `/arm` (`/marm`, `/armory`, `/marmory`) mostrar / esconder a janela · `/arm test` aviso de teste (arraste para onde quiser) · `/arm config` opções · `/arm reset` resetar posições

---

**More Milkshakson addons for WoW: Forever / Mais addons Milkshakson:** Ready Quests, Run Away Little Girl, Phone, Ninjas, Rivals, Trader.

MIT License · by JJC

## 🌐 Translation packs

English and Portuguese come with the addon (Options > Language; Auto follows your game client). Another language can come from a separate addon, without changing this one: it fills

```lua
MilkshaksonLocalePacks = MilkshaksonLocalePacks or {}
MilkshaksonLocalePacks["Milkshakson-Armory"] = MilkshaksonLocalePacks["Milkshakson-Armory"] or {}
MilkshaksonLocalePacks["Milkshakson-Armory"].deDE = { _name = "Deutsch", --[[ keys of Locales/enUS.lua ]] }
```

Missing keys stay in English. Named `Milkshakson-Translations`, it loads before the addon. Names of the game's things (zones, dungeons, items) always come from the game, in your client's language.
