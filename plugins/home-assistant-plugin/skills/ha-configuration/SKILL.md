---
created: 2025-02-01
modified: 2026-12-22
reviewed: 2026-12-22
name: ha-configuration
description: Home Assistant YAML configuration management. Use when editing configuration.yaml, setting up integrations, configuring secrets, or troubleshooting HA configuration.
user-invocable: false
allowed-tools: Read, Edit, Write, Grep, Glob, TodoWrite
---

# Home Assistant Configuration

## When to Use This Skill

| Use this skill when... | Use ha-automations instead when... |
|------------------------|-----------------------------------|
| Editing configuration.yaml | Creating automation rules |
| Setting up integrations | Writing automation triggers/actions |
| Managing secrets.yaml | Debugging automation logic |
| Organizing with packages | Working with automation blueprints |
| Troubleshooting config errors | Setting up device triggers |

## Core Configuration Files

| File | Purpose |
|------|---------|
| `configuration.yaml` | Main configuration entry point |
| `secrets.yaml` | Sensitive values (passwords, API keys, tokens) |
| `automations.yaml` | Automation rules (usually UI-managed) |
| `scripts.yaml` | Reusable script sequences |
| `scenes.yaml` | Scene definitions |
| `customize.yaml` | Entity customizations |
| `packages/*.yaml` | Modular configuration packages |

## Configuration Structure

### Basic configuration.yaml

```yaml
homeassistant:
  name: Home
  unit_system: metric
  time_zone: Europe/Helsinki
  currency: EUR
  country: FI

  # External files
  customize: !include customize.yaml
  packages: !include_dir_named packages/

# Core integrations
default_config:

automation: !include automations.yaml
script: !include scripts.yaml
scene: !include scenes.yaml
```

### Secrets Management

**secrets.yaml:**
```yaml
# API keys
github_auth_header: "Bearer github_pat_xxx"

# Database
recorder_db_url: "postgresql://user:pass@localhost/hass"

# Network
latitude: 60.1699
longitude: 24.9384
```

**Reference in configuration.yaml:**
```yaml
homeassistant:
  latitude: !secret latitude
  longitude: !secret longitude

recorder:
  db_url: !secret recorder_db_url
```

Most integrations (weather, TTS, MQTT broker, Spotify) are set up under
**Settings > Devices & services** and keep their credentials in `.storage/`, not in
YAML. An old `- platform: <name>` entry for such an integration passes
`check_config`, then logs an error at startup and creates no entity.

## Include Directives

| Directive | Description | Example |
|-----------|-------------|---------|
| `!include` | Include single file | `!include automations.yaml` |
| `!include_dir_list` | Include files as list items | `!include_dir_list sensors/` |
| `!include_dir_named` | Include files as named mappings | `!include_dir_named packages/` |
| `!include_dir_merge_list` | Merge files into single list | `!include_dir_merge_list automations/` |
| `!include_dir_merge_named` | Merge files into single mapping | `!include_dir_merge_named integrations/` |
| `!secret` | Reference from secrets.yaml | `!secret api_key` |
| `!env_var` | Environment variable | `!env_var DB_PASSWORD` |

## Package Organization

Packages allow modular configuration by domain. With `!include_dir_named packages/`
the file name is the package name, so the file starts directly with domains. A
wrapper key such as `climate_package:` fails with "Integration not found".

**packages/climate.yaml:**
```yaml
template:
  - sensor:
      - name: "Average Indoor Temperature"
        unique_id: average_indoor_temperature
        unit_of_measurement: "°C"
        device_class: temperature
        state_class: measurement
        state: >-
          {{ ((states('sensor.living_room_temp') | float +
               states('sensor.bedroom_temp') | float) / 2) | round(1) }}
        availability: >-
          {{ has_value('sensor.living_room_temp') and
             has_value('sensor.bedroom_temp') }}

automation:
  - alias: "Climate - AC Auto Off"
    triggers:
      - trigger: numeric_state
        entity_id: sensor.average_indoor_temperature
        below: 22
    actions:
      - action: climate.turn_off
        target:
          entity_id: climate.living_room_ac

script:
  climate_cool_down:
    alias: "Cool Down House"
    sequence:
      - action: climate.set_temperature
        target:
          entity_id: climate.living_room_ac
        data:
          temperature: 20
          hvac_mode: cool
```

**packages/presence.yaml:**
```yaml
input_boolean:
  guest_mode:
    name: "Guest Mode"
    icon: mdi:account-multiple

template:
  - binary_sensor:
      - name: "Anyone Home"
        unique_id: anyone_home
        device_class: presence
        state: >-
          {{ is_state('person.user1', 'home') or
             is_state('person.user2', 'home') or
             is_state('input_boolean.guest_mode', 'on') }}
```

The older form, `sensor:` or `binary_sensor:` with `platform: template`, has been
removed. It also passes `check_config`; Home Assistant then raises a repair issue and
creates no entities.

## Common Integration Patterns

### MQTT Configuration

```yaml
# Broker, credentials and discovery are set in the UI; YAML holds entities only
mqtt:
  sensor:
    - name: "Outdoor Temperature"
      state_topic: "sensors/outdoor/temperature"
      unit_of_measurement: "°C"
      device_class: temperature
      value_template: "{{ value_json.temperature }}"
```

### REST Sensors

```yaml
sensor:
  - platform: rest
    name: "GitHub Stars"
    resource: https://api.github.com/repos/home-assistant/core
    value_template: "{{ value_json.stargazers_count }}"
    scan_interval: 3600
    headers:
      Authorization: !secret github_auth_header  # the whole value, "Bearer ..."
```

### Template Sensors

```yaml
template:
  - sensor:
      - name: "Sun Elevation"
        unit_of_measurement: "°"
        state: "{{ state_attr('sun.sun', 'elevation') | round(1) }}"

  - binary_sensor:
      - name: "Weekday"  # for holidays, use the Workday integration
        state: "{{ now().weekday() < 5 }}"
```

### Input Helpers

```yaml
input_boolean:
  vacation_mode:
    name: "Vacation Mode"
    icon: mdi:airplane

input_number:
  target_temperature:
    name: "Target Temperature"
    min: 16
    max: 28
    step: 0.5
    unit_of_measurement: "°C"
    icon: mdi:thermometer

input_select:
  house_mode:
    name: "House Mode"
    options:
      - Home
      - Away
      - Sleep
      - Guest
    icon: mdi:home

input_text:
  notification_message:
    name: "Custom Notification"
    max: 255

input_datetime:
  alarm_time:
    name: "Alarm Time"
    has_date: false
    has_time: true
```

## Configuration Validation

### Check Configuration

```bash
# Docker/Container
docker exec homeassistant hass --script check_config

# Home Assistant OS
ha core check
```

These are the two supported installation types. A pass means that the YAML matches
the schemas it knows; check the log after a restart too.

### Common Validation Errors

| Error | Cause | Fix |
|-------|-------|-----|
| `Secret ... not defined` | Missing `!secret` value | Add to secrets.yaml |
| `found undefined alias` | `*name` without a matching `&name` | Define the anchor in the same file |
| `could not determine a constructor` | Unknown `!tag` | Check the directive's spelling |
| `contains duplicate key` | Same key defined twice; the last one wins | Merge them |
| `Integration '...' not found` | Missing custom integration, or a wrapper key in a package | Install via HACS, or remove the key |

## Recorder Configuration

```yaml
recorder:
  db_url: !secret recorder_db_url
  purge_keep_days: 10
  commit_interval: 1

  exclude:
    domains:
      - automation
      - update
    entity_globs:
      - sensor.weather_*
    entities:
      - sun.sun
      - sensor.date

  include:
    domains:
      - sensor
      - binary_sensor
      - switch
```

With both lists, the more specific filter wins: a domain in `include` is recorded
except for the globs and entities in `exclude`, and an unlisted domain is not
recorded. Normally one of the two lists is enough.

## Logger Configuration

```yaml
logger:
  default: warning
  logs:
    homeassistant.core: info
    homeassistant.components.mqtt: debug
    custom_components.my_integration: debug
    # Reduce noise
    homeassistant.components.websocket_api: error
```

## Lovelace Dashboard (YAML Mode)

```yaml
# configuration.yaml
lovelace:
  resource_mode: yaml  # resources from this list; `mode: yaml` was removed
  resources:
    - url: /hacsfiles/button-card/button-card.js
      type: module
  dashboards:
    lovelace-home:
      mode: yaml
      filename: dashboards/home.yaml
      title: Home
      icon: mdi:home
      show_in_sidebar: true
```

## Quick Reference

### YAML Tips

| Pattern | Example |
|---------|---------|
| Multi-line string | `value: >-` or `value: \|-` |
| List item | `- item` |
| Inline list | `[item1, item2]` |
| Comment | `# comment` |
| Anchor | `&anchor_name` |
| Reference | `*anchor_name` |
| Merge | `<<: *anchor_name` |

### Template Syntax

| Function | Example |
|----------|---------|
| State value | `states('sensor.temp')` |
| State attribute | `state_attr('sun.sun', 'elevation')` |
| Convert to float | `states('sensor.temp') \| float` |
| Round | `value \| round(1)` |
| Default value | `states('sensor.x') \| float(0)` (`states()` never returns undefined, so `default()` has no effect) |
| Entity is usable | `has_value('sensor.x')` |
| Timestamp | `as_timestamp(now())` |
| Time delta | `now() - timedelta(hours=1)` |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Validate config | `docker exec homeassistant hass --script check_config 2>&1 \| head -50` |
| Find entity usage | `grep -r "entity_id:" config/ --include="*.yaml"` |
| Find secret refs | `grep -r "!secret" config/ --include="*.yaml"` |
| List packages | `ls -la config/packages/` |
| Check YAML syntax | `yq '.' file.yaml` (PyYAML's `safe_load` stops at `!secret` and `!include`) |
