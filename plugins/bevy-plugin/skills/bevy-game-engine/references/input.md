# Input Handling

Reference material for [`bevy-game-engine`](../SKILL.md). Load this when
reading player input — keyboard, mouse, or gamepad.

## Keyboard

```rust
fn player_input(
    keyboard: Res<ButtonInput<KeyCode>>,
    mut query: Query<&mut Velocity, With<Player>>,
) {
    let mut direction = Vec2::ZERO;

    if keyboard.pressed(KeyCode::KeyW) { direction.y += 1.0; }
    if keyboard.pressed(KeyCode::KeyS) { direction.y -= 1.0; }
    if keyboard.pressed(KeyCode::KeyA) { direction.x -= 1.0; }
    if keyboard.pressed(KeyCode::KeyD) { direction.x += 1.0; }

    for mut velocity in &mut query {
        velocity.0 = direction.normalize_or_zero() * 200.0;
    }
}
```

`ButtonInput<T>` distinguishes three states: `pressed()` (held this frame),
`just_pressed()` (edge on this frame), and `just_released()`.

## Mouse

```rust
fn mouse_click(
    mouse: Res<ButtonInput<MouseButton>>,
    window: Single<&Window, With<PrimaryWindow>>, // use bevy::window::PrimaryWindow
    camera: Single<(&Camera, &GlobalTransform)>,
) {
    if !mouse.just_pressed(MouseButton::Left) {
        return;
    }
    let (camera, camera_transform) = *camera;
    if let Some(cursor) = window.cursor_position()
        && let Ok(world) = camera.viewport_to_world_2d(camera_transform, cursor)
    {
        println!("Clicked at: {cursor} on screen, {world} in the world");
    }
}
```

Cursor position comes from the `Window` component, not from the input resource,
and is `None` while the cursor is outside the window. Screen coordinates start at the
top left with y down; world coordinates have y up. A system with a `Single` parameter
is skipped when there is not exactly one match.

## Gamepad and advanced input

Each connected gamepad is an entity with a `Gamepad` component, not a resource:

```rust
fn gamepad_input(gamepads: Query<&Gamepad>) {
    for gamepad in &gamepads {
        let stick = gamepad.left_stick();
        if gamepad.just_pressed(GamepadButton::South) {
            println!("Jump, stick at {stick}");
        }
    }
}
```

For rebindable actions, layered input contexts, and multi-device abstraction,
add `leafwing-input-manager` (see the essential-commands block in
[`SKILL.md`](../SKILL.md)).
