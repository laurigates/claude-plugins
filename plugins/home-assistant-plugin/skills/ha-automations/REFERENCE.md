# Home Assistant Automations - Reference

Detailed reference material for Home Assistant automations, triggers, conditions, actions, scripts, and scenes.

## Extended Trigger Examples

### Numeric State Triggers

```yaml
triggers:
  # Above threshold
  - trigger: numeric_state
    entity_id: sensor.temperature
    above: 25

  # Below threshold
  - trigger: numeric_state
    entity_id: sensor.battery
    below: 20

  # Between range
  - trigger: numeric_state
    entity_id: sensor.humidity
    above: 30
    below: 60

  # With duration
  - trigger: numeric_state
    entity_id: sensor.power
    above: 1000
    for:
      minutes: 10
```

### Sun Triggers

The automation editor writes the newer `sun.sunset` and `sun.sunrise` triggers
(and `zone.entered` / `zone.left` for zones); the `sun` and `zone` forms shown
here still work.

```yaml
triggers:
  # Sunset
  - trigger: sun
    event: sunset
    offset: "-00:30:00"  # 30 min before

  # Sunrise
  - trigger: sun
    event: sunrise
    offset: "00:15:00"  # 15 min after

  # Sun elevation
  - trigger: numeric_state
    entity_id: sun.sun
    attribute: elevation
    below: -6  # Civil twilight
```

### Device Triggers

```yaml
triggers:
  # Button press
  - trigger: device
    domain: mqtt
    device_id: abc123
    type: action
    subtype: single

  # Zigbee button
  - trigger: device
    device_id: def456
    domain: zha
    type: remote_button_short_press
    subtype: button_1
```

### Event Triggers

```yaml
triggers:
  # HA start
  - trigger: homeassistant
    event: start

  # Custom event
  - trigger: event
    event_type: custom_event
    event_data:
      action: button_press

  # Tag scanned
  - trigger: tag
    tag_id: my-tag-id
```

### Webhook Triggers

```yaml
triggers:
  - trigger: webhook
    webhook_id: my_webhook_id
    allowed_methods:
      - POST
    local_only: false
```

### Template Triggers

```yaml
triggers:
  - trigger: template
    value_template: >-
      {{ states('sensor.temp') | float > 25 and
         is_state('binary_sensor.window', 'off') }}
    for:
      minutes: 5
```

### Zone Triggers

```yaml
triggers:
  - trigger: zone
    entity_id: person.user
    zone: zone.home
    event: enter  # or leave

  # Multiple people
  - trigger: zone
    entity_id:
      - person.user1
      - person.user2
    zone: zone.work
    event: leave
```

## Extended Condition Examples

### Numeric State Conditions

```yaml
conditions:
  - condition: numeric_state
    entity_id: sensor.temperature
    above: 18
    below: 25
```

### Sun Conditions

```yaml
conditions:
  - condition: sun
    after: sunset
    after_offset: "-01:00:00"
    before: sunrise
    before_offset: "00:30:00"
```

### Template Conditions

```yaml
conditions:
  - condition: template
    value_template: >-
      {{ states('sensor.power') | float < 100 and
         now().hour >= 6 and now().hour < 23 }}
```

### Zone Conditions

```yaml
conditions:
  - condition: zone
    entity_id: person.user
    zone: zone.home
```

### Logical Conditions

```yaml
conditions:
  # AND (default)
  - condition: and
    conditions:
      - condition: state
        entity_id: binary_sensor.motion
        state: "on"
      - condition: numeric_state
        entity_id: sensor.lux
        below: 50

  # OR
  - condition: or
    conditions:
      - condition: state
        entity_id: person.user1
        state: home
      - condition: state
        entity_id: person.user2
        state: home

  # NOT
  - condition: not
    conditions:
      - condition: state
        entity_id: input_boolean.guest_mode
        state: "on"
```

### Shorthand Conditions

```yaml
conditions:
  # A template string is a complete condition
  - "{{ is_state('binary_sensor.door', 'off') }}"

  # Multiple checks
  - "{{ is_state('alarm_control_panel.home', 'armed_away') }}"
  - "{{ states('sensor.battery') | int > 20 }}"
```

## Advanced Action Patterns

### Choose (If/Else)

```yaml
actions:
  - choose:
      # First condition
      - conditions:
          - condition: state
            entity_id: input_select.mode
            state: "Movie"
        sequence:
          - action: light.turn_on
            target:
              entity_id: light.living_room
            data:
              brightness_pct: 20

      # Second condition
      - conditions:
          - condition: state
            entity_id: input_select.mode
            state: "Party"
        sequence:
          - action: light.turn_on
            target:
              entity_id: light.living_room
            data:
              rgb_color: [255, 0, 0]

    # Default (else)
    default:
      - action: light.turn_on
        target:
          entity_id: light.living_room
        data:
          brightness_pct: 100
```

### Repeat

```yaml
actions:
  # Count-based
  - repeat:
      count: 3
      sequence:
        - action: light.toggle
          target:
            entity_id: light.notification
        - delay:
            milliseconds: 500

  # While loop
  - repeat:
      while:
        - condition: state
          entity_id: binary_sensor.motion
          state: "on"
      sequence:
        - action: light.turn_on
          target:
            entity_id: light.hallway
        - delay:
            seconds: 30

  # For each
  - repeat:
      for_each:
        - light.living_room
        - light.bedroom
        - light.kitchen
      sequence:
        - action: light.turn_off
          target:
            entity_id: "{{ repeat.item }}"
        - delay:
            seconds: 1
```

### Variables

```yaml
actions:
  - variables:
      current_brightness: "{{ state_attr('light.living_room', 'brightness') | int }}"
      new_brightness: "{{ [current_brightness + 25, 255] | min }}"

  - action: light.turn_on
    target:
      entity_id: light.living_room
    data:
      brightness: "{{ new_brightness }}"
```

### Parallel Execution

```yaml
actions:
  - parallel:
      - action: light.turn_on
        target:
          entity_id: light.living_room
      - action: media_player.play_media
        target:
          entity_id: media_player.speaker
        data:
          media_content_id: "http://example.com/sound.mp3"
          media_content_type: music
      - action: notify.mobile_app_phone
        data:
          message: "Welcome home!"
```

## Scripts

```yaml
script:
  morning_routine:
    alias: "Morning Routine"
    icon: mdi:weather-sunny
    mode: single
    fields:
      brightness:
        description: "Light brightness level"
        example: 80
        selector:
          number:
            min: 0
            max: 100
    sequence:
      - action: light.turn_on
        target:
          area_id: bedroom
        data:
          brightness_pct: "{{ brightness | default(50) }}"
          transition: 30
      - delay:
          minutes: 5
      - action: media_player.play_media
        target:
          entity_id: media_player.bedroom_speaker
        data:
          media_content_id: "news"
          media_content_type: music

  flash_lights:
    alias: "Flash Lights"
    mode: restart
    sequence:
      - repeat:
          count: 5
          sequence:
            - action: light.toggle
              target:
                entity_id: "{{ target_light }}"
            - delay:
                milliseconds: 300
```

## Scenes

```yaml
scene:
  - name: "Movie Night"
    icon: mdi:movie
    entities:
      light.living_room:
        state: "on"
        brightness: 50
        color_temp_kelvin: 2500
      light.ceiling:
        state: "off"
      media_player.tv:
        state: "on"
      cover.blinds:
        state: closed

  - name: "Good Morning"
    entities:
      light.bedroom:
        state: "on"
        brightness: 200
        color_temp_kelvin: 3300
      cover.bedroom_blinds:
        state: open
```

## Common Automation Patterns

### Motion-Activated Light

```yaml
automation:
  - alias: "Motion Light"
    mode: restart
    triggers:
      - trigger: state
        entity_id: binary_sensor.motion
        to: "on"
    conditions:
      - condition: numeric_state
        entity_id: sensor.lux
        below: 50
    actions:
      - action: light.turn_on
        target:
          entity_id: light.hallway
      - wait_for_trigger:
          - trigger: state
            entity_id: binary_sensor.motion
            to: "off"
            for:
              minutes: 2
      - action: light.turn_off
        target:
          entity_id: light.hallway
```

### Presence-Based Thermostat

```yaml
automation:
  - alias: "Away Mode Thermostat"
    triggers:
      - trigger: state
        entity_id: binary_sensor.anyone_home
        to: "off"
        for:
          minutes: 30
    actions:
      - action: climate.set_preset_mode
        target:
          entity_id: climate.thermostat
        data:
          preset_mode: away

  - alias: "Home Mode Thermostat"
    triggers:
      - trigger: state
        entity_id: binary_sensor.anyone_home
        to: "on"
    actions:
      - action: climate.set_preset_mode
        target:
          entity_id: climate.thermostat
        data:
          preset_mode: home
```

### Notification with Actionable Response

```yaml
automation:
  - alias: "Door Left Open"
    triggers:
      - trigger: state
        entity_id: binary_sensor.front_door
        to: "on"
        for:
          minutes: 5
    actions:
      - action: notify.mobile_app_phone
        data:
          title: "Door Alert"
          message: "Front door has been open for 5 minutes"
          data:
            actions:
              - action: "DISMISS"
                title: "Dismiss"
              - action: "LOCK_DOOR"
                title: "Lock Door"

  - alias: "Handle Door Notification Response"
    triggers:
      - trigger: event
        event_type: mobile_app_notification_action
        event_data:
          action: "LOCK_DOOR"
    actions:
      - action: lock.lock
        target:
          entity_id: lock.front_door
```
