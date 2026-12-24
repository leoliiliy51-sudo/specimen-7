# Credits

## Story, art and characters
leoliiliy51-sudo

## Music

| In game (assets/audio/) | Track | Used for |
| --- | --- | --- |
| bgm_title.ogg | Operating room (original) | Title screen |
| bgm_rete.ogg | "Darkest Child" | No. 7's scenes, his diary |
| bgm_lab.ogg | "Ossuary 6 - Air" | The institute, B2 by day |
| bgm_dread.ogg | "Oppressive Gloom" | Night ward, the study, Graves, the camera in 707 |
| bgm_seth.ogg | "Folk Round" | Seth, the Miracle Elixir Show |
| bgm_harbour.ogg | "Duet Musette" | Dinner with Seth at the harbour |
| bgm_lullaby.ogg | Six-note music box lullaby (original) | Room 707, the night visit |

"Darkest Child", "Ossuary 6 - Air", "Oppressive Gloom", "Folk Round", "Duet Musette"
Kevin MacLeod (incompetech.com)
Licensed under Creative Commons: By Attribution 4.0 License
http://creativecommons.org/licenses/by/4.0/

| bgm_flutter.ogg (not in this repository) | "Flutter" by かずち (Kazuchi), OpenTracks (formerly DOVA-SYNDROME), https://opentracks.com/ko/bgm/detail/1548 | Meeting No. 7 at the glass |
| bgm_room.ogg (not in this repository) | "Slowly,gently,night" by 蒲鉾さちこ (Kamaboko Sachiko), OpenTracks | The lodging room |

"Flutter" and "Slowly,gently,night" are used under OpenTracks' terms, which allow use
inside a work but not redistribution of the file, so they live in a private repository
and are added at build time; without them the game plays "Darkest Child" and the
original lullaby in their place.

The game copies are re-encoded (Ogg Vorbis, music at q2 and mono ambience at q3, loudness-levelled to -16 LUFS, leading and
trailing silence trimmed); the music itself is unchanged.

Original to this game, synthesized with no third-party audio:
- bgm_lullaby: tools/asset_pipeline/make_lullaby.py
- bgm_machine (WARDEN's registration terminal at the start): tools/asset_pipeline/make_machine.py
- bgm_title (patient monitor at 41 bpm, ventilator, operating lights, a faint six-note tune):
  tools/asset_pipeline/make_operating_room.py

## Sound effects
All original, synthesized by tools/asset_pipeline/make_sfx.py: interface clicks (ui_*),
wrist terminal, security gate, lift, Seth's watches (single tick, tick backwards, a
waistcoat full, looping), music box winding and Seth's music box (the six-note tune),
journal page and pen, heartbeat, glitch.

## Background photographs
From Pixabay, used under the Pixabay Content License (https://pixabay.com/service/license-summary/),
resized to 1920×1080; the restaurant's brand posters, coaster and label are blurred:
bg_elevator, bg_b2_corridor, bg_tram_stop, bg_pier_restaurant, bg_harbor_night, bg_cafeteria.

## Fonts
Nanum Myeongjo, Shippori Mincho, Noto Serif SC (subset, for Simplified Chinese), Cormorant
Garamond, DM Sans, Anonymous Pro: SIL Open Font License 1.1 (see assets/fonts/OFL_*.txt).
