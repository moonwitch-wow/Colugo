# Colugo

Personal World of Warcraft utility addon — a modern successor to [Eavu](https://github.com/moonwitch-wow/Eavu), targeting **WoW Forever (`16001`)**, **WoW Classic: Mists of Pandaria (`505xx`)**, and modern Retail (`120100+`) with zero external library dependencies.

Designed to work cleanly alongside **ElvUI / ToxiUI** by handling behavior, automation, and setup while leaving visual skinning and layout to ElvUI.

---

## Features

### Click Casting (`modules/clickbindings.lua`)
- Quick slash command (`/colugo clickcast` / `/colugo cb`) to toggle Blizzard's native Click Casting UI (`ToggleClickBindingFrame`).
- One-command per-class preset setup (`/colugo clickcast apply`) using `C_ClickBindings` — automatically resolves your **highest learned spell rank** and skips spells you haven't trained yet:
  - **All classes (defaults):** `Shift + Left-Click` → Target Unit, `Shift + Right-Click` → Open Context Menu.
  - **Priest:** `Left` → Renew, `Right` → Lesser Heal, `Middle` → Power Word: Shield, `Shift + Middle` → Resurrection, `Button 4` → Dispel Magic, `Shift + Button 4` → Abolish Disease *(fallback: Cure Disease)*.
  - **Paladin / Druid / Shaman / Monk / Evoker:** `Shift + Middle` → class Resurrect, `Button 4` & `Shift + Button 4` → class dispels/cures.

### Chat Setup (`modules/chat.lua`)
- ElvUI/ToxiUI-safe chat tab setup (`/colugo chat`) that configures tabs, message groups, channels, and class-colored names without fighting ElvUI's styling:
  - `Gen` — General, Trade, LocalDefense, LFG, Say/Yell/Emote, System, World
  - `Log` — Combat Log
  - `Gld` — Guild, Officer, Guild Achievements & Loot
  - `Grp` — Party, Raid, Instance, Battlegrounds, Boss Emotes
  - `Tell` — Whispers & Battle.net Whispers
  - `Loot` — Loot, Currency, Money, XP, Honor, Reputation, Skills
- Preserves your existing chat font size across resets (or accepts an explicit size via `/colugo chat <size>`) and re-triggers ElvUI's `Chat:SetupChat()`.

### NPC Interaction Shortcuts (`modules/npcgossip.lua`)
- Automatically skips preliminary gossip pages for flight masters, vendors, and trainers by selecting their taxi, vendor, or trainer option. Hold **Shift** while interacting to keep the dialogue open.

### Gathering Node Sparkles (`modules/sparkles.lua`)
- Displays an animated golden loot-style sparkle cluster on gathering nodes via Blizzard's `softinteract` nameplate.
- Automatically activates for **Herbs** when **Find Herbs** is enabled, and **Ore Veins** when **Find Minerals** is enabled.
- Detects nodes using both Blizzard's soft-target cursor icons and a built-in Classic/Forever/TBC herb & ore list.

### Alt & Profession Tracker (`modules/alts.lua`)
- Automatically records each character's **class, level, faction, primary & secondary professions (with skill levels), and gold** per realm into `ColugoDB`.
- Strictly **same-faction filtered** (Alliance only sees Alliance; Horde only sees Horde).

### Mail Quality of Life (`modules/mail.lua`)
- **Auto-subject:** Automatically fills the mail subject when attaching items (`Item Name`, `Item Name x20`, `Item Name (+N more)`) or entering gold (`15g 20s`), without ever overwriting a subject you type manually.
- **Same-faction Alts picker:** Adds an **Alts** button right next to the **To:** box (ElvUI-skinned) showing full character names (including WoW Forever secondary names) and professions; choosing an alt highlights matching trade goods in your bags.
- **Remembers last recipient** while the mailbox stays open for fast multi-mail sending.

### Tradeskill Recipe Details (`modules/tradeskill.lua`)
- Adds crafted item level and the number of crafts supported by current bag reagents to the legacy tradeskill recipe list.
- After opening a merchant, also shows the craft count possible after buying available gold-priced reagents from its inventory.

### Auto-Update Spell Ranks (`modules/spellranks.lua`)
- Automatically upgrades spells on **both** Action Bars (Blizzard & ElvUI) and native **Click Casting** bindings whenever you train a higher rank.
- **Downrank-safe:** Only auto-upgrades slots that were previously holding your max rank, preserving intentional downranks (use `/colugo ranks` to force-upgrade everything).

### Compact Vendor List (`modules/vendor.lua`)
- *GnomishVendorShrinker*-style replacement for the multi-page 2×5 merchant grid: single-column scrollable list with a live search bar, quality-colored names, stack/stock indicators, and gold + alternate currency costs (leaves Buyback and repair buttons intact).
- **Shortcuts:** `Right-Click` to buy, `Alt + Right-Click` to buy a full stack, `Shift + Click` to stack-split or link to chat, `Ctrl + Click` to preview in Dressing Room.

### Automations & QoL
- **Smart Fishing (`modules/fishing.lua`):** While channeling Fishing (works with ElvUI & Blizzard bars and Forever fishing ranks), temporarily boosts SFX / mutes music & ambience and overrides your Fishing hotkey to `INTERACTTARGET` so one key both casts and reels in the bobber, restoring everything when done.
- **Faster Auto-Loot (`modules/loot.lua`):** Rapidly loots all slots when auto-loot is enabled (hold `Shift` to bypass).
- **Smart Minimap Tracking (`modules/tracking.lua`):** Automatically toggles **Repair** tracking only when gear is damaged, and **Mailbox** tracking only when you have unread mail.
- **Popup QoL (`modules/popups.lua`):** Stops `Esc` from dismissing party invites/summons/spirit res/logout, pre-fills `DELETE` and enables `Enter` on delete & non-refundable popups, auto-confirms solo BoP loot and trade-timer equip/vendor prompts, makes event toasts click-through, and suppresses tutorial help tips.
- **Friend & Guild Invites (`modules/invites.lua`):** Auto-accepts party invites from Battle.net friends, realm friends, and guildmates (while protecting active queues), auto-invites them when they whisper `inv`/`invite`, and auto-confirms friend-led role checks (hold `Shift` to bypass).
- **CVar Defaults (`modules/cvars.lua`):** Applies clean modern/Forever CVar defaults on login without touching sound volumes, nameplates, or mouseover casting.

---

## Slash Commands

### Colugo Commands (`/colugo <action>`)

| Command | Action Aliases | Description |
| :--- | :--- | :--- |
| `/colugo` | `/colugo help` | Print command overview in chat |
| `/colugo clickcast` | `cb` | Toggle the native Click Casting UI |
| `/colugo clickcast apply` | `cb apply` | Apply Colugo default + class click-cast bindings |
| `/colugo clickcast dump` | `cb dump` | Print active click-cast bindings in readable form |
| `/colugo clickcast reset` | `cb reset` | Reset click-cast bindings to Blizzard defaults |
| `/colugo chat [size]` | `chatreset` | Reset & build `Gen`, `Log`, `Gld`, `Grp`, `Tell`, `Loot` tabs |
| `/colugo sparkles` | `sparkle` | Toggle gathering node sparkles on/off |
| `/colugo sparkles test` | — | Preview the sparkle animation center-screen for 5s |
| `/colugo sparkles herbs` / `ore` | — | Toggle herb or ore sparkles individually |
| `/colugo sparkles status` | — | Show current sparkles & minimap tracking status |
| `/colugo alts` | `profs` | List same-faction alts on this realm with professions & gold |
| `/colugo alts all` | `profs all` | Also include secondary professions (Cooking, Fishing, etc.) |
| `/colugo alts remove <Name>` | — | Remove an old/deleted alt from saved data |
| `/colugo ranks` | `updateranks` | Upgrade all outdated spell ranks on bars & Click Casting |
| `/colugo ranks check` | — | Dry-run: list outdated spell ranks without changing them |
| `/colugo ranks auto` | — | Toggle automatic trainer rank upgrades on/off |
| `/colugo vendor` | `gvs` | Toggle compact scrollable vendor list on/off |
| `/colugo cvars` | — | Re-apply Colugo CVar defaults |

### Standalone Quick Shortcuts

| Command | Aliases | Description |
| :--- | :--- | :--- |
| `/tt <msg>` | — | Whisper your current friendly target |
| `/cd` | `/cdm` | Open Cooldown Manager directly |
| `/complete <questID>` | — | Check whether a quest ID is completed |
| `/npcid` | `/creatureid` | Print the NPC / Creature ID of your current target |
| `/mapid` | — | Print the current (or open world map) Map ID |
| `/paste` | — | Open a multi-line chat paste box (`Ctrl+Enter` sends, `Esc` closes) |
| `/clear` | — | Clear the currently visible chat tab |
| `/rl` | — | Reload UI |
| `/gm` | — | Toggle Help / GM frame |

---

## Installation

1. Clone or extract this repository into your WoW AddOns folder as `Colugo` (e.g. `World of Warcraft\_forever_\Interface\AddOns\Colugo`).
2. Enable **Colugo** on the character select screen.
3. Log into each alt once so Colugo can record their full character name, faction, and professions for `/colugo alts` and the Send Mail picker.

---

## Credits

- Inspired by **p3lim's** [Inomena](https://github.com/p3lim-wow/Inomena)
- Compact vendor list inspired by **Tekkub's** *GnomishVendorShrinker*
