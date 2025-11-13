# Y-Axis Offset for Placement

## Overview

You can now adjust the height (Y-axis) of objects when they snap to placement spots using the `placement_y_offset` parameter.

---

## How to Use

### In Chair Inspector (RigidBody3D with grabbable_object.gd):

**Placement Settings:**
- 📏 `Placement Y Offset`: Adjust this value
  - `0.0` = Exact placement spot position (default)
  - `0.5` = 0.5 units higher
  - `1.0` = 1 unit higher
  - `-0.5` = 0.5 units lower

---

## Examples

### Chair Slightly Above Ground
```
Placement Y Offset: 0.1
```
Chair will be 0.1 units above the placement spot position.

### Chair Floating
```
Placement Y Offset: 1.0
```
Chair will be 1 unit above the placement spot.

### Chair Sunken
```
Placement Y Offset: -0.2
```
Chair will be 0.2 units below the placement spot.

---

## Common Use Cases

### 1. Chair on Floor
If your placement spot is at ground level (y=0) but the chair's pivot is at its center:
```
Placement Y Offset: 0.4  (half the chair height)
```

### 2. Object on Table
If placement spot is at table surface but object should sit on top:
```
Placement Y Offset: 0.05  (small lift to prevent z-fighting)
```

### 3. Floating Object (Horror Effect)
For spooky floating objects:
```
Placement Y Offset: 0.5 to 2.0
```

---

## How It Works

```gdscript
# Snap to placement spot position
global_position = placement_spot.global_position

# Apply Y-axis offset
global_position.y += placement_y_offset

# Result: Object is positioned higher/lower than placement spot
```

---

## Setup Example

**Placement Spot (StaticBody3D):**
- Position: `(10, 0, 5)` ← Ground level
- No offset needed here

**Chair (RigidBody3D):**
- Script: `grabbable_object.gd`
- Placement Y Offset: `0.5` ← Chair will be at y = 0.5

**Result:**
- Placement spot at: `(10, 0, 5)`
- Chair snaps to: `(10, 0.5, 5)` ← 0.5 units higher

---

## Finding the Right Offset

### Method 1: Trial and Error
1. Set offset to `0.0`
2. Place object and check if it's too low/high
3. Adjust offset in Inspector
4. Test again until perfect

### Method 2: Measure in Editor
1. Place your object manually where you want it
2. Note the Y position
3. Note the placement spot Y position
4. Offset = Object Y - Placement Spot Y

### Method 3: Use Object Height
If object pivot is at center:
```
Offset = Object Height / 2
```

---

## Tips

✅ **Positive values** = Object goes up
✅ **Negative values** = Object goes down
✅ **Small adjustments** = Use 0.01 to 0.1 for fine-tuning
✅ **Per-object** = Each object can have different offset
✅ **Test in-game** = Always test after adjusting

---

## Multiple Objects Example

```
Chair (RigidBody3D)
  Placement Y Offset: 0.4  ← Chair sits on ground

Book (RigidBody3D)
  Placement Y Offset: 0.05  ← Book sits flat on table

Lamp (RigidBody3D)
  Placement Y Offset: 0.8  ← Lamp base on table surface
```

Each object can have its own offset!

---

## Troubleshooting

### Object too high:
→ Decrease `placement_y_offset` (make it smaller or negative)

### Object sinking into floor:
→ Increase `placement_y_offset` (make it larger)

### Object floating:
→ This might be intentional! If not, decrease offset

### Object at wrong angle:
→ Y-offset only affects height, not rotation
→ Adjust placement spot rotation instead

---

## Technical Details

- **Only affects Y-axis** (vertical position)
- **X and Z unchanged** (horizontal position matches placement spot)
- **Rotation unchanged** (matches placement spot rotation)
- **Applied after snapping** (offset is added to placement spot position)
- **Saved with object** (each object remembers its offset)

---

## Summary

✅ Added `placement_y_offset` parameter
✅ Adjusts height when object snaps
✅ Positive = higher, Negative = lower
✅ Per-object customization
✅ Easy to adjust in Inspector

Set the offset in your Chair's Inspector to position it slightly higher when placed! 🎯
