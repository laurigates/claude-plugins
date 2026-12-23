# Bevy Plugin

Comprehensive Bevy game engine development support including ECS architecture, rendering, input handling, asset management, and advanced game architecture patterns.

## Overview

This plugin provides expert guidance for developing games with Bevy, the data-driven game engine built in Rust. It covers both fundamental Bevy concepts and advanced ECS patterns for building performant, maintainable games.

## Skills

### bevy-game-engine

Core Bevy development expertise including:

- **ECS Architecture**: Entity-Component-System fundamentals, entities, components, systems
- **Plugin System**: Modular game organization with reusable plugins
- **Rendering**: 2D/3D rendering, sprites, meshes, materials, lighting, cameras, shaders
- **Input Handling**: Keyboard, mouse, gamepad input processing
- **Asset Management**: Loading and managing sprites, fonts, sounds, textures
- **Game States**: State management, transitions, and conditional systems
- **Messages and events**: Buffered messages between systems, and observers that react to events
- **Resources**: Global singleton data accessible to systems
- **Project setup**: Scaffolding from the official Bevy templates via
  `cargo generate` (see rust-plugin's `cargo-generate` skill), or from an empty
  crate with `cargo new`

**Use when**: Building games with Bevy, working with entities/components/systems, implementing game features, or when the user mentions Bevy, game development in Rust, or 2D/3D games.

`SKILL.md` carries the ECS core, app structure, and the command set; the detail
is split across `references/` so a run loads only the material its path needs
(`input.md`, `assets-and-states.md`, `events.md`, `project-architecture.md`).
The pointer table in `SKILL.md` names each one.

### bevy-ecs-patterns

Advanced ECS patterns and techniques:

- **Advanced Queries**: Complex filters, combinations, query state, entity relationships
- **System Scheduling**: Ordering, dependencies, run conditions, system sets
- **Change Detection**: Reactive systems with `Changed<T>`, `Added<T>`, and `Ref<T>`
- **Performance Optimization**: Parallel iteration, query caching, component storage hints
- **Entity Hierarchies**: Parent-child relationships, query patterns
- **Fixed Timestep**: Physics and deterministic game logic
- **Batch Operations**: Efficient entity spawning and updates

**Use when**: Working on advanced Bevy game architecture, optimizing ECS performance, implementing complex game systems, or debugging performance issues.

## When to Use This Plugin

Enable this plugin when:

- Developing games with Bevy
- Working with Entity-Component-System architecture
- Implementing game features (movement, collision, AI, etc.)
- Optimizing game performance
- Designing game architecture and systems
- Integrating Bevy plugins and third-party crates
- Working with 2D or 3D rendering in Bevy
- Building game prototypes or production games in Rust

## Key Features

- **Data-Driven Design**: Leverage Bevy's ECS for clean separation of data and logic
- **Performance Focused**: Best practices for high-performance game loops
- **Modular Architecture**: Plugin-based organization for reusable game systems
- **Type Safety**: Rust's type system for catching bugs at compile time
- **Modern Rendering**: PBR, custom shaders, 2D/3D rendering pipelines
- **Ergonomic API**: Bevy's builder patterns and query system

## Common Patterns

### Basic Game Structure

```rust
use bevy::prelude::*;

fn main() {
    App::new()
        .add_plugins(DefaultPlugins)
        .add_plugins(GamePlugin)
        .run();
}

struct GamePlugin;

impl Plugin for GamePlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(Startup, setup)
           .add_systems(Update, (player_movement, enemy_ai));
    }
}
```

### ECS Query Pattern

```rust
fn movement_system(
    time: Res<Time>,
    mut query: Query<(&Velocity, &mut Transform), With<Player>>,
) {
    for (velocity, mut transform) in &mut query {
        transform.translation += velocity.0.extend(0.0) * time.delta_secs();
    }
}
```

### Message-Driven Communication

(Bevy 0.17 and later; register with `app.add_message::<CollisionMessage>()`.)

```rust
#[derive(Message)]
struct CollisionMessage(Entity, Entity);

fn detect_collisions(
    mut messages: MessageWriter<CollisionMessage>,
    colliders: Query<Entity, With<Collider>>,
) {
    for [a, b] in colliders.iter_combinations() {
        // Overlap test
        messages.write(CollisionMessage(a, b));
    }
}

fn handle_collisions(mut messages: MessageReader<CollisionMessage>) {
    for message in messages.read() {
        // Handle collision
    }
}
```

## Related Skills

- **rust-plugin**: General Rust development patterns and best practices
- **testing-plugin**: Testing strategies for Bevy games

## Resources

- [Bevy Documentation](https://bevyengine.org/learn/)
- [Bevy Assets](https://bevyengine.org/assets/)
- [Bevy Examples](https://github.com/bevyengine/bevy/tree/main/examples)
- [Unofficial Bevy Cheat Book](https://bevy-cheatbook.github.io/)
