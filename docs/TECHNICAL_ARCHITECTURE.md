# Technical Architecture
- Autoloads: Settings (input/config), GameState (campaign state, Kayn path lock).
- Player (CharacterBody3D, state machine LOCOMOTION/ATTACK/DODGE/STAGGER/DEAD) + CameraRig (separate top-level node).
- Combat: HealthComponent (health/poise/i-frames) + Hitbox (Area3D, polled). Layers: 1 world (terrain, cliffs, map-edge walls), 2 player, 3 enemy, 4/5 hitboxes, 6 solid_props (buildings, trees, rocks, hall, elder; constants in scripts/core/phys_layers.gd). Shadow Step drops layers 3 and 6 from the player mask so it walks through props but never through terrain or the map edge.
- Enemy: state machine with telegraphed attacks. Levels: scenes/levels. Tests: tests/.
