# Changelog

## v1.4.1 (2026-12-25)
- New: the login suggestions now include going to the zone where you have the most quests of your level
- Changed: arriving in town with many things to do now gives you one bubble with all of them. She waits a few seconds to gather everything, and an open bubble no longer changes while you read it
- Removed: the reminder next to the quest NPC, since Questie already shows it on the map. She still reminds you when you arrive in the zone, and from time to time in Focus mode
- Removed: the full health and mana call
- Changed: the class trainer reminder only comes up where she knows there is one: capital cities and places where this character has already trained
- Fix: in Focus mode, the reminder on arriving in a zone could stay silent for 15 minutes after a quest was completed
- Changed: the two modes now feel different. **Focus** insists and repeats. **Alt+Tab** only reminds, each thing once per visit. In both, quest, repair and trainer reminders rest one minute between bubbles, and she drops them if you already did it or left the place
- Changed: Alt+Tab calls now wait for you. 30 seconds standing still after a flight, 10 seconds without answering an invite, summon, trade or whisper, 10 seconds after crafting ends, and 5 seconds for a ready check or queue. If you react before that, she says nothing
- Changed: something hitting you calls after 3 seconds if you did not react, or 10 seconds if you were already fighting
- Changed: in Alt+Tab mode whispers and reminders wait while you are on a flight path and come with the landing message. Only invites, summons and queues still call you, since they expire
- Fix: zones you fly over no longer trigger quest reminders
- Fix: the whisper reminder now leaves the screen as soon as you reply
- Changed: she waits before reminding you to turn in a quest. Nothing for the first 5 minutes, so quests you just pick up and deliver no longer trigger a reminder
- Changed: in Alt+Tab mode, repairs and trainer come up after 2 minutes in town. Full bags are still announced right away
- Changed: the flag taken sound is now only for the pull alarm and for when something is hitting you. Other reminders use the raid warning sound

## v1.4.0 (2026-12-23)
- New: **suggestions on login**. The nanny looks at your character and offers up to 3 things to do: quests ready to turn in, started quests of your level, your saved plans, a profession lagging behind or in need of a trainer, and rested XP. One click puts it on today's list, and Others shows more
- In Alt+Tab mode the suggestions come in a small bubble; click it to open the list
- New: a line in chat when a newer version exists. Versions are compared with guild and group members who also use the addon
- New: `/nanny mode pick` reopens the mode choice
- Changed: when several reminders pile up, they now share a single bubble as a list, instead of showing one after another
- Changed: one sound for every reminder. The Sounds page is gone, and the sound switch is now in the settings
- Changed: no more reminder the moment you complete a quest, since the game and Questie already show it. She still reminds you near the turn-in place, on reaching its zone, and from time to time
- Changed: invite, summon and ready check reminders show up in the lower corner, away from the game's own question
- Changed: new picture for finished quests, and quest names now stand out in color in her bubble, in the suggestions and in chat
- Fix: the flag taken sound now really plays (it was falling back to the raid warning)
- Fix: in Alt+Tab mode, the reminder for a party invite, summon, trade, duel, resurrection, ready check or queue now leaves as soon as you accept or decline
- Fix: in Alt+Tab mode, she no longer says something is hitting you while you are fighting. Once you act in a fight, she only calls if you do nothing for 20 seconds
- Fix: small reminders no longer show up behind the settings window

## v1.3.0 (2026-12-22)
- New: **Alt+Tab mode**, for players who do other things while the game is busy. The nanny stops scolding you and calls you back instead: flight landed, crafting finished, health and mana full, group or queue ready, invites, summons, whispers, getting hit while idle, about to be disconnected
- In Alt+Tab mode she shows up small, stays on screen until you move, groups everything that happened in one bubble, and can flash the WoW icon on the taskbar
- New: choose between Focus and Alt+Tab the first time you log in, at the top of the settings, or with `/nanny mode`
- New: Sounds page. Each reminder has its own sound, and you can change or mute it (`/nanny sounds`)
- New sounds by default, including a new pull alarm
- New art for the login, plans, settings and tutorial screens, 7 new poses and a new icon

## v1.2.1 (2026-12-21)
- Fix: quests picked up in one place and turned in at another (like Into the Field) now show the right turn-in place, instead of where you picked them up
- New: if you have QuestieDB installed, the nanny knows the exact NPC and spot of each turn-in (optional)
- When the turn-in place is not known, she no longer guesses
- Fix: the goal list no longer stays open and holds your keyboard when a fight starts (what you typed is saved)
- Fix: the break reminder was lost for a whole hour if it came up during combat; now it waits for the fight to end
- Fix: `/nanny hide` now stays hidden after loading screens and relogging, until `/nanny show`
- Fix: idle reminders and the pull alarm could stop working after going through a portal or loading screen while moving
- Fix: when several reminders come up together, each sound now plays with its own reminder instead of all at once
- Fix: testing the alarm during the tutorial no longer leaves the tutorial stuck
- Fix: false "bags full" and "quest done" reminders while the game is still loading
- Fix: repeatable quests are remembered again each time you pick them up

## v1.2 (2026-12-21)
- New: the nanny now shows up on screen and scolds you herself, in a speech bubble. Giant for the important alerts, small for the rest
- New: 53 lines with her own personality, picked at random and adapted to all 10 languages
- New: step-by-step tutorial where the nanny explains and a demo cursor uses the real interface (the ? on the panel or `/nanny tutorial`)
- New: choose her size and the side of the screen in the settings
- Quest alerts now tell apart quests you can turn in right here from finished quests whose turn-in is far away, and name the place
- Unfinished turn-ins are remembered every 30 minutes in a single line, at most 3 times per quest (adjustable)
- Alerts never cover the screen during combat, except the pull alarm
- New look: goblin workshop interface (leather, brass and parchment) with settings, plans, list and tutorial in one window
- New: minimize button on the goal panel
- New: settings window (gear on the panel or just `/nanny`; `/nanny help` lists the commands)
- New: Plans, a long-term goal list saved per character (`/nanny plans`), with a button to send a plan to today's list
- New: reminders when you sit idle at a vendor, trainer, bank, mailbox or auction house
- New: reminder when a profession window is open but nothing is being crafted
- New: reminder when you have been waiting for a group or queue for a long time
- The time in town reminder no longer interrupts you while you are crafting
- Repair reminder now starts below 50% durability instead of 90% (adjustable)
- Fix: `/nanny test` now keeps the alarm on screen for 3 seconds

## v1.1
First public release on CurseForge.
- Session checklist with up to 4 goals and a movable panel
- Pull alarm: red pulsing screen, angry nanny and raid warning sound after 3 s idle in combat (channeling, auto-attack and crowd control don't count)
- Town reminders: repair, class trainer on even levels, bags almost full
- Quest turn-in alerts near where you picked up finished quests
- "Still there?" reminder and hourly break reminder
- Welcome screen
- 10 languages, English and Portuguese commands (`/nanny`, `/foco`)
