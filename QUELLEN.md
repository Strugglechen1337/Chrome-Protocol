# Quellen und Lizenzen

**Chrome Protocol** verwendet freie CC0-PBR-Texturen, HDRIs und 3D-Props von [Poly Haven](https://polyhaven.com), eine freie Spielfigur sowie freie Musik und Tonaufnahmen. Waffen, Hände, Sticker, Straßenlaternen, Server-Racks, Klimaanlagen und Sprungfelder sind eigens für das Spiel gebaut (`tools/blender`).

## Oberflächen, Himmel & Props: CC0 (Poly Haven)

- **PBR-Materialien:** `asphalt_04`, `concrete_floor_worn_001`, `concrete_wall_003`, `metal_plate_02`, `corrugated_iron_02`, `container_side`
- **HDRI-Nachthimmel:** `rogland_moonlit_night`
- **3D-Modelle:** `concrete_road_barrier_02`, `old_military_crate`, `portable_generator`, `Barrel_01`

## Spielfiguren und Bewegungen: CC0

- **Figur:** [Sci-fi soldier](https://opengameart.org/content/sci-fi-soldier) von Irondust (OpenGameArt). Texturen verkleinert und für die acht Skins umgefärbt.
- **Bewegungen:** [Universal Animation Library](https://opengameart.org/content/universal-animation-library) von [Quaternius](https://quaternius.com). Auf das Skelett der Figur übertragen, Arme an die Waffen angepasst (`tools/blender/figur_aufbereiten.py`).

## Klinge: CC0 (Mint)

Overdrive-Klinge: [Sci-Fi Energy Sword](https://mint.gg/free-3d-models/sci-fi-energy-sword), von [Mint](https://mint.gg) mit dem Mint Modeler (KI) erzeugt, auf Spielmaße gebracht.

Alle anderen Waffen entstehen aus `tools/blender/waffen_bauen.py` und `waffen_formen.py`, die Hände aus `haende_bauen.py`.

## Musik: CC0

Alle Stücke stammen von [OpenGameArt](https://opengameart.org), in Lautstärke und Schleife angepasst.

| Im Spiel | Stück |
|---|---|
| Menü | „Dark City“ von cinameng |
| Match | „Open Warfare“ von Ruskerdax |
| Match | „Cybersecutor“ von ShggothSlave |
| Match | „Claimed by the Void“ von vitalezzz |

## Geräusche: CC0

Ebenfalls von [OpenGameArt](https://opengameart.org), im Spiel mit gerechneten Klängen neu gemischt (`tools/klang.py`):

- The Free Firearm Sound Library, aufgenommen von Ben Jaszczak, Brian Nelson, Kevin Heras und Matthew Nanney
- rubberduck: Metall-, Bruch- und Knallgeräusche
- Joth: Explosion
- theMinesAreShakin: Raketenstart

## Engine

- [Godot Engine 4.7](https://godotengine.org/license) (MIT-Lizenz)

## Sprachansagen

„Old-school arena FPS announcer voice lines“ von **jkerman**, [Freesound](https://freesound.org/people/jkerman/sounds/718360/), Lizenz [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Änderungen: in einzelne Ansagen geschnitten, ein- und ausgeblendet, Lautheit angeglichen (`tools/stimme.py`).
