# Colugo

Personal World of Warcraft utility addon — a modern successor to [Eavu](https://github.com/moonwitch-wow/Eavu), targeting **WoW Forever (`16001`)** and modern Retail (`120100+`) with zero external library dependencies.

Designed to work cleanly alongside **ElvUI / ToxiUI** by handling behavior, automation, and setup while leaving visual skinning and layout to ElvUI.

---

## Features

### Click Casting (`modules/clickbindings.lua`)
- Quick slash command (`/clickcast` / `/cb`) to toggle Blizzard's native Click Casting UI (`ToggleClickBindingFrame`).
- One-command per-class preset setup (`/clickcast apply`) using `C_ClickBindings` — automatically resolves your **highest learned spell rank** and skips spells you haven't trained yet:
  - **All classes (defaults):** `Shift + Left-Click` → Target Unit, `Shift + Right-Click` → Open Context Menu.
  - **Priest:** `Left` → Renew, `Right` → Lesser Heal, `Middle` → Power Word: Shield, `Shift + Middle` → Resurrection, `Button 4` → Dispel Magic, `Shift + Button 4` → Abolish Disease *(fallback: Cure Disease)*.
  - **Paladin / Druid / Shaman / Monk / Evoker:** `Shift + Middle` → class Resurrect, `Button 4` & `Shift + Button 4` → class dispels/cures.

### Chat Setup (`modules/chat.lua`)
- ElvUI/ToxiUI-safe chat tab setup (`/chatreset`) that configures tabs, message groups, channels, and class-colored names without fighting ElvUI's styling:
  - `Gen` — General, Trade, LocalDefense, LFG, Say/Yell/Emote, System, World
  - `Log` — Combat Log
  - `Gld` — Guild, Officer, Guild Achievements & Loot
  - `Grp` — Party, Raid, Instance, Battlegrounds, Boss Emotes
  - `Tell` — Whispers & Battle.net Whispers
  - `Loot` — Loot, Currency, Money, XP, Honor, Reputation, Skills
- Preserves your existing chat font size across resets (or accepts an explicit size via `/chatreset <size>`) and re-triggers ElvUI's `Chat:SetupChat()`.

### Gathering Node Sparkles (`modules/sparkles.lua`)
- Displays an animated golden loot-style sparkle cluster on gathering nodes via Blizzard's `softinteract` nameplate.
- Automatically activates for **Herbs** when **Find Herbs** is enabled, and **Ore Veins** when **Find Minerals** is enabled.
- Detects nodes using both Blizzard's soft-target cursor icons and a built-in Classic/Forever/TBC herb & ore list.

### Alt & Profession Tracker (`modules/alts.lua`)
- Automatically records each character's **class, level, faction, primary & secondary professions (with skill levels), and gold** per realm into `ColugoDB`.
- Strictly **same-faction filtered** (Alliance only sees Alliance; Horde only sees Horde).

### Mail Quality of Life (`modules/mail.lua`)
- **Auto-subject:** Automatically fills the mail subject when attaching items (`Item Name`, `Item Name x20`, `Item Name (+N more)`) or entering gold (`15g 20s`), without ever overwriting a subject you type manually.
- **Same-faction Alts picker:** Adds an **Alts** button right next to the **To:** box (ElvUI-skinned) showing your same-faction alts with class colors, level, and professions.
- **Remembers last recipient** while the mailbox stays open for fast multi-mail sending.

### Auto-Update Spell Ranks (`modules/spellranks.lua`)
- Automatically upgrades spells on **both** Action Bars (Blizzard & ElvUI) and native **Click Casting** bindings whenever you train a higher rank.
- **Downrank-safe:** Only auto-upgrades slots that were previously holding your max rank, preserving intentional downranks (use `/ranks` to force-upgrade everything).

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

| Command | Aliases | Description |
| :--- | :--- | :--- |
| `/colugo` | — | Print command overview in chat |
| `/clickcast` | `/cb` | Toggle the native Click Casting UI |
| `/clickcast apply` | `/cb apply` | Apply Colugo default + class click-cast bindings |
| `/clickcast dump` | `/cb dump` | Print active click-cast bindings in readable form |
| `/clickcast reset` | `/cb reset` | Reset click-cast bindings to Blizzard defaults |
| `/chatreset [size]` | `/colugochat` | Reset & build `Gen`, `Log`, `Gld`, `Grp`, `Tell`, `Loot` tabs |
| `/sparkles` | `/sparkle` | Toggle gathering node sparkles on/off |
| `/sparkles test` | — | Preview the sparkle animation center-screen for 5s |
| `/sparkles herbs` / `ore` | — | Toggle herb or ore sparkles individually |
| `/sparkles status` | — | Show current sparkles & minimap tracking status |
| `/alts` | `/profs` | List same-faction alts on this realm with professions & gold |
| `/alts all` | `/profs all` | Also include secondary professions (Cooking, Fishing, etc.) |
| `/alts remove <Name>` | — | Remove an old/deleted alt from saved data |
| `/ranks` | `/updateranks` | Upgrade all outdated spell ranks on bars & Click Casting |
| `/ranks check` | — | Dry-run: list outdated spell ranks without changing them |
| `/ranks auto` | — | Toggle automatic trainer rank upgrades on/off |
| `/vendor` | `/gvs` | Toggle compact scrollable vendor list on/off |
| `/cvars` | — | Re-apply Colugo CVar defaults |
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
3. Log into each alt once so Colugo can record their faction and professions for `/alts` and the Send Mail picker.

---

## Credits

- Inspired by **p3lim's** [Inomena](https://github.com/p3lim-wow/Inomena)
- Compact vendor list inspired by **Tekkub's** *GnomishVendorShrinker*
