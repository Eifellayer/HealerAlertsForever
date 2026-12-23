# Healer Alerts Forever

<img src="media/logo.png" width="120" alt="Logo: a speech bubble with a green cross">

Healer callouts for the group chat in World of Warcraft Forever: line of sight, low mana, aggro, low health, stunned or silenced. Short lines in English and German, and only when they matter.

**Download:** [CurseForge](https://www.curseforge.com/wow/addons/healer-alerts-forever)

![Aggro and low mana in the group chat](media/group-chat.png)

![A player is out of line of sight behind a pillar](media/line-of-sight.jpg)

- The same message comes at most once every 20 seconds, and aggro has to last before it is reported.
- Speaks only while your role is healer, by default only in dungeons, raids and battlegrounds.
- On battlegrounds it only uses /say.
- Red screen edge and a discreet sound on aggro, only for you.
- Every message can be switched off and most of them reworded: `/haf`

WoW locks the group chat for addons during boss fights, so no message can come there. Mana and health are estimated, because the game hides the exact values. Seen working in real dungeons so far: line of sight, aggro and low mana. Everything else is only tested outside the game.

## Deutsch

Heiler-Meldungen für den Gruppenchat in World of Warcraft Forever: Sichtlinie, wenig Mana, Aggro, wenig Leben, betäubt oder gesilenced. Dazu ein roter Bildschirmrand und ein dezenter Ton bei Aggro, nur für dich. Auf Schlachtfeldern meldet es nur in /sagen. Einstellungen mit `/haf`.

In Bosskämpfen sperrt WoW den Gruppenchat für Addons, dort kommt also keine Meldung. Im Dungeon bewährt haben sich bisher Sichtlinie, Aggro und wenig Mana, alles andere ist nur außerhalb des Spiels getestet.

## Problems / Fehler melden

Open an [issue](../../issues) or write a comment on CurseForge. The log in `/haf` → More helps. It may contain names of players in your group, so check it before you post it.

## Development

- `HealerAlertsForever/` is the addon folder.
- `pip install lupa` and `python -I tests/test_addon.py` run the addon against a mocked client.
- `tools/` creates the sounds and the logo. Origins: [docs/herkunft.md](docs/herkunft.md) (German).

MIT License, see [LICENSE](LICENSE).
