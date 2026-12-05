class_name PhysLayers
extends RefCounted
## Physics layer bits shared by the code (names match project.godot layer_names).
## PROPS = buildings, trees, rocks, the hall and the elder. Terrain, cliffs and the map-edge walls stay on WORLD,
## so Shadow Step (C) can phase through PROPS but never leaves the map.

const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const PROPS := 32

const PLAYER_MASK := WORLD | ENEMY | PROPS
const ENEMY_MASK := WORLD | PLAYER | ENEMY | PROPS
const GHOST_MASK := WORLD            ## Shadow Step: no enemies, no props
const CAMERA_MASK := WORLD | PROPS
