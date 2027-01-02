# Overworld characters

The controllable player is `scenes/characters/player.tscn`. Open that scene to
see the sprite, collision capsule, and camera. Select **CollisionShape2D** to
drag or resize the capsule. Runtime code does not reset those node settings.

`scenes/characters/character.tscn` is the reusable base. It has:

- **AnimatedSprite2D** with saved SpriteFrames
- **CollisionShape2D**

`player.tscn` inherits that base and adds the player script plus **Camera2D**.
Maps, Quick Test, and the forest overworld instance `player.tscn` at runtime.
If a map already has a child named `Player`, the host leaves that instance alone.

## Fine-tune the player

1. Open `scenes/characters/player.tscn`.
2. Select **CollisionShape2D**.
3. Move or resize the capsule against the sprite.
4. Save the scene.

Leave the sprite at `(0, -24)` with scale `3` unless the new art needs a
different offset. The current capsule is radius `9`, height `18`, at `(0, 2)`.

## Make a new character

The idle and walk sheets use the same 8-direction layout:

| Row | Direction |
| --- | --- |
| 0 | up-left |
| 1 | left |
| 2 | down-left |
| 3 | down |
| 4 | down-right |
| 5 | right |
| 6 | up-right |
| 7 | up |

1. Duplicate `scenes/characters/character.tscn`, or duplicate `player.tscn` if
   the new character should walk with the same controls and camera.
2. Open the copy.
3. Select the root node.
4. In the Inspector, assign **Idle Sheet** and **Walk Sheet**.
5. Set **Frame Size**, **Idle Frame Count**, and **Walk Frame Count** if the
   new sheets differ from the player (`64`, `12`, and `8`).
6. The editor rebuilds SpriteFrames from those properties. Save the scene.
7. Adjust **CollisionShape2D** for the new sprite.

You can also assign a SpriteFrames resource directly on **AnimatedSprite2D**.
The player resource is `assets/characters/player_sprite_frames.tres`. Duplicate
that file if you want to edit frames by hand.

`scripts/character.gd` only plays idle and walk animations. `scripts/player.gd`
adds movement, facing, camera limits from the map, and `set_movement_enabled`.
