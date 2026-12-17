# Capstone

Battleground timers and reputation tracking in one frame, for WoW Forever.

- Timer bars for Alterac Valley, Arathi Basin, Warsong Gulch and Darkspear Islands: base and tower captures, flag respawns, bases needed to win, queue waits, invite countdown and the battle start timer.
- Alterac Valley extras: the NPC buff stack timer and automatic quest item hand-in.
- A reputation header on top of the bars for Alterac Valley (Frostwolf Clan / Stormpike Guard) and Darkspear Islands (Darkspear Raiders / Theramore Expeditionary Force), plus Warsong Gulch (Warsong Outriders / Silverwing Sentinels) and Arathi Basin (The Defilers / League of Arathor), which start switched off: wins and matches left to Exalted, play time estimate, rep and honor for the current match, and averages.
- A match history window per battleground.
- One options window: `/capstone`.

## Commands

- `/capstone` opens the options
- `/capstone hide`, `show`, `lock`, `unlock`, `test`
- `/capstone hist [av|di|wsg|ab]` opens the match history
- `/capstone avg av|di|wsg|ab <rep>` sets a starting rep-per-win average
- `/capstone add av|di|wsg|ab <rep>` adds a win by hand

## Coming from Capping or AVRep

Leave Capping and AVRep turned on for your first login with Capstone: it copies your Capping bar settings and each character's AVRep win history, and leaves the originals untouched. Then turn Capping and AVRep off, or you will see two sets of bars.

## Building

- `bash scripts/build-zip.sh` builds `dist/Capstone-<version>.zip`
- `npm run icons` renders `Capstone/Capstone.tga` and the PNGs in `art/` from `art/Capstone-icon.svg`

## Credits

Inspired by [Capping](https://github.com/BigWigsMods/Capping) by Funkeh and BigWigsMods, and by Alterac Valley Reputation by JulioCruzdev. Capstone is written from scratch and contains none of their code. It bundles [LibSharedMedia-3.0](https://www.curseforge.com/wow/addons/libsharedmedia-3-0) (LGPL 2.1), LibStub and CallbackHandler-1.0.
