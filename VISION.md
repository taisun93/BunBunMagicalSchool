# Bunbun Magical School — Vision Document

> Living design doc. Update as ideas evolve.

---

## Concept

A roguelike deckbuilder set in a magical school. You control a party of bunny students arranged on a 3×3 grid. Combat is simultaneous-tick-based (Wildfrost-style): units have countdown timers, enemies telegraph their attacks, and you spend mana to play cards between ticks. Between fights you draft new cards, level up bunnies, and progress through school "terms."

---

## Schools of Magic

Each school is a card archetype. Cards belong to a school; bunnies specialize but can dip into others.

| School | Fantasy | Mechanical identity |
|---|---|---|
| **Hexes** | Dark arts, curses | Damage + debuffs; mana-sink scaling |
| **Charms** | Enchantments, blessings | Healing, shields, counter reduction |
| **Potions** | Alchemy, brewing | Consumable effects; powerful but one-shot |
| **Transfiguration** | Shape-shifting, repositioning | Grid manipulation: swap, push, pull |
| **Herbology** | Nature lore, codex | Research / card draw / meta-progression stubs |

---

## Schools Detail

### Hexes
Dark, offensive school. The mana-sink school — paying more mana for more damage gives it a natural use for excess mana. Riders (debuffs) let Hex synergize with other schools.

**Debuffs in play:**
- **Weak** — target deals less damage (stacks)
- **Slow** — increase target's counter by N (delays their attack)

**Starter card:**
| Card | Cost | Effect |
|---|---|---|
| Sting | 1 | Deal 3 to one enemy |

**Non-basic Hexes:**
| Card | Cost | Effect | Design note |
|---|---|---|---|
| Hex Bolt | 3 | Deal 5 to one enemy | Bread-and-butter single damage |
| Dark Pulse | 4 | Deal 3 to all enemies | AoE finisher |
| Jinx | 2 | Deal 2 + slow target by 1 | Single + slow rider |
| Overclock | X | Deal X damage to one enemy | Pure mana sink |
| Wither | 3 | Deal 3 + apply 1 Weak to target | Damage + weaken rider |
| Curse | 2 | Deal damage = target's current counter | Punishes slow enemies |
| Blight | 3 | Deal 2 to a row + apply 1 Weak to each | Row AoE + mass weaken |
| Fracture | 2 | Deal damage = target's current shield | Anti-shield tech |
| Hex Chain | 3 | Deal 4 to one enemy; if it dies, deal 4 to a random other | Bounces on kill |
| Torment | 4 | Deal damage = target's missing HP | Executes wounded targets |
| Plague | 5 | Apply 2 Weak to all enemies (no damage) | Pure debuff bomb |
| Soul Siphon | 3 | Deal 5 to one enemy; if it dies, draw 2 cards | Kill-trigger draw |
| Leech | 3 | Deal 4 to one enemy; heal caster for 2 | Sustain damage |
| Malice | 2 | Deal 2 per debuff stack on target | Scales with debuff setup |

---

### Charms
Defensive/support school. Bunny C's home. Keeps the party alive, accelerates ally counters, sets up combos.

*(Cards TBD — see card_definitions.gd for current set)*

---

### Potions
Consumable school. Powerful single-use effects. Should feel like a "panic button" or a burst of tempo.

*(Cards TBD)*

---

### Transfiguration
Grid-manipulation school. Repositioning changes which row/column bunnies are in, affecting AoE targeting and protecting low-HP units.

*(Cards TBD — Swap is the only implemented card)*

---

### Herbology
Research / codex school. Long-term engine building. Stub — codex system TBD.

---

## Bunnies

Three bunnies on a 3×3 player grid. Each has a deck, a counter (auto-attack timer), HP, and a school specialty.

| Bunny | Grid pos | Specialty | Role |
|---|---|---|---|
| Bunny A | (2,1) front center | — | Tank, absorbs hits |
| Bunny B | (1,0) mid left | Hexes | Damage / debuff dealer |
| Bunny C | (0,1) back center | Charms | Healer / support |

---

## Combat Loop

1. **Tick phase** — all unit counters count down; units at 0 fire their attack/auto-attack, then reset
2. **Player phase** — spend mana to play cards from any bunny's hand
3. **Mana** — shared pool, resets each tick cycle (TBD exact rules)
4. **Win** — all enemies dead; **Lose** — all bunnies dead

---

## Roguelike Structure *(future)*

- Runs structured as "school terms" — series of combat encounters
- Between fights: draft new cards, choose upgrades, visit shop
- Meta-progression: unlock new bunnies, starter decks, school subjects
- Boss fights at end of each term

---

---

## Card Design Template

Use this format when speccing out new cards.

### Spec format

```
**Card Name**
School:    Hexes / Charms / Potions / Transfiguration / Herbology
Cost:      ◆N  (or X for mana-sink)
Consumable: yes / no
Target:    Single Enemy | Row Enemy | Col Enemy | All Enemies |
           Single Ally  | Row Ally  | Col Ally  | All Allies  | Self
Effect:    Primary effect (damage / heal / shield / counter reduction)
Rider:     Optional secondary effect (debuff, draw, etc.)
Notes:     Design intent, synergies, edge cases
```

### Example

```
**Wither**
School:    Hexes
Cost:      ◆3
Consumable: no
Target:    Single Enemy
Effect:    Deal 3 damage
Rider:     Apply 1 Weak (target deals less damage; stacks)
Notes:     Gateway to Malice combos. Pair with Curse for high-counter enemies.
```

### Visual card layout (Slay the Spire style)

```
  ②  ← amber mana coin, overlaps top-left corner
┌─════════════════════─┐  ← thick school-colored border
│  ┌──────────────┐    │
│  │  Card Name   │    │  ← grey banner scroll, centered name
│  └──────────────┘    │
│                      │
│   school art area    │  ← dark school-tinted background (art goes here)
│                      │
│      ┌──────┐        │
│      │ Hex  │        │  ← small grey pill, first school tag
│      └──────┘        │
├──────────────────────┤
│   Deal 3 damage.     │  ← centered description text
│   Apply 1 Weak.      │
│                   ★  │  ← gold ★ if consumable (top-right of card)
└──────────────────────┘
  120 × 172 px
```

**School art area colors:**
| School | Color |
|---|---|
| Hexes | Deep purple `#2E1451` |
| Charms | Dark teal `#143830` |
| Potions | Dark amber `#3D2E0F` |
| Transfiguration | Dark blue `#0F2847` |
| Herbology | Dark green `#1A3814` |

---

## Open Questions

- [ ] How many bunnies in a full run? Fixed 3 or recruit more?
- [ ] Mana regeneration model — per-tick flat, or action-based?
- [ ] Codex / Herbology — what does "Research" actually do?
- [ ] Transfiguration depth — push/pull/rotate in addition to swap?
- [ ] Enemy schools — do enemies have school affiliations that create weaknesses/resistances?
- [ ] Are Potions brewed between fights (crafting) or drafted like normal cards?
