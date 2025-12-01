# Debug Save/Load System - Project Horror

A comprehensive save/load system designed to speed up development and debugging by allowing instant jumps to any task checkpoint.

## Quick Start

### 1. Setup (One-time)

1. Add `DebugSaveLoader` node to your GameScene:
   - Right-click on GameScene → Add Child Node
   - Search for "DebugSaveLoader" (or manually attach `debug_save_loader.gd`)
   - Name it "DebugSaveLoader"

2. The system will automatically find SaveManager and create task checkpoints

### 2. Creating Checkpoints

#### Method A: Console Commands (Recommended for Setup)
```
# Save checkpoint for a specific task (while at that task)
get_node('/root/GameScene/DebugSaveLoader').save_task_checkpoint(0)

# Save ALL task checkpoints at once
get_node('/root/GameScene/DebugSaveLoader').save_all_task_checkpoints()

# List all available checkpoints
get_node('/root/GameScene/DebugSaveLoader').print_checkpoint_info()
```

#### Method B: Debug Menu (In-Game)
1. Press **F2** to toggle debug menu
2. Click "Task X" buttons to load checkpoints
3. Checkpoints must be created first via console

### 3. Loading Checkpoints

#### Method A: Debug Menu (Easiest)
1. Press **F2** to open debug menu
2. Click any "Task X" button to instantly jump to that task
3. All game state is restored (position, objects, task progress, etc.)

#### Method B: Console Commands
```
# Load a specific task checkpoint
get_node('/root/GameScene/DebugSaveLoader').load_task_checkpoint(2)

# List available checkpoints
get_node('/root/GameScene/DebugSaveLoader').list_available_checkpoints()
```

## Features

### What Gets Saved
- **Task Progress**: Current task index
- **Player State**: Position, rotation, camera angles
- **Object States**: All grabbable objects (position, placement status, visibility)
- **Light Switches**: Bulb placement status
- **Environment**: Vignette color, hotdog visibility
- **UI State**: All visual elements

### What Doesn't Get Saved (By Design)
- Timers and animations (restart on load)
- Audio state (restarts)
- Cutscene progress (resets)

## Console Commands Reference

### Save Operations
```gdscript
# Save checkpoint for task 0
get_node('/root/GameScene/DebugSaveLoader').save_task_checkpoint(0)

# Save all tasks (creates task_0.tres through task_6.tres)
get_node('/root/GameScene/DebugSaveLoader').save_all_task_checkpoints()
```

### Load Operations
```gdscript
# Load checkpoint for task 2
get_node('/root/GameScene/DebugSaveLoader').load_task_checkpoint(2)

# Load checkpoint for task 5
get_node('/root/GameScene/DebugSaveLoader').load_task_checkpoint(5)
```

### Information Commands
```gdscript
# List all available checkpoints
get_node('/root/GameScene/DebugSaveLoader').list_available_checkpoints()

# Print detailed checkpoint info (names and sizes)
get_node('/root/GameScene/DebugSaveLoader').print_checkpoint_info()

# Get size of a specific checkpoint
get_node('/root/GameScene/DebugSaveLoader').get_checkpoint_size(3)
```

### Cleanup Commands
```gdscript
# Delete a specific checkpoint
get_node('/root/GameScene/DebugSaveLoader').delete_task_checkpoint(2)

# Delete ALL checkpoints
get_node('/root/GameScene/DebugSaveLoader').delete_all_checkpoints()
```

## Workflow Example

### Scenario: Debugging Task 3 (Phone Task)

1. **First Time Setup:**
   ```
   # Play through game to task 3
   # When at task 3, run in console:
   get_node('/root/GameScene/DebugSaveLoader').save_task_checkpoint(3)
   ```

2. **Debugging:**
   - Make code changes
   - Reload scene
   - Press F2 to open debug menu
   - Click "Task 3" button
   - Instantly at task 3 state
   - Test your changes

3. **Repeat:**
   - Make more changes
   - Reload
   - Click "Task 3" again
   - Test

### Scenario: Testing Multiple Tasks

1. **Setup All Checkpoints:**
   ```
   # Run once to create all checkpoints
   get_node('/root/GameScene/DebugSaveLoader').save_all_task_checkpoints()
   ```

2. **Quick Testing:**
   - Press F2
   - Click "Task 0" → test task 0
   - Click "Task 2" → test task 2
   - Click "Task 5" → test task 5
   - Instant transitions between any tasks

## File Locations

Checkpoints are saved to:
```
user://saves/task_0.tres
user://saves/task_1.tres
user://saves/task_2.tres
... etc
```

To access these files:
- **Windows**: `%APPDATA%/Godot/app_userdata/Project_Horror/saves/`
- **Linux**: `~/.local/share/godot/app_userdata/Project_Horror/saves/`
- **macOS**: `~/Library/Application Support/Godot/app_userdata/Project_Horror/saves/`

## Troubleshooting

### "DebugSaveLoader not found"
- Make sure DebugSaveLoader node is added to GameScene
- Check that it's named exactly "DebugSaveLoader"

### Checkpoint buttons don't appear in debug menu
- Make sure DebugSaveLoader is in the scene
- Press F2 to toggle debug menu visibility
- Buttons are created dynamically at startup

### "Checkpoint file not found" error
- Checkpoint hasn't been created yet
- Run `save_task_checkpoint(X)` first
- Or use `save_all_task_checkpoints()` to create all at once

### Game state doesn't restore properly
- Some objects may need custom `load_save_data()` methods
- Check console for error messages
- Verify object names match between saves

## Advanced Usage

### Custom Checkpoint Names
```gdscript
# Save with custom name
save_manager.save_checkpoint("my_custom_checkpoint.tres")

# Load custom checkpoint
save_manager.load_checkpoint("my_custom_checkpoint.tres")
```

### Programmatic Access
```gdscript
var debug_loader = get_node('/root/GameScene/DebugSaveLoader')

# Check if checkpoint exists
var available = debug_loader.list_available_checkpoints()
if 3 in available:
    debug_loader.load_task_checkpoint(3)
```

### Extending the System
To add more state to checkpoints, modify `SaveData` class:
```gdscript
# In save_data.gd
@export var my_custom_state: String = ""

# Then in save_from_scene():
my_custom_state = get_my_state()

# And in load_to_scene():
restore_my_state(my_custom_state)
```

## Performance Notes

- Each checkpoint is ~50-100 KB
- Loading takes ~100-200ms (depends on scene complexity)
- Saving takes ~50-100ms
- Multiple checkpoints don't impact runtime performance

## Tips for Efficient Debugging

1. **Create checkpoints at key points:**
   - Start of each task
   - Before complex sequences
   - Before cutscenes

2. **Use descriptive console output:**
   - Check console for "DebugSaveLoader:" messages
   - Verify checkpoint was saved/loaded

3. **Combine with debug menu:**
   - F2 to toggle menu
   - Click task buttons for instant jumps
   - Much faster than restarting game

4. **Save all at once:**
   - Run `save_all_task_checkpoints()` once
   - Then use debug menu buttons for quick access

## Integration with Existing Systems

The debug save system integrates with:
- **SaveManager**: Handles actual file I/O
- **SaveData**: Serializes game state
- **TaskManager**: Tracks task progress
- **DebugMenu**: Provides UI for loading checkpoints

All systems work together seamlessly without conflicts.
