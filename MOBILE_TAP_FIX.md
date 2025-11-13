# Mobile Tap System Fix

## Issues Fixed

### 1. Object Dropping During Camera Movement ✅
**Problem:** Object was dropping when moving the camera on mobile
**Cause:** Camera drag touches were being counted as taps
**Solution:** Added tap vs drag detection with movement threshold

### 2. Interact Button Interference ✅
**Problem:** Interact button was still triggering Input.action_press("interact")
**Cause:** mobileInputs was simulating keyboard input
**Solution:** Removed Input action simulation, only emit signal for doors/switches

---

## How It Works Now

### Mobile Tap Detection

**Tap vs Drag Logic:**
```gdscript
1. Touch starts → Record position
2. Touch moves → Check distance moved
3. If moved > 20 pixels → Mark as drag (camera movement)
4. Touch ends → If NOT dragged → Count as tap
```

**Tap Counting:**
```gdscript
- Single tap → Wait 0.3s
  - If no second tap → Grab object
  - If second tap → Double tap detected
- Double tap → Place/drop object
```

---

## Code Changes

### protagonist.gd

**Added Variables:**
```gdscript
var mobile_touch_start_pos: Vector2 = Vector2.ZERO
var mobile_touch_moved: bool = false
var mobile_drag_threshold: float = 20.0  # Pixels
```

**Touch Detection:**
```gdscript
if event is InputEventScreenTouch:
    if event.pressed:
        # Record start position
        mobile_touch_start_pos = event.position
        mobile_touch_moved = false
    else:
        # Check if tap (not drag)
        if not mobile_touch_moved:
            mobile_tap_count += 1
            # Handle double tap
            if mobile_tap_count == 2:
                if is_holding_object:
                    release_object()

elif event is InputEventScreenDrag:
    # Track movement
    var distance = event.position.distance_to(mobile_touch_start_pos)
    if distance > mobile_drag_threshold:
        mobile_touch_moved = true
```

### mobileInputs.gd

**Before:**
```gdscript
func _trigger_interact_action():
    if not Input.is_action_pressed("interact"):
        Input.action_press("interact")
        call_deferred("_release_interact_action")
    interact_pressed.emit()

func _release_interact_action():
    if Input.is_action_pressed("interact"):
        Input.action_release("interact")
```

**After:**
```gdscript
func _trigger_interact_action():
    # Only emit signal for doors/switches, NOT for objects
    interact_pressed.emit()
```

---

## Testing

### Test 1: Grab Object
1. Look at object
2. **Tap** on center screen
3. ✅ Object should be grabbed
4. Move camera around
5. ✅ Object should stay held

### Test 2: Camera Movement
1. Hold object
2. **Drag** on center screen to move camera
3. ✅ Object should NOT drop
4. ✅ Camera should rotate

### Test 3: Place Object
1. Hold object
2. **Double-tap** on center screen
3. ✅ Object should be placed/dropped

### Test 4: Interact Button
1. Press interact button
2. ✅ Should NOT affect held object
3. ✅ Should only work for doors/switches

---

## Key Points

✅ **Tap** = Touch down + Touch up with < 20 pixels movement
✅ **Drag** = Touch down + Move > 20 pixels + Touch up
✅ **Single tap** = Grab object (after 0.3s timeout)
✅ **Double tap** = Place object (immediate)
✅ **Interact button** = Doors/switches only (NOT objects)

---

## Thresholds (Adjustable)

```gdscript
mobile_double_tap_threshold: float = 0.3  # Time window for double tap
mobile_drag_threshold: float = 20.0       # Pixels to consider drag
```

**To adjust:**
- Increase `mobile_double_tap_threshold` for slower double-tap timing
- Decrease `mobile_drag_threshold` for more sensitive drag detection

---

## Summary

The mobile tap system now correctly:
1. ✅ Distinguishes taps from drags
2. ✅ Keeps object held during camera movement
3. ✅ Only drops on double-tap
4. ✅ Interact button doesn't interfere with objects
5. ✅ Works smoothly with multi-touch UI

Camera drag and object interaction are now completely independent! 🎯
