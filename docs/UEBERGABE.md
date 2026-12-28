# Übergabe

Stand: 28.12.2026, Version 0.5.0 („Overdrive“).

## Was wo liegt

| Datei | Aufgabe |
|---|---|
| `scripts/game.gd` | Matchablauf beim Gastgeber, Modi, Schaden, Arena-Ereignisse, Matchende |
| `scripts/fighter.gd` | Figur, Bewegung, Bots. `friend()` entscheidet allein, wer zusammengehört |
| `scripts/net.gd` | Lobby, Teams (`_sides`), Abstimmung, Zuschauer, Wechsel des Gastgebers (`_host_lost`) |
| `scripts/kill_cam.gd` | Aufzeichnung und Wiederholung, läuft auf jedem Gerät für sich |
| `scripts/watch_cam.gd` | Zuschauerkamera |
| `scripts/hud.gd` / `scripts/main.gd` | Anzeige im Match / Menüs und Endseite |
| `scripts/profile.gd` | XP, Prestige, Aufgaben, Statistik |
| `scripts/maps.gd` | Arenen 3 bis 7, immer punktsymmetrisch |

## Regeln beim Weiterbauen

- **Neuer Modus:** `MODES`, `MODE_TEXT` und `free_arms()` in `data.gd` ergänzen, Seiten in `friend()` und `_sides()`, Sieg in `_finish_match()`.
- **Neuer Skin:** `SKINS` in `data.gd`, `LOOKS` in `runner.gd` **und** `assets/textures/runner_skin_N.jpg`. Fehlt eins davon, fällt die Figur aus.
- **Netzwerk:** Ändert sich ein `@rpc`, muss `MAGIC` in `net.gd` hochgezählt werden, sonst verbinden sich unverträgliche Versionen.
- **App-Schlüssel für Android** nie ersetzen, sonst lässt sich das Spiel nicht mehr aktualisieren. Er liegt außerhalb des Repos.
- **Tests** mit eigenem `APPDATA` starten, sonst schreiben sie in den echten Spielstand.
- Nur Material mit CC0 oder CC-BY, Herkunft in `QUELLEN.md`.

## Prüfen

```bash
godot --headless --fixed-fps 60 --path . -- --test=regeln      # dazu unit, dm, gungame, arenen-0 bis arenen-6
tests/zuzweit.sh; tests/net_modes.sh; tests/net_host.sh
godot --path . -- --test=bilder:modi                           # Bilder zum Ansehen, dazu fabrik, runde, arenen, tempo
```

## Offen

- Auf echtem Android (AYN Thor) noch nicht geprüft: Bildrate, Touch-Knöpfe beim Zuschauen, Kill-Kamera.
- Der Wechsel des Gastgebers ist mit drei Programmen auf einem Rechner geprüft, nicht mit mehreren Geräten im WLAN.
- Balance von Infection und Survival mit echten Mitspielern.
