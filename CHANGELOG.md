# Changelog

## 0.1.0 - 2026-11-18
- Initial playable prototype (movement, camera, dodge, combo combat, lock-on, enemy AI, HUD, test arena, automated tests).

## 0.2.0 - 2026-11-22
- Block, parry, guard break; Shadow Step and Ground Slam abilities with cooldown HUD; 41 tests.
- Open-source setup: MIT license, README, CONTRIBUTING, NOTICE, CI workflow.

## 0.3.0 - 2026-11-22
- Kayn path choice: altar, choice/confirm UI, Shadow Assassin and Rhaast stat profiles, permanent per save, autosave/load (57 tests).

## 0.3.1 - 2026-11-22
- Rock collision fixed (rocks were non-solid), runtime navmesh + NavigationAgent3D enemy pathing, pause menu; 62 tests.

## 0.4.0 - 2026-11-22
- Visual overhaul: procedural terrain, forest, grass, cinematic environment; navmesh from terrain with rock carving.
- Humanoid placeholder models with procedural animation; Husk Brute.
- Synthesized audio, VFX, weapon trail, lock-on marker.
- HUD frames + screen FX overlay; AI character pipeline doc; 74 tests.

## 0.6.0 - 2026-11-24
- Village at the north edge of the arena plateau (`scripts/world/village.gd`): supplied Japanese village pack (tori gate, 4 houses, market stalls with goods, lanterns, fences, red plum trees, crates/barrels, roads) and the Chinese four-corner pavilion (`scripts/world/chinese_pavilion.gd`, scaled from cm, coloured by part role, pillar collision).
- Props get collision from mesh bounds; houses, stalls and trees carve the navmesh; trees/grass keep the village clear.
- Navmesh cell size 0.3 (map and mesh match): removes the "More than 2 edges tried to occupy the same map rasterization space" error and the fragmented navmesh it caused.
- One rock moved out of the village area. 128 headless checks (11 new). Tools: `tests/prop_preview.*`, `tests/village_view.*` (need a display).

## 0.5.0 - 2026-11-24
- Main menu (Czech) is now the start scene: Pokračovat, Nová hra, Načíst hru, Nastavení, Galerie, Autoři, Ukončit hru (with confirmation).
  Key art of the author's Kayn (right), animated mist, embers, ash, falling leaves, pulsing Darkin-arm glow, mouse parallax, fade transitions.
- Three save slots (GameState.slot_info/latest_slot/first_empty_slot); slot 1 keeps the original save file.
- Real settings: window mode, resolution, V-Sync, MSAA, 3D render scale, FPS cap; master/effects/ambience volume (new SFX and Ambience audio buses);
  mouse sensitivity, Y inversion, keyboard/mouse rebinding with conflict swap (gamepad bindings preserved). All persisted in user://settings.cfg.
- Gallery of the supplied concept art, credits screen, UI sounds (ui_move, ui_click).
- Pause menu got a "Main menu" button. Fonts Cinzel and Cormorant Garamond (OFL) added.
- 117 headless checks (43 new for the menu); tests/menu_screenshot.* and tests/menu_flow_check.* for visual and end-to-end checks (need a display).

## 0.7.0 - 2026-11-26
- Darker, grimmer look: dusk sun/sky/ambient, blue-grey fog, stronger contrast, darker rock/pine/grass tints, 8192 shadow atlas with soft shadows.
- Valley basin north of the arena (`TerrainGen`): flat floor around the village, hills rising around it; terrain shader blends dirt along the street and plaza.
- Village rebuilt larger (`village.gd`): tori gate, long street, house rows with fenced yards, market, plaza with pavilion, lantern lights.
- Enterable hall (`village_hall.gd`): walls with collision, door, roof, beams, furniture, banners, brazier fire, hanging lanterns, interior light.
- HUD restyle: gold-framed segmented health/stamina bars with damage trail (`hud_bar.gd`), bottom-centre ability hotbar with drawn icons, cooldown wipe and ready flash (`ability_slot.gd`); control hint fades after 24 s.
- Tests updated for the new layout; added hall, valley and goods checks (135 checks).

## 0.7.1 - 2026-11-26
- Balanced lighting and desaturated village atlas textures (less toy-like).
- Kayn model rebuilt after the concept art (still procedural primitives, same rig/animations): masked face with red eyes, layered silver hair, high red-lined collar, black coat with straps, belt, chain and pendant, spiked steel pauldron, glowing purple demonic arm with claws, buckled boots, long tattered red cape. Preview tool: `tests/character_view.tscn`.

## 0.8.0 - 2026-11-26
- Imported Stylized Nature Free Sampler and Low Poly Chinese Town Free Sample (selected GLBs + licences); `EnvProps` weathers them (desaturated/darkened) at load.
- Forest rebuilt on pack models: two pine silhouettes, dead twisted trees, bare birches, boulders, sandstone, black basalt columns, small stones and glow mushrooms, with colliders (`forest.gd`).
- Village: tea house at the plaza, guardian lions at the gate, lantern post, rice jars.
- Grass: lighter roots + cheap translucency so backlit grass is no longer black.

## 0.9.0 - 2026-11-27
- Healing gourd (R / pad Back): 3 charges, heals 45% over 1 s, only usable in locomotion and below full health; refilled on respawn and by the elder. HUD slot with charge count, rebindable in settings.
- Elder Lin (`village_elder.gd`) on the plaza with a Czech dialogue (`dialogue_box.gd`, G to advance); finishing it refills the gourd.
- Czech text for HUD hints, death/pause screens, altar prompt, path-choice screen and path profiles.
- Tests: 147 checks (gourd, elder, dialogue).

## 1.0.0 - 2026-11-30
- Boss "Strážce brány" (`scripts/ai/boss.gd`, `scenes/enemies/boss.tscn`): armoured giant with spiked club. Phase 1 heavy combos; phase 2 below 50% health is faster, glows violet and uses a ground slam every third attack with a red warning disc (jump or leave the ring).
- `BossEncounter` at the valley gate: Czech intro dialogue, boss wakes after it; defeat is saved (`GameState.boss_defeated`), refills the gourd and plays an outro. Elder Lin has different lines afterwards.
- HUD: boss health bar at the top and a "STRÁŽCE PORAŽEN" banner.
- Tests: 159 checks (encounter, dormant intro, phase switch, slam hit/avoid, defeat save). Preview tool: `tests/boss_view.tscn`.

## 1.0.1 - 2026-12-05
- Characters reduced to plain blockouts at true scale (`SIMPLE_MODELS` in tools/build_scenes.gd; the detailed dress-up code stays and can be switched back): player 1.84 m, Husk 1.7-1.9 m, boss 3.5 m. Rig, animations and hitboxes unchanged. New scale tests (162 checks).

## 1.0.2 - 2026-12-05
- Removed the healing gourd on request (R key, HUD slot, rebinding entry, charges, sound, tests). Elder Lin's last line and the boss victory no longer mention it.

## 1.1.0 - 2026-12-05
- Controls: WASD move, Q / E / C abilities, X ultimate (all rebindable; gamepad LT / RT for C / X).
- New ability C "Vír kosy" (Scythe Whirl): 360 degree spin, radius 3.8, 25 stamina, 8 s cooldown.
- New ultimate X "Temný příliv" (Dark Tide): radius 10, 90 damage, 120 poise damage, invulnerable during the cast. Charges by dealing damage (0.5 per point) and slowly over time (0.6/s); resets on death. HUD slot shows the charge.
- HUD: four ability slots with new icons; Czech ability names.
- Tests: 169 checks (key bindings, whirl 360 degrees, ultimate gating/invulnerability/damage/charging).

## 1.2.0 - 2026-12-05
- Abilities reworked to follow the *mechanics* of Kayn from League of Legends (fan-made, own Czech names, no Riot assets or text):
  - Q Žnoucí sek: dash with i-frames hitting what you pass through, then a closing spin around you with bonus damage of 4 % of target max health.
  - E Dosah čepele: delayed long line in front with a violet telegraph; slows (fading) what it hits. Rhaast: also launches and staggers; Shadow Assassin: 30 % longer.
  - C Stínový krok: 3 s of +35 % speed, ghosted (no collision with enemies). Shadow Assassin: 3.5 s and +50 % speed; Rhaast: regenerates 4 %/s. Does NOT phase through walls (not implemented).
  - X Temné pronikání: target = locked enemy or nearest within 16 m; you vanish inside it (untargetable) for 1.8 s (press X again after 0.5 s to surface early), then burst out for 110 + 12 % max health. Rhaast heals 40 % of it, Shadow Assassin refreshes Q and E. 40 s cooldown; nothing happens without a target.
  - Removed the charge-based ultimate and the Whirl added in 1.1.0.
- Enemies can be slowed (`Enemy.apply_slow`).
- Tests: 171 checks.

## 1.2.1 - 2026-12-05
- Ability slots now show the remaining cooldown in seconds on top of the clockwise wipe (one decimal below 10 s).
- Tests: every ability (Q/E/C/X) has a positive cooldown, it goes on cooldown when cast, counts down to zero and is mirrored by its HUD slot. 184 checks.
- `tests/screenshot.gd` got `SHOT_COOLDOWN=1` to render the HUD with all abilities cooling down.

## 1.3.0 - 2026-12-05
- Shadow Step (C) now walks through buildings, trees and rocks like Kayn's terrain walk in LoL. New physics layer 6 `solid_props` (`PhysLayers`, `scripts/core/phys_layers.gd`): village, hall, pavilion, forest/rock colliders and the elder moved to it; terrain, cliffs and the map-edge walls stay on layer 1 and remain solid.
- Safety: if the effect ends while you are inside a prop it keeps going (max 2.5 s, walk out), then you are put back on the last clear position. You cannot get stuck.
- Enemies and the camera arm still collide with props (masks updated, scenes rebuilt); tests that used the old world-only ray mask now use world + props.
- Tests: 211 checks (wall blocks normally, Shadow Step walks through, no-end inside wall, grace fallback, layers of terrain/edge/props).

## 1.3.1 - 2026-12-05
- **Bug fix (since 1.1.0):** abilities with an area or line effect (Q closing spin, E line, earlier Ground Slam/Whirl) re-triggered every frame after their active window, so Blade's Reach hit about 20 times (672 damage instead of 32) and the sound, shake and ring repeated. The swing effects now fire once per attack (`_attack_swing_fired`). Ordinary light and heavy attacks were not affected. Regression tests: E damages exactly once, E and Q draw exactly one strip.
- With the real numbers in effect the abilities were weaker than the basic heavy attack, so: Q dash hit 24 -> 38 (closing spin 80 % of that + 4 % max health), E 32 -> 60. X unchanged (110 + 12 % max health). These are my estimates, not tuned by playing.
- Ability effects: Q leaves a violet streak along the dash and a violet closing ring, E draws a violet strip as long and wide as its hit line plus sparks at the tip, C leaves a dark smoke trail while moving, X shows violet wisps on the target while you are inside and a violet burst when you surface (`Vfx.strip`, `Vfx.shadow_puff`, `Vfx.aura`). Seen only in xvfb stills, not in motion.
- `tests/screenshot.gd`: `SHOT_ABILITY`, `SHOT_WAIT`, `SHOT_VFX=strip`. Tests: 218 checks.
