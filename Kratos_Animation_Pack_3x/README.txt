KRATOS — 3x nearest-neighbor animation pack
All 77 frames from the prior pack are preserved, including weapons and effects. Every source pixel is enlarged into a 3 x 3 block; no artwork was regenerated. Original compressed-image edge artifacts remain. Existing approximate body-pivot alignment and authored vertical jump movement are retained.

Godot slicing: Horizontal = frame count; Vertical = 1; Size = 640 x 448; Separation = 0,0; Offset = 0,0. Texture filter = Nearest. Set AnimatedSprite2D scale = (1,1) for full 3x size, adjust gameplay collision as needed.
Body pivot approximately (224,376) from top left of each cell. For a centered AnimatedSprite2D, use Offset (96,-152) facing right; when using flip_h, mirror the X offset to -96 to maintain the pivot. Alternatively configure centered=false and set position/offset appropriately with directional mirroring. All frame canvases are transparent RGBA. Stand and guard are single frames. Walk loops; attacks and hit reactions should not loop. Original art license is not verified; check permission before distributing.

Files and frames:
stand.png: 1
guard.png: 1
walk.png: 8
jump.png: 7
get_hit.png: 7
blades_attack.png: 4
blades_special.png: 5
purple_blades_attack.png: 4
purple_blades_special.png: 5
gauntlet_attack.png: 4
gauntlet_special.png: 4
weapon_transition.png: 3
spear_attack.png: 8
shield_attack.png: 7
sword_attack.png: 5
sword_effect.png: 1
ultimate_action.png: 3
