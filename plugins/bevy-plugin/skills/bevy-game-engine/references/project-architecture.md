# Project Architecture

Reference material for [`bevy-game-engine`](../SKILL.md). Load this when laying
out a growing game — where files go, how to group systems, and what to reach for
when the frame budget slips.

## Project structure

```
my_game/
├── Cargo.toml
├── assets/
│   ├── sprites/
│   ├── fonts/
│   ├── sounds/
│   └── shaders/
└── src/
    ├── main.rs
    ├── lib.rs           # Optional library crate
    ├── plugins/
    │   ├── mod.rs
    │   ├── player.rs
    │   ├── enemy.rs
    │   └── ui.rs
    ├── components/
    │   └── mod.rs
    ├── resources/
    │   └── mod.rs
    ├── systems/
    │   └── mod.rs
    └── messages/
        └── mod.rs
```

Under `cargo run`, `assets/` is found next to `Cargo.toml`; otherwise next to the
executable. It is not compiled in, so ship it alongside the binary. The
`BEVY_ASSET_ROOT` variable overrides the location.

## Performance

- Use `Query` filters (`With<T>`, `Without<T>`) to narrow iteration
- Use `query.get(entity)` instead of a loop when you know the entity
- Use `Changed<T>` and `Added<T>` filters for reactive systems
- Profile with `bevy_diagnostic` and Tracy
- Use asset preprocessing for production builds

## Code organization

- Group related components, systems, and messages into plugins (one file per feature usually ages better than one directory per kind)
- Use marker components for entity classification
- Keep systems focused and single-purpose
- Use resources for global game state
- Prefer messages or events over direct component modification for decoupling

## Common patterns

```rust
// Marker components
#[derive(Component, Default)]
struct Enemy;

#[derive(Component)]
struct Bullet;

// Required components: spawning Zombie adds the rest, unless given explicitly
#[derive(Component)]
#[require(Enemy, Health = Health(50.0), Sprite)]
struct Zombie;

// System sets for ordering
#[derive(SystemSet, Debug, Clone, PartialEq, Eq, Hash)]
enum GameSet {
    Input,
    Movement,
    Collision,
    Render,
}
```

For archetype layout, parallel query iteration, change-detection mechanics, and
system-set scheduling in depth, use the `bevy-ecs-patterns` skill.
