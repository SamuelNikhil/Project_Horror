# Grab and Place System Setup Guide

## Overview
This system allows players to grab and place objects like chairs in specific locations using raycast detection.

## How It Works
- **PC**: Left click to grab/release objects
- **Mobile**: Tap interact button to grab/release objects
- Objects snap to placement spots when released nearby
- Visual feedback when hovering over grabbable objects

---

## Setting Up a Grabbable Chair

### Step 1: Prepare the Chair Object

1. Add your chair model to the scene as a **RigidBody3D** node
2. Add a **CollisionShape3D** as a child with appropriate shape
3. Attach the `grabbable_object.gd` script to the RigidBody3D
4. Configure the chair in the Inspector:

```
Chair (RigidBody3D)
├── Script: res://scripts/grabbable_object.gd
├── CollisionShape3D (BoxShape3D or ConvexPolygonShape3D)
└── MeshInstance3D (your chair model)
```

### Step 2: Create a Placement Spot

1. Add a **Node3D** to your scene where you want the chair to be placed
2. Attach the `placement_spot.gd` script to it
3. Position it exactly where the chair should go
4. Name it something like "ChairPlacementSpot"

```
ChairPlacementSpot (Node3D)
└── Script: res://scripts/placement_spot.gd
```

### Step 3: Link Chair to Placement Spot

In the Chair's Inspector (RigidBody3D with grabbable_object.gd):

**Placement Settings:**
- ✅ `Has Placement Spot`: **true**
- 📍 `Placement Spot Path`: Set to your placement spot node path
  - Example: `../ChairPlacementSpot` or `/root/GameScene/ChairPlacementSpot`
- 📏 `Placement Distance Threshold`: **1.0** (how close to snap)

**Grab Settings:**
- 🎯 `Grab Distance`: **2.5** (max distance to grab from)
- 📦 `Hold Distance`: **1.5** (distance from camera when held)
- 🔄 `Smooth Follow Speed`: **15.0** (how smoothly it follows)

### Step 4: Set Collision Layers (Important!)

For the Chair RigidBody3D:
- **Layer**: Set to layer 1 (or your objects layer)
- **Mask**: Set appropriate collision mask

For the Protagonist's RayTarget:
- Already configured to detect layer 1

---

## Example Scene Structure

```
GameScene
├── Protagonist (CharacterBody3D)
│   ├── Camera3D
│   │   ├── RayTarget (RayCast3D) - detects grabbable objects
│   │   └── GrabTarget (Node3D) - where objects attach when grabbed
│   └── Model
├── Chair (RigidBody3D) - grabbable_object.gd
│   ├── CollisionShape3D
│   └── MeshInstance3D
└── ChairPlacementSpot (Node3D) - placement_spot.gd
```

---

## Testing the System

1. Run the game
2. Look at the chair (within 3 units distance)
3. **PC**: Left click to grab
4. Move the chair near the placement spot
5. **PC**: Left click again to release
6. If close enough, it will snap to the placement spot
7. Console will print: "Object placed correctly!"

---

## Troubleshooting

### Chair doesn't get detected:
- Check collision layers/masks
- Ensure RayTarget is enabled
- Verify chair has `grabbable_object.gd` script
- Check grab distance in protagonist settings

### Chair doesn't snap to placement spot:
- Verify `has_placement_spot` is checked
- Check `placement_spot_path` is correct
- Adjust `placement_distance_threshold`
- Ensure placement spot exists in scene

### Chair falls through floor when released:
- Check chair's collision shape
- Verify floor has proper collision
- Adjust chair's mass and physics properties

---

## Adding More Grabbable Objects

To add more objects (books, boxes, etc.):

1. Create RigidBody3D with model and collision
2. Attach `grabbable_object.gd` script
3. (Optional) Create placement spot with `placement_spot.gd`
4. Link them together via `placement_spot_path`

Objects without placement spots can still be grabbed and moved freely!

---

## Script Files Created

- ✅ `scripts/grabbable_object.gd` - Main grabbable object script
- ✅ `scripts/placement_spot.gd` - Placement marker script
- ✅ `scripts/protagonist.gd` - Updated with grab system

## Input Actions Used

- `grab` - Left mouse button (PC)
- `interact` - E key (can be mapped to mobile button)
