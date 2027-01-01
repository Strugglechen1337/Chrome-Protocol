# Übergabe

Stand: 01.01.2027, Version 0.8.0 („Straßenliga“).

## Was wo liegt

| Datei | Aufgabe |
|---|---|
| `scripts/game.gd` | Matchablauf beim Gastgeber, Modi, Schaden, Arena-Ereignisse, Matchende |
| `scripts/fighter.gd` | Figur, Bewegung, Bots. `friend()` entscheidet allein, wer zusammengehört |
| `scripts/net.gd` | Lobby, Teams (`_sides`), Abstimmung, Zuschauer, Wechsel des Gastgebers (`_host_lost`) |
| `scripts/streaks.gd` | Aufklärer, Kampfdrohne, Orbitalschlag. Der Gastgeber vergibt und rechnet, jedes Gerät zeigt selbst |
| `scripts/boss_moves.gd` | Attacken der Bosse. Neue: Eintrag in `MOVES`, Ziel in `_aim`, Anzeige in `show_move` |
| `scripts/training.gd` | Grundkurs: Schritte in `STEPS`, gezählt wird an der Figur |
| `scripts/league.gd` | Aufträge, Sterne und Belohnungen der Straßenliga. Die Seiten dazu stehen in `main.gd` |
| `scripts/kill_cam.gd` | Aufzeichnung und Wiederholung, läuft auf jedem Gerät für sich |
| `scripts/city.gd` | Verkehr, Hologramme, Scheinwerfer, Dampf. Alles bewegt sich im Shader |
| `scripts/watch_cam.gd` | Zuschauerkamera |
| `scripts/hud.gd` / `scripts/main.gd` | Anzeige im Match / Menüs und Endseite |
| `scripts/profile.gd` | XP, Prestige, Aufgaben, Statistik |
| `scripts/maps.gd` | Arenen 3 bis 7, immer punktsymmetrisch |

## Regeln beim Weiterbauen

- **Neuer Modus:** `MODES`, `MODE_TEXT` und `free_arms()` in `data.gd` ergänzen, Seiten in `friend()` und `_sides()`, Sieg in `_finish_match()`.
- **Neuer Auftrag:** Zeile in `CONTRACTS` (`league.gd`). Ziele müssen erreichbar sein: In Survival kommen je Welle höchstens 1 + Welle Gegner, und Mitstreiter nehmen dir Abschüsse weg.
- **Neue Tagesaufgabe:** Zeile in `TASKS` (`profile.gd`), gezählt wird in `League.tally`.
- **Neue Granate / neuer Kern:** `NADES` oder `CORES` in `data.gd`, Wirkung in `game.gd` (`_nade_boom`, `_take_core`), Kern-Symbol als `assets/pickups/ID.svg`.
- **Neue Waffe:** Danach `--test=bilder:symbole` starten, das zeichnet die Umrisse für Kill-Feed und Waffenrad.
- **Neuer Skin:** `SKINS` in `data.gd`, `LOOKS` in `runner.gd` **und** `assets/textures/runner_skin_N.jpg`. Fehlt eins davon, fällt die Figur aus.
- **Netzwerk:** Ändert sich ein `@rpc`, muss `MAGIC` in `net.gd` hochgezählt werden, sonst verbinden sich unverträgliche Versionen.
- **App-Schlüssel für Android** nie ersetzen, sonst lässt sich das Spiel nicht mehr aktualisieren. Er liegt außerhalb des Repos.
- **Tests** mit eigenem `APPDATA` starten, sonst schreiben sie in den echten Spielstand.
- Nur Material mit CC0 oder CC-BY, Herkunft in `QUELLEN.md`.

## Prüfen

```bash
godot --headless --fixed-fps 60 --path . -- --test=regeln      # dazu serien (Belohnungen, Implantate, Liga, Aufgaben), liga-h1 bis liga-k5 (ein Bot spielt den Auftrag; liga-h1-4-gut: vier Matches mit einem besseren Bot, so ist die Schwierigkeit eingestellt), neu (nur Bewegung, Granaten, Kerne, Zonen), zonen, unit, dm, gungame, arenen-0 bis arenen-6
tests/zuzweit.sh; tests/net_modes.sh; tests/net_host.sh
godot --path . -- --test=bilder:modi                           # Bilder zum Ansehen, dazu serien, liga, arsenal, neu, stadt, tasten, fabrik, runde, arenen, tempo
godot --rendering-method mobile --path . -- --test=bilder:leistung   # GPU-Zeit je Arena mit acht Kämpfern
```

## Offen

- Auf echtem Android (AYN Thor) noch nicht geprüft: Bildrate, Touch-Knöpfe beim Zuschauen, Kill-Kamera.
- Der Wechsel des Gastgebers ist mit drei Programmen auf einem Rechner geprüft, nicht mit mehreren Geräten im WLAN.
- Schwierigkeit der Straßenliga ist mit Bots eingestellt (ein etwas besserer Bot gewinnt im ersten Viertel meist, am Ende etwa jedes vierte Mal). Ein Mensch hat sie noch nicht durchgespielt.
- Balance von Infection und Survival mit echten Mitspielern.
