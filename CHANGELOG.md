# Changelog

## 0.4.0 — Butterweiche 120-Hz-Steuerung, diskrete Controller-Zielhilfe, Cyber-Radar & Schießstand

- **Linux:** Das Spiel gibt es jetzt auch für Linux (64 Bit), mit eigenem Updater und gemeinsam spielbar mit Windows und Android.
- **Butterweiches Spielgefühl (120/144 Hz):** 3D-Physik-Interpolation (`physics_interpolation=true`) aktiviert und Kamera-Blicksteuerung auf volle Display-Framerate (`_process`) umgestellt, der Blick folgt jetzt jedem einzelnen Bild ohne Verzögerung. Auf Android / AYN Thor lässt sich jetzt die Ziel-Bildrate zwischen **60, 90 und 120 FPS** wählen.
- **Ausgewogeneres Tempo & Bewegung:** Grundtempo von hektischen 8,6 m/s auf taktische **6,2 m/s** gesenkt, mit sanftem automatischem Vorwärts-Sprint (**7,6 m/s**), ruhigerem Seitwärts-/Rückwärtstempo, geschmeidigerem Dash (**15,8 m/s**), framerate-unabhängiger Beschleunigung und **Jump-Buffering** (0,13 s).
- **Diskrete Controller-Zielhilfe (3 Stufen: Aus / Diskret / Standard):** Sanfte Ziel-Verlangsamung (Aim Friction) über Gegnern + ganz dezente Mitführung **nur bei aktiver Stick-Eingabe** (im Stand bewegt sich die Kamera nie von allein) + feine Dual-Zone-Stick-Kurve (`pow 2.2` innen, Turn-Boost am Anschlag) + leichtes Stick-Smoothing.
- **Optionales Gyro-Feinzielen (AYN Thor / Android):** Beim Gedrückthalten von `LT` (Zielen / Sniper) lässt sich optional der Bewegungssensor mit eigener Empfindlichkeit zuschalten.
- **Cyber-Radar (oben links):** Zeigt kurz Schuss-Pings feindlicher Runner, aktive Pickups und im Gun Game den Führenden ab Stufe 5 (in den Einstellungen umschaltbar).
- **Schießstand direkt aus Waffenschmiede & Einstellungen:** Alle 9 Waffen sofort testen gegen 4 friedliche Ziel-Bots, um Visiere, Module, Empfindlichkeit und Zielhilfe in Ruhe einzustellen.
- **Menschlichere Bots & ruhigerer Multiplayer:** Bots wechseln im Duell sanfter die Strafe-Richtung; entspanntere Client-Reconciliation und weichere Gegner-Interpolation verhindern Mikroruckler im Netzwerkspiel.

## 0.3.0 — Waffenschmiede, Sniper und vier neue Arenen

- **Neue Spielfiguren:** Gepanzerte Cyborgs mit echten Texturen, drei Kopfformen und sechs Skins. Sie laufen, springen und zielen jetzt mit richtigen Bewegungen, die Beine folgen der Laufrichtung und beide Hände halten die Waffe.
- **Neue Waffen:** Pistole, Maschinenpistole, Schrotflinte, Sturmgewehr, Plasmakarabiner, Railgun und Raketenwerfer sind komplett neu gebaut, mit beweglichem Verschluss, Magazin und fein ausgearbeiteten Oberflächen.
- **Scharfschützengewehr Apex-09:** Neue Waffe mit digitalem Zielfernrohr, 6- und 12-facher Vergrößerung. Kopftreffer schalten sofort aus. Auch die Rail-V8 hat jetzt ein Zielfernrohr.
- **Haltung und Rückstoß:** Roboterhände umgreifen jede Waffe wirklich, der Finger drückt den Abzug, beim Nachladen greift die Hand zum Magazin. Der Rückstoß schlägt hart und kommt ohne Zittern zur Ruhe; das Fadenkreuz zeigt immer dorthin, wo der nächste Schuss landet.
- **Treffer-Feedback:** Trefferkreuz, Schadenszahlen, Hinweis auf die Richtung des Angreifers, Funken, Einschusslöcher, Hülsen, Mündungsfeuer und Rumble.
- **Kimme und Korn, Mini- und Holo-Visier:** Fünf Waffen bekommen das Visier deiner Wahl.
- **XP und Stufen:** Kills, Kopftreffer und beendete Matches bringen XP und schalten Neues frei.
- **Waffenschmiede:** Lacke, Leuchtfarben, Visiere und Module für jede Waffe.
- **Sticker:** 16 Motive, frei auf die eigene Figur geklebt und für Mitspieler sichtbar.
- **Vier neue Arenen:** Containerhafen, U-Bahnhof Null, Nachtmarkt und Skyline 88 mit Absturzgefahr. Bots finden jetzt überall ihren Weg.
- **Musik und Klang:** Vier Cyberpunk-Stücke für Menü und Match, alle Geräusche neu aus echten Aufnahmen gemischt.
- **Spiel beenden:** Der Knopf ist jetzt unter Windows und Android im Hauptmenü und im Pausemenü. Mitspieler werden dabei sauber abgemeldet.
- **Netzwerkspiel:** Dash und Nachladen gehen bei Mitspielern nicht mehr verloren, Rail-V8 und Hydra-RL sind nach dem Aufsammeln auch für sie nutzbar, halbautomatische Waffen feuern bei allen gleich. Verlässt der Gastgeber das Match, kehren alle in die Lobby zurück; steigt ein Mitspieler aus, übernimmt ein Bot. Alle Geräte brauchen dieselbe Version.
- **Treffer:** Volltreffer mit Plasma und Rakete machen vollen Schaden, Wände schützen vor Explosionen, ausgeschaltete Runner fangen keine Schüsse mehr ab.
- **Bedienung:** Die Pause hält das Solospiel wirklich an, im Match-Chat lässt sich jeder Buchstabe tippen, die Zielhilfe zieht nicht mehr durch Wände.
- **Arenen:** Alle Startpunkte schauen zur Mitte.

## 0.2.0 — Realistische Grafik-, PBR- & Blender-3D-Überarbeitung

- **Eigene realistische 3D-Modelle (Blender 5.2.3):** Detaillierter taktischer Cyber-Runner mit Ballistikhelm, gewölbtem Visier, Brustpanzer, Magazintaschen & Kampfstiefeln, alle 8 detaillierten 3D-Cyberpunk-Waffen (Optiken, Rails, Läufe, Plasma-Spulen, Railgun-Schienen, Raketenwerfer, Thermo-Katana) sowie Straßenlaternen, 42U-Server-Racks, HVAC-Klimaanlagen und Grav-Sprungfelder.
- **Photorealistische PBR-Materialien & CC0-Props (Poly Haven):** Nasse Asphalt-Texturen mit organischem **Regenpfützen-Shader**, verwitterte Betonwände, Stahl-Laufstege, Frachtcontainer, Nacht-HDRI-Himmel, SSAO, Regenpartikel sowie echte gescannte Betonbarrieren, Militärkisten, Generatoren und Fässer.
- **Atmosphäre & VFX:** Beleuchtete Hochhaus-Skyline, verwitterte Hologramm-Werbetafeln, Straßenlaternen-Lichtkegel, Schockwellen- & Funken-Explosionen sowie neue realistische Hinterhof-3D-Bühne im Hauptmenü.

## 0.1.0 — Erste spielbare Version (Windows & Android / AYN Thor)

- **Spielmodi:** Deathmatch (Kill-Limit & Zeitlimit, Arena-Waffen-Pickups) und Gun Game (8-stufige Waffenleiter bis zur Overdrive-Klinge).
- **Multiplayer:** Plattformübergreifendes ENet-Multiplayer (Windows ↔ Android) mit automatischer LAN-Suche, UPnP-Internet-Einladungscode, Drop-in-Beitritt und Chat inkl. Schnellnachrichten.
- **In-Game-Updater:** GitHub-Release-Prüfung, stückweiser SHA-256-Download, atomarer Windows-Selbsttausch und Android-APK-Installer.
- **AYN Thor & Controller:** Native Twin-Stick-Steuerung, optionale Zielhilfe, Dual-Motor-Rumble, komplette Controller-Menüführung und automatisches Ausblenden der Touch-Tasten.
