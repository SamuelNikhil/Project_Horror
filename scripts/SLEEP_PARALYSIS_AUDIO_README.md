# Sleep Paralysis Horror System - Audio Requirements

## Overview
The sleep paralysis system now includes comprehensive horror elements with ambient sounds and random jumpscares during the 2.5-minute paralysis sequence. The system builds tension gradually and includes multiple types of horror experiences.

## Required Audio Files
Place these files in `res://sounds/` directory:

### Heartbeat (Core Ambient)
- `heartbeat.wav` - Slow, steady heartbeat that speeds up during paralysis (loopable)

### Ambient Sounds (Intensity-Based)

#### Early Stage (First 45 seconds - Subtle)
- `distant_creak.wav` - Faint wooden creaking from far away
- `faint_breath.wav` - Very quiet breathing sounds
- `static_low.wav` - Low-level static/white noise

#### Middle Stage (45-105 seconds - Building Tension)
- `creak_wood.wav` - Closer wooden creaking
- `heavy_breathing.wav` - Noticeable breathing sounds
- `whisper_distant.wav` - Distant, indistinct whispers
- `static_medium.wav` - Medium-level static

#### Late Stage (105-150 seconds - Intense)
- `loud_creak.wav` - Loud, close wooden creaking
- `breathing_heavy.wav` - Heavy, labored breathing
- `whisper_close.wav` - Close, clear whispers
- `static_high.wav` - High-level static/white noise
- `heartbeat_fast.wav` - Fast, panicked heartbeat

### Jumpscare Sounds

#### Figure Jumpscares (Visual + Audio)
- `jumpscare_scream1.wav` - Female scream
- `jumpscare_scream2.wav` - Male scream
- `jumpscare_scream3.wav` - Demonic screech

#### Audio-Only Jumpscares
- `jumpscare_scream_loud.wav` - Extremely loud scream
- `jumpscare_demon.wav` - Demonic roar/growl
- `jumpscare_whisper_loud.wav` - Loud whisper in ear

#### Whisper Jumpscares (Close/Ear)
- `whisper_close1.wav` - "Get out..." style whisper
- `whisper_close2.wav` - "You're not alone..." style whisper
- `whisper_malevolent.wav` - Evil, malevolent whispering
- `whisper_ear.wav` - Whisper that sounds like it's right in your ear

## Implementation Steps

### 1. Add Sleep Paralysis Manager to Scene
1. Open your main game scene (GameScene.tscn)
2. Instance the `sleep_paralysis_manager.tscn` file as a child of the root node
3. Name it "SleepParalysisManager" (matches the cine_cams.gd reference)

### 2. Audio File Specifications
- **Format**: WAV or OGG (OGG preferred for smaller file size)
- **Sample Rate**: 44100 Hz
- **Bit Depth**: 16-bit
- **Channels**: Mono (for ambient) or Stereo (for jumpscares)
- **Length**: 2-5 seconds for ambient sounds, 1-3 seconds for jumpscares

### 3. Audio Bus Setup (Optional)
Consider creating a separate "Horror" or "Paralysis" audio bus in Godot's Audio settings:
- Add reverb effect for creepy atmosphere
- Add low-pass filter to make sounds more muffled
- Route sleep paralysis audio through this bus

### 4. Testing the System
1. Trigger sleep paralysis by completing the dream sequence
2. Monitor console output for jumpscare scheduling
3. Adjust volume levels and timing as needed
4. Test with/without audio files (system gracefully handles missing files)

## System Features

### Intensity Progression
- **0-30%**: Subtle ambient sounds, rare jumpscares
- **30-70%**: Building tension, more frequent ambient sounds
- **70-100%**: Maximum horror, frequent intense jumpscares

### Jumpscare Types
1. **Visual Figure**: Creepy figure appears close to player
2. **Visual Shadow**: Quick shadow flash across screen
3. **Audio Scream**: Loud, sudden scream
4. **Audio Whisper**: Close, personal whisper
5. **Screen Shake**: Rapid camera shake effect
6. **Chromatic Spike**: Intense visual distortion

### Timing
- Jumpscares: 15-35 seconds initially, 8-20 seconds at peak intensity
- Ambient sounds: Random, intensity-based probability
- Heartbeat: Continuous, speeding up over time

## Troubleshooting

### No Audio Playing
- Check file paths in sleep_paralysis_manager.gd
- Verify audio files exist in res://sounds/
- Check console for "Ambient sound not found" messages

### Jumpscares Not Triggering
- Verify SleepParalysisManager is properly instanced in scene
- Check cine_cams.gd sleep_paralysis_manager reference
- Monitor console for "Next jumpscare scheduled" messages

### Visual Effects Not Working
- Ensure sleep_paralysis_shader.gdshader is properly loaded
- Check SleepParalysisCanvas is child of SleepParalysisManager
- Verify ColorRect has the shader material applied
