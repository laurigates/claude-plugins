---
created: 2025-02-01
modified: 2026-12-23
reviewed: 2026-12-23
name: ha-automations
description: Home Assistant automation creation and management. Use when working with HA triggers, conditions, actions, scripts, scenes, or blueprints.
user-invocable: false
allowed-tools: Read, Edit, Write, Grep, Glob, TodoWrite
---

# Home Assistant Automations

## When to Use This Skill

| Use this skill when... | Use ha-configuration instead when... |
|------------------------|-------------------------------------|
| Creating automation rules | Editing configuration.yaml |
| Writing triggers/conditions/actions | Setting up integrations |
| Working with scripts and scenes | Managing secrets |
| Using blueprints | Organizing packages |
| Device trigger setup | General YAML configuration |

## Automation Structure

```yaml
automation:
  - id: "unique_automation_id"
    alias: "Descriptive Name"
    description: "What this automation does"
    mode: single  # single, restart, queued, parallel

    triggers:
      - trigger: state
        entity_id: binary_sensor.motion
        to: "on"

    conditions:
      - condition: time
        after: "08:00:00"
        before: "22:00:00"

    actions:
      - action: light.turn_on
        target:
          entity_id: light.living_room
```

Automations written before 2024.10 use `trigger:`/`condition:`/`action:` with
`platform:` and `service:`. Home Assistant still accepts them, so leave working
ones alone and do not mix both spellings in one automation.

## Trigger Types

### State Triggers

```yaml
triggers:
  # Basic state change
  - trigger: state
    entity_id: binary_sensor.door
    to: "on"
    from: "off"

  # With duration
  - trigger: state
    entity_id: binary_sensor.motion
    to: "off"
    for:
      minutes: 5

  # Attribute change
  - trigger: state
    entity_id: climate.thermostat
    attribute: current_temperature
```

### Time Triggers

```yaml
triggers:
  # Specific time
  - trigger: time
    at: "07:00:00"

  # Input datetime
  - trigger: time
    at: input_datetime.alarm_time

  # Time pattern (every hour)
  - trigger: time_pattern
    hours: "*"
    minutes: 0
    seconds: 0

  # Every 15 minutes
  - trigger: time_pattern
    minutes: "/15"
```

Other trigger types (numeric state, sun, device, event, webhook, template, zone) are documented in [REFERENCE.md](REFERENCE.md).

## Condition Types

### State Conditions

```yaml
conditions:
  # Single entity
  - condition: state
    entity_id: binary_sensor.door
    state: "off"

  # Multiple states allowed
  - condition: state
    entity_id: alarm_control_panel.home
    state:
      - armed_home
      - armed_away

  # Check for duration
  - condition: state
    entity_id: binary_sensor.motion
    state: "off"
    for:
      minutes: 10
```

### Time Conditions

```yaml
conditions:
  # Time range
  - condition: time
    after: "08:00:00"
    before: "22:00:00"

  # Weekdays only
  - condition: time
    weekday:
      - mon
      - tue
      - wed
      - thu
      - fri

  # Combined
  - condition: time
    after: "09:00:00"
    before: "17:00:00"
    weekday:
      - mon
      - tue
      - wed
      - thu
      - fri
```

Other condition types (numeric state, sun, template, zone, logical, shorthand) are documented in [REFERENCE.md](REFERENCE.md).

## Action Types

### Performing Actions

```yaml
actions:
  # One target
  - action: light.turn_on
    target:
      entity_id: light.living_room
    data:
      brightness_pct: 80
      color_temp_kelvin: 2850

  # Multiple targets
  - action: light.turn_off
    target:
      entity_id:
        - light.bedroom
        - light.bathroom
      area_id: upstairs
```

### Delays and Waits

```yaml
actions:
  - action: light.turn_on
    target:
      entity_id: light.living_room

  # Fixed delay
  - delay:
      seconds: 30

  # Wait for trigger
  - wait_for_trigger:
      - trigger: state
        entity_id: binary_sensor.motion
        to: "off"
    timeout:
      minutes: 5
    continue_on_timeout: true

  # Wait for template
  - wait_template: "{{ is_state('light.bedroom', 'off') }}"
    timeout: "00:05:00"
```

### If/Then/Else (Modern)

```yaml
actions:
  - if:
      - condition: state
        entity_id: binary_sensor.motion
        state: "on"
    then:
      - action: light.turn_on
        target:
          entity_id: light.hallway
    else:
      - action: light.turn_off
        target:
          entity_id: light.hallway
```

For advanced action patterns (choose, repeat, variables, parallel execution), scripts, scenes, and common automation patterns, see [REFERENCE.md](REFERENCE.md).

## Automation Modes

| Mode | Behavior |
|------|----------|
| `single` | Ignore new triggers while running |
| `restart` | Stop current run, start new |
| `queued` | Queue up to `max` runs |
| `parallel` | Run up to `max` in parallel |

```yaml
automation:
  - alias: "Motion Light"
    mode: queued
    max: 10  # queued and parallel only; minimum 2
    max_exceeded: silent  # or a log level; default warning
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Find automation | `grep -n "alias:" config/automations.yaml` |
| Find triggers | `grep -rnE "(trigger\|platform): state" config/ --include="*.yaml"` |
| List scripts | `grep -nE "^[a-z0-9_]+:" config/scripts.yaml` |
| Find scenes | `grep -nE "^( *- \|  )name:" config/scenes.yaml` |
| Check automation IDs | `grep -nE "^ *- id:" config/automations.yaml` |
