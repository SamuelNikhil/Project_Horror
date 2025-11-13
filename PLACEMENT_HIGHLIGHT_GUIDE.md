# Placement Spot Highlight System

## Overview
When you grab an object, a glowing green disc appears at the placement spot to guide you where to place it.

## Features
- ✨ **Pulsing glow effect** - The highlight pulses to draw attention
- 🎨 **Customizable color** - Change the highlight color per placement spot
- 📏 **Adjustable size** - Set the radius to match your object size
- 🔄 **Auto show/hide** - Appears when object is grabbed, disappears when released

---

## How It Works

### When You Grab an Object:
1. The placement spot highlight **automatically appears**
2. A glowing green disc shows exactly where to place the object
3. The disc **pulses** to make it easy to see

### When You Release:
- The highlight **disappears** automatically
- If you're close enough, the object snaps to the spot

---

## Setup Instructions

### Step 1: Create Placement Spot Node

1. Add a **Node3D** to your scene
2. Attach the `placement_spot.gd` script
3. Position it where you want the object to go
4. Name it (e.g., "ChairPlacementSpot")

### Step 2: Configure Highlight Appearance

In the PlacementSpot Inspector:

**Highlight Settings:**
- 🎨 `Highlight Color`: Color(0.2, 1.0, 0.2, 0.6) - Green glow (RGBA)
- 📏 `Highlight Radius`: 1.0 - Size of the glowing disc
- 📝 `Object Name`: "Chair" - Optional label

### Step 3: Link to Grabbable Object

In your Chair (RigidBody3D with grabbable_object.gd):

**Placement Settings:**
- ✅ `Has Placement Spot`: **true**
- 📍 `Placement Spot Path`: Path to your PlacementSpot node
  - Example: `../ChairPlacementSpot`

---

## Customization Examples

### Red Highlight for Important Objects
```gdscript
Highlight Color: Color(1.0, 0.2, 0.2, 0.6)  # Red
```

### Blue Highlight for Water Objects
```gdscript
Highlight Color: Color(0.2, 0.5, 1.0, 0.6)  # Blue
```

### Larger Highlight for Big Objects
```gdscript
Highlight Radius: 2.0  # Bigger disc
```

### Smaller Highlight for Small Objects
```gdscript
Highlight Radius: 0.5  # Smaller disc
```

---

## Visual Effects

The highlight has these automatic effects:

1. **Pulsing Scale** - Grows and shrinks smoothly (20% size variation)
2. **Pulsing Glow** - Emission intensity varies (2.0 to 3.5)
3. **Additive Blending** - Glows brightly even in dark areas
4. **Double-sided** - Visible from any angle

---

## Scene Structure Example

```
GameScene
├── Chair (RigidBody3D) - grabbable_object.gd
│   └── [has_placement_spot = true]
│   └── [placement_spot_path = "../ChairPlacementSpot"]
└── ChairPlacementSpot (Node3D) - placement_spot.gd
    └── [highlight_color = green]
    └── [highlight_radius = 1.0]
    └── [Automatically creates highlight mesh on _ready()]
```

---

## Testing

1. Run the game
2. Look at the chair and **grab it** (left click)
3. **Green glowing disc appears** at the placement spot
4. Move the chair near the spot
5. **Release** (left click) - highlight disappears
6. Chair snaps to position if close enough

---

## Troubleshooting

### Highlight doesn't appear:
- Check that placement_spot uses `placement_spot.gd` script
- Verify `placement_spot_path` is correct in grabbable object
- Ensure placement spot is in the scene (not deleted)

### Highlight is too dim:
- Increase alpha in `highlight_color` (4th value)
- Check your scene lighting
- The highlight uses emission, so it should glow

### Highlight is wrong size:
- Adjust `highlight_radius` in PlacementSpot Inspector
- Default is 1.0, try 0.5 for small objects, 2.0 for large

### Highlight stays visible:
- Make sure you're calling `release()` properly
- Check that `hide_highlight()` is being called

---

## Performance Notes

- Each placement spot creates one MeshInstance3D
- Very lightweight (simple cylinder mesh)
- Only processes when highlighting (pulsing effect)
- No performance impact when not visible

---

## Files Updated

- ✅ `placement_spot.gd` - Added highlight mesh creation and animation
- ✅ `grabbable_object.gd` - Added show/hide highlight calls
