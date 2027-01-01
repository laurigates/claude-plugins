---
name: blender-character-animation
description: Animate a rigged, detailed character in Blender from Python. Use when posing or animating a rig you did not build, making a walk cycle, or fixing sliding feet.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Character Animation

Production rigs have thousands of bones and no manual. Learn the rig by measurement
first, then animate. `blender-scripting` has the command line and the helper module.

## 1. Get a character

Blender Studio's rigs are free under CC-BY: `https://studio.blender.org/characters/`. Use
one marked for your Blender version (Rain v4 and Snow v5 say 5.2). Credit it in anything
published: "Rain Rig (CC) Blender Foundation | studio.blender.org". Keep the file out of
the repository.

## 2. Learn its controls

```bash
blender -b --factory-startup --disable-autoexec rain.blend \
  -P "${CLAUDE_SKILL_DIR}/scripts/control_sheet.py" -- --list
```

`GROUP` lines are the controls an animator sees. `RANGE` lines come from action
constraints: they give the channel and limits of each face control, such as
`ACT-Lips_Corner.L LOCATION_Y -0.04..0.04`. `PROPS` lines hold the IK/FK switches.

Then render one tile per guess and look at the sheet:

```bash
blender -b --factory-startup --disable-autoexec rain.blend \
  -P "${CLAUDE_SKILL_DIR}/scripts/control_sheet.py" -- --out sheet --view face --poses "local:MSTR-Jaw:rx=0.2; local:ACT-Lips_Corner.L:y=0.03"
```

**Read `moved=` in the log.** A control that moves no vertices is switched off: on Rain,
`FK-RibCage` does nothing while `ik_spine` is 1.

## 3. Pose in the character's axes

A bone's local axes depend on its roll, so the same value bends one elbow and twists the
other. `kit.pose(bone, move=, turn=)` takes metres and degrees along the character's own
right, back and up, and converts. Mirroring is then a sign on Y and Z.

Order matters for arms: from a T-pose, lower the arm (Y) and then swing it (X), with
`order="YXZ"`. In the default order the swing becomes a twist of the arm.

Arms that swing use FK, feet that stand use IK. Set the switches before the first key.

## 4. Walk cycle

`examples/walk_cycle.py` blocks contact, down, passing and up poses in one table per step
and mirrors it. Torso against hips, head against torso, each joint of the arm a frame
later than its parent. The ponytail is a damped spring driven by the head
(`kit.spring_chain`), run twice so that it loops. Rain's ponytail is modelled
sticking out, so `droop` turns each link down to let it hang.

**Measure the feet.** The script logs how far the planted sole moves and how deep it goes
into the floor: 0.0 mm and 0.9 mm here. New keys get `AUTO_CLAMPED` handles, which hold a
foot still between two equal keys. Changing them to `AUTO` slid the same foot 59 mm.

For a voice, face and gestures: `blender-lip-sync`.
