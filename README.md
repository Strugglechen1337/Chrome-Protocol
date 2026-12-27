<p align="center"><img src="docs/titel.jpg" alt="Chrome Protocol: Neon-Sektor 07 im Cyberpunk-Gefecht" width="100%"></p>

<h1 align="center">Chrome Protocol</h1>

<p align="center">
Cyberpunk-Multiplayer-Arena-Shooter für <b>Windows</b> und <b>Android (inkl. AYN Thor)</b>.<br>
Windows und Android spielen gemeinsam in einer Lobby — im WLAN oder übers Internet.<br><br>
<a href="https://github.com/Strugglechen1337/Chrome-Protocol/releases/latest"><b>Neueste Version herunterladen</b></a> · <a href="CHANGELOG.md">Was ist neu?</a>
</p>

Neonlicht, Regen-Dunst, Sprungfelder und Hochgeschwindigkeits-Gefechte: In **Chrome Protocol** treten bis zu 8 Cyber-Runner in **Deathmatch** und **Gun Game** gegeneinander an — allein gegen KI-Bots oder im plattformübergreifenden Netzwerkspiel ohne dedizierten Server.

| | |
|---|---|
| ![Neon-Sektor 07](docs/neon_sektor.jpg) | ![Daten-Kern](docs/daten_kern.jpg) |
| ![Containerhafen](docs/hafen.jpg) | ![U-Bahnhof Null](docs/ubahn.jpg) |
| ![Nachtmarkt](docs/nachtmarkt.jpg) | ![Skyline 88](docs/skyline.jpg) |
| ![Waffenschmiede mit Lacken, Visieren und Modulen](docs/schmiede.jpg) | ![Netzwerk-Lobby mit Chat und UPnP](docs/lobby.jpg) |

## Features

- **Zwei klassische Arena-Modi:**
  - **Deathmatch:** Jeder gegen jeden mit 5 Startwaffen, schweren Arena-Pickups (*Rail-V8* & *Hydra-RL*), Medkits, Schildzellen, Kill-Limit (10 / 15 / 25) und Zeitlimit (3 / 5 / 8 Min.).
  - **Gun Game (Waffenleiter):** Alle starten mit der *Chrome-9*. Jeder Abschuss schaltet sofort die nächste der 9 Cyberpunk-Waffen frei — wer mit der letzten (*Overdrive-Klinge*) eliminiert, gewinnt sofort.
- **Sechs Arenen:**
  - **Neon-Sektor 07:** Dachplattformen, Holoturm, Rampen und vier Sprungfelder im Regen.
  - **Daten-Kern:** Server-Reaktor mit engen Gängen und erhöhten Brücken.
  - **Containerhafen:** Lange Sichtlinien zwischen gestapelten Containern unter der Kranbrücke, ideal für den Sniper.
  - **U-Bahnhof Null:** Bahnsteige, begehbare Züge und Galerien unter der Erde.
  - **Nachtmarkt:** Enge Gassen mit Ständen, Schaufenstern und Dachstegen.
  - **Skyline 88:** Hochhausdächer mit Stegen. Wer daneben tritt, stürzt ab.
- **XP, Waffenschmiede und Sticker:** Jedes Match bringt XP und neue Stufen. In der Waffenschmiede bekommt jede Waffe Lack, Leuchtfarbe, Visier (Kimme und Korn, Mini- oder Holo-Visier) und ein Modul, das immer einen Vorteil gegen einen Nachteil tauscht. Die eigene Figur lässt sich mit bis zu acht Stickern bekleben, die auch Mitspieler sehen.
- **Wuchtiges Schussgefühl:** Roboterhände, die jede Waffe wirklich umgreifen, sauberer Rückstoß, Trefferkreuz, Schadenszahlen, Hülsen, Funken und Rumble. Der Sniper hat ein digitales Zielfernrohr mit zwei Vergrößerungen.
- **Plattformübergreifender Multiplayer (Windows ↔ Android):**
  - Bis zu **8 Spieler** (Menschen, KI-Bots oder gemischt)
  - **Heimnetz-Suche (LAN):** Automatische Erkennung per UDP-Broadcast & Subnetz-Scan
  - **Internet ohne Server:** Automatische Router-Portfreigabe per **UPnP** + 15-stelliger Einladungscode mit Kennwort und Prüfsumme
  - **Drop-in-Beitritt**, Ping-Anzeige sowie **Lobby- und In-Game-Chat** mit Schnellnachrichten für Handhelds
- **Optimiert für den AYN Thor & Android-Handhelds:**
  - Native **Twin-Stick-Steuerung** (Hall-Effekt-Sticks), einstellbare Empfindlichkeit, Totzone, optionale **Controller-Zielhilfe** und **Dual-Motor-Rumble**
  - Touch-Buttons blenden sich automatisch aus, sobald eine physische Taste oder ein Stick genutzt wird
  - Automatische GPU-Qualitätswahl (Adreno 730+ startet auf *Hoch*) und dynamische 3D-Skalierung für stabile 60 FPS
- **In-Game-Updater:** Prüft automatisch neue GitHub-Releases, lädt stückweise mit **SHA-256-Prüfung** herunter und aktualisiert sich unter Windows selbst bzw. startet unter Android direkt den System-Installer.
- **6 Cyber-Runner-Skins** mit drei Kopfformen und echten Lauf-, Steh- und Sprungbewegungen, Live-3D-Vorschau im Menü und in der Lobby, dazu **vier Cyberpunk-Musikstücke** und Geräusche aus echten Aufnahmen.

## Waffenarsenal (Gun-Game-Leiter)

| Stufe | Waffe | Typ | Besonderheit |
|---|---|---|---|
| 1 | **Chrome-9** | Pistole | Präzise Puls-Seitenwaffe mit schnellem Nachladen |
| 2 | **Vektor-X** | Maschinenpistole | Hohe Feuerrate für enge Gänge |
| 3 | **Kinetik-12** | Schrotflinte | 7 Projektile pro Schuss, verheerend im Nahkampf |
| 4 | **Helix-AR** | Sturmgewehr | Ausgewogenes Allround-Gewehr mit engem ADS-Visier |
| 5 | **Hyper-Plasma** | Plasmakarabiner | Leuchtende Energiekugeln mit Flächenschaden |
| 6 | **Apex-09** | Scharfschützengewehr | Zielfernrohr mit 6× und 12×, Kopftreffer schalten sofort aus |
| 7 | **Rail-V8** | Railgun | Sofortiger Hochenergie-Strahl mit hoher Durchschlagskraft |
| 8 | **Hydra-RL** | Raketenwerfer | Explosive Cyber-Raketen mit großem Explosionsradius |
| 9 | **Overdrive-Klinge** | Cyber-Klinge *(Finale)* | Bewegungsboost + Kurzstrecken-Energiehieb — Sieg bei Abschuss |

## Steuerung

| Aktion | AYN Thor / Controller | Tastatur & Maus (Windows) |
|---|---|---|
| Bewegen | Linker Stick | `W A S D` / Pfeiltasten |
| Zielen / Umsehen | Rechter Stick *(mit optionaler Zielhilfe)* | Maus |
| Feuern | `RT` (`R2`) | Linke Maustaste |
| Zielen / Zoom (ADS) | `LT` (`L2`) | Rechte Maustaste |
| Springen | `A` oder `LB` (`L1`) | Leertaste |
| Cyber-Dash | `B` oder `L3` | `Umschalt` (`Shift`) |
| Nachladen | `X` | `R` |
| Waffe wechseln *(Deathmatch)* | `RB` (`R1`) oder `Y` | `1`–`9`, `Q` oder Mausrad |
| Vergrößerung im Zielfernrohr | `RB` (`R1`) oder `Y` | `Q` oder Mausrad |
| Scoreboard | `Select` (`Back`) | `Tab` |
| Chat / Schnellnachrichten | Steuerkreuz runter | `T` |
| Pause / Vollbild | `Start` | `Esc` / `F11` |
| Menü-Navigation | Steuerkreuz / Stick, `A` Wählen, `B` Zurück, `LB`/`RB` Skin | Maus oder Pfeiltasten |

## Installieren

- **Windows:** `ChromeProtocol-x.y.z-windows-x86_64.zip` herunterladen, entpacken und `ChromeProtocol.exe` starten. Bei der Windows-Firewall für private Netze erlauben, damit LAN-Lobbys gefunden werden.
- **Android / AYN Thor:** `ChromeProtocol-x.y.z-android.apk` herunterladen, öffnen und Installation aus dieser Quelle erlauben (64-Bit ARM64 mit Vulkan). Auf dem AYN Thor genügt ein Druck auf eine Taste oder einen Stick, um in den reinen Controller-Modus zu wechseln.

## Zusammen spielen

### Im Heimnetz (WLAN / LAN)
1. Alle Geräte ins selbe WLAN bringen.
2. Ein Spieler wählt **Netzwerkspiel → Lobby eröffnen**.
3. Bei den anderen erscheint die Lobby automatisch unter **Gefundene Spiele im LAN** — antippen und beitreten.

### Übers Internet (ohne Server)
1. Der Gastgeber tippt in der Lobby auf **Internet öffnen (UPnP-Einladungscode)**.
2. Den erzeugten 15-stelligen Code an Freunde schicken — diese geben ihn unter **Netzwerkspiel** ein und treten direkt bei.
3. Beim Schließen der Lobby wird die Portfreigabe automatisch wieder zurückgenommen.

## Selbst bauen & testen

Gebaut mit **Godot 4.7.2** (Jolt Physics, Vulkan Forward+ / Mobile) und **Blender 5.2.3**. Alle 3D-Modelle, CC0-PBR-Texturen, Oberflächen, Geräusche und Musikstücke sind direkt im Repository enthalten; Urheber und Lizenzen stehen in [QUELLEN.md](QUELLEN.md).

```bash
python tools/make_assets.py                                  # Icons erzeugen
blender -b --factory-startup -P tools/blender/build_assets.py # Umgebungsmodelle bauen
blender -b -Y --factory-startup -P tools/blender/figur_aufbereiten.py -- SOLDATEN BEWEGUNGEN.glb assets # Figur, Bewegungen und Skins (siehe QUELLEN.md)
blender -b --factory-startup -P tools/blender/waffen_bauen.py -- assets/models rifle # Eine Waffe bauen und Texturen backen
blender -b --factory-startup -P tools/blender/haende_bauen.py -- assets/models # Hände, die jede Waffe umgreifen
python tools/klang.py QUELLORDNER                            # Geräusche und Musik mischen (siehe QUELLEN.md)
tools/build.sh 0.2.0                                         # Windows-ZIP und Android-APK nach build/ bauen
godot --headless --fixed-fps 60 --path . -- --test=all       # Automatisierte Unit-, Regel-, Deathmatch- & Gun-Game-Tests
tests/zuzweit.sh                                             # Netzwerkspiel mit zwei Programmen auf einem Rechner
```

---

<p align="center">Gebaut mit der <a href="https://godotengine.org/license">Godot Engine</a> (MIT-Lizenz) und freien CC0-PBR-Assets von <a href="https://polyhaven.com">Poly Haven</a> (<a href="QUELLEN.md">QUELLEN.md</a>).</p>
