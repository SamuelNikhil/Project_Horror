# Quick Setup - Grab and Place System

## 3-Step Setup

### 1️⃣ Chair (RigidBody3D)
```
Add Script: grabbable_object.gd
Set in Inspector:
  ✅ Has Placement Spot = true
  📍 Placement Spot Path = ../ChairPlacementSpot
  📏 Placement Distance Threshold = 1.0
```

### 2️⃣ Placement Spot (Node3D)
```
Add Script: placement_spot.gd
Position: Where you want chair to go
Set in Inspector:
  🎨 Highlight Color = Green (default)
  📏 Highlight Radius = 1.0
```

### 3️⃣ Test
```
Run game → Look at chair → Left click to grab
→ Green disc appears → Move near spot → Left click to release
→ Chair snaps and locks → Cannot grab again ✓
```

---

## What Happens When Placed

✅ Snaps to exact position and rotation
✅ Collision enabled (acts like static object)
✅ Completely frozen (no physics)
✅ Cannot be grabbed again
✅ Highlight disappears

---

## Controls

**PC:** Left Click = Grab/Release
**Mobile:** Interact Button (E) = Grab/Release

---

## Console Output (Success)

```
✓ Chair placed correctly and locked!
  - Position: Vector3(x, y, z)
  - Collision: ENABLED
  - Grabbable: NO
```

---

## Common Issues

**Chair doesn't snap:**
→ Too far from spot (increase threshold or get closer)

**Can still grab after placing:**
→ Check console for "placed correctly" message

**No green highlight:**
→ Verify placement_spot_path is correct

---

## Files

- `grabbable_object.gd` → Attach to chair
- `placement_spot.gd` → Attach to placement marker
- `protagonist.gd` → Already updated

Done! 🎉
