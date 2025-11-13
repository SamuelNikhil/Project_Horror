# StaticBody3D Placement Spot Update

## What Changed

The placement spot now uses **StaticBody3D** instead of Node3D.

### Benefits:
✅ Can have collision shape (optional)
✅ Acts as the actual static object position
✅ More semantic - represents where static object will be
✅ Can be detected by raycasts if needed
✅ All existing functionality preserved

---

## Updated Setup

### Old Way (Node3D):
```
ChairPlacementSpot (Node3D)
└── Script: placement_spot.gd
```

### New Way (StaticBody3D):
```
ChairPlacementSpot (StaticBody3D)
├── Script: placement_spot.gd
└── CollisionShape3D (Optional - for visualization/detection)
```

---

## How to Update Existing Scenes

### Option 1: Create New Placement Spot
1. Delete old Node3D placement spot
2. Add **StaticBody3D** node
3. Attach `placement_spot.gd` script
4. Position where you want object to go
5. (Optional) Add CollisionShape3D for visualization

### Option 2: Change Node Type in Scene File
1. Open `.tscn` file in text editor
2. Find your placement spot node
3. Change `type="Node3D"` to `type="StaticBody3D"`
4. Save and reopen in Godot

---

## Complete Setup Example

```
GameScene
├── Protagonist (CharacterBody3D)
│   └── Camera3D
│       ├── RayTarget (RayCast3D)
│       └── GrabTarget (Node3D)
├── Chair (RigidBody3D) - grabbable_object.gd
│   ├── CollisionShape3D
│   └── MeshInstance3D
└── ChairPlacementSpot (StaticBody3D) - placement_spot.gd ← CHANGED
    ├── CollisionShape3D (Optional)
    └── [Highlight mesh created automatically]
```

---

## Inspector Settings (Same as Before)

**ChairPlacementSpot (StaticBody3D):**
- Script: `placement_spot.gd`
- 🎨 Highlight Color: `Color(0.2, 1.0, 0.2, 0.6)`
- 📏 Highlight Radius: `1.0`
- 📝 Object Name: `"Chair"`

**Chair (RigidBody3D):**
- Script: `grabbable_object.gd`
- ✅ Has Placement Spot: `true`
- 📍 Placement Spot Path: `../ChairPlacementSpot`
- 📏 Placement Distance Threshold: `1.0`

---

## Optional: Add Collision to Placement Spot

If you want to visualize or detect the placement spot:

1. Add **CollisionShape3D** as child of placement spot
2. Set shape (BoxShape3D, CylinderShape3D, etc.)
3. Size it to match your object
4. Set collision layer/mask appropriately

**Example:**
```
ChairPlacementSpot (StaticBody3D)
├── CollisionShape3D
│   └── Shape: BoxShape3D (size: 0.5, 0.8, 0.5)
└── [Highlight mesh - auto-created]
```

**Note:** The collision won't interfere with placement since the object's collision is disabled while grabbed.

---

## Behavior (Unchanged)

1. **Grab chair** → Highlight appears at StaticBody3D position
2. **Move near StaticBody3D** (within threshold)
3. **Release** → Chair snaps to StaticBody3D's exact position and rotation
4. **Result:**
   - ✅ Chair takes StaticBody3D's transform
   - ✅ Chair becomes static with collision
   - ✅ Cannot be grabbed again
   - ✅ Highlight disappears

---

## Why StaticBody3D?

### Advantages:
- **Semantic clarity** - It's a static body placeholder
- **Collision detection** - Can optionally have collision for editor visualization
- **Raycast detection** - Can be detected by raycasts if needed
- **Consistency** - Matches the final state of the placed object (static)
- **Future features** - Can add trigger areas, detection zones, etc.

### No Disadvantages:
- All Node3D functionality is preserved
- Highlight system works exactly the same
- No performance difference
- Backward compatible with existing code

---

## Testing

Same as before:
1. Run game
2. Look at chair → Left click to grab
3. Green disc appears at **StaticBody3D** position
4. Move near → Left click to release
5. Chair snaps to **StaticBody3D's** exact position
6. ✅ Locked, collision enabled, non-grabbable

---

## Code Changes Summary

**placement_spot.gd:**
```gdscript
# OLD
extends Node3D
class_name PlacementSpot

# NEW
extends StaticBody3D
class_name PlacementSpot
```

**grabbable_object.gd:**
- No changes needed! ✅
- Already works with any Node3D-based class

**protagonist.gd:**
- No changes needed! ✅
- Already compatible

---

## Migration Checklist

- [ ] Update `placement_spot.gd` (already done)
- [ ] Change existing placement spots from Node3D to StaticBody3D
- [ ] (Optional) Add CollisionShape3D for visualization
- [ ] Test grabbing and placing
- [ ] Verify snapping works correctly
- [ ] Confirm collision is enabled after placement

---

## Summary

✅ Placement spots now use **StaticBody3D**
✅ Objects snap to StaticBody3D position
✅ All functionality preserved
✅ Optional collision shapes for visualization
✅ More semantic and future-proof

The system works exactly the same, just with a more appropriate node type!
