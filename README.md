# Goblin Nanny

**Helping you deal with ADHD while you play.** A World of Warcraft addon for **WoW Forever**: a strict but caring goblin nanny who keeps you on task.

![Goblin Nanny](docs/logo.png)

## Features
- **Two modes:** *Focus* keeps you on task. *Alt+Tab* lets you do something else and calls you back when a flight lands, crafting ends, you get invited, whispered or attacked. Switch with `/nanny mode`.
- **Session checklist:** list up to 4 goals when you log in and tick them off on a movable panel.
- **Suggestions on login:** she looks at your quests, plans, professions and rested XP, and offers up to 3 things to do. One click adds it to the list.
- **Pull alarm:** 3 seconds idle in combat → red pulsing screen, angry nanny and a loud sound.
- **Town reminders:** repair, class trainer on even levels (in capital cities and where you have trained before), bags almost full.
- **Forgotten quest turn-ins**: a reminder when you arrive in the zone, with the place. She reads the place from the quest text, and names the exact NPC if you also have [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) installed (optional).
- **"Still there?"** reminder when standing still in the open world, and an hourly **break** reminder.
- **Plans:** long-term goals saved per character; send one to today's list with a click.
- **Activity reminders:** idle at a vendor, trainer, bank, mailbox, auction house or profession window, or waiting too long for a group.
- **Settings window:** gear on the panel or just `/nanny`. The panel can be minimized.
- **Fully localized in 10 languages:** English, Português, Deutsch, Français, Español, Русский, 简体中文, 繁體中文, 한국어, Italiano. The nanny scolds you in each of them, with jokes adapted to the language.
- Commands: `/nanny` (or `/foco`).

![Pick a mode](docs/modes.jpg)

![Alt+Tab mode alert](docs/alt-tab-alert.jpg)

![Pull alarm in Focus mode](docs/pull-alarm.jpg)

![Alt+Tab mode settings](docs/settings.jpg)

## Install
Get it on [CurseForge](https://www.curseforge.com/wow/addons/goblin-nanny), or download this repository and copy it to
`World of Warcraft/_forever_/Interface/AddOns/GoblinNanny`.

## Development
- `GoblinNanny.lua`: the addon. `Locales.lua`: translations (ptBR is the source text).
- Releases are built with [BigWigs Packager](https://github.com/BigWigsMods/packager): pushing a tag like `v1.2.0` packages the addon and uploads it to CurseForge (needs the `CF_API_KEY` repository secret).

## License
All Rights Reserved. See [LICENSE](LICENSE).
