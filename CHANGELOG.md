# Changelog

## Unveröffentlicht

- **Neue Spielfiguren:** Gepanzerte Cyborgs mit echten Texturen, drei Kopfformen und sechs Skins. Sie laufen, springen und zielen jetzt mit richtigen Bewegungen, die Beine folgen der Laufrichtung und beide Hände halten die Waffe.
- **Neue Waffenmodelle:** Alle acht Waffen haben detaillierte Modelle mit Visier, Griffstruktur und Leuchtteilen in ihrer Schussfarbe (Urheber in QUELLEN.md).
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
