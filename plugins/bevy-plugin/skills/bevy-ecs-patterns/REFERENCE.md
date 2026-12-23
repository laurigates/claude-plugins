# Bevy ECS Patterns - Reference

System scheduling, change detection, performance patterns, custom entity commands, and design best practices for Bevy ECS.

## System Scheduling

**System Ordering**
```rust
fn configure_systems(app: &mut App) {
    // chain() runs them in this order
    app.add_systems(Update, (
        read_input,
        apply_movement,
        check_collisions,
        update_ui,
    ).chain());

    // `.after()` and `.before()` order single systems, also across plugins
    app.add_systems(Update, play_footsteps.after(apply_movement));

    // No order given: parallel when their data access does not conflict,
    // in an unspecified order when it does
    app.add_systems(Update, (
        update_animations,  // Runs in parallel
        update_particles,   // with these systems
        update_audio,
    ));
}
```

**System Sets**
```rust
#[derive(SystemSet, Debug, Clone, PartialEq, Eq, Hash)]
enum PhysicsSet {
    Movement,
    CollisionDetection,
    CollisionResolution,
}

fn configure_physics(app: &mut App) {
    app.configure_sets(Update, (
        PhysicsSet::Movement,
        PhysicsSet::CollisionDetection,
        PhysicsSet::CollisionResolution,
    ).chain());

    app.add_systems(Update, (
        apply_velocity.in_set(PhysicsSet::Movement),
        apply_gravity.in_set(PhysicsSet::Movement),
        broad_phase.in_set(PhysicsSet::CollisionDetection),
        narrow_phase.in_set(PhysicsSet::CollisionDetection),
        resolve_collisions.in_set(PhysicsSet::CollisionResolution),
    ));
}
```

**Run Conditions**
```rust
fn configure_conditional_systems(app: &mut App) {
    app.add_systems(Update, (
        // State-based conditions
        game_logic.run_if(in_state(GameState::Playing)),

        // Resource-based conditions
        debug_ui.run_if(resource_exists::<DebugMode>),

        // Custom conditions
        spawn_enemies.run_if(should_spawn_enemy),

        // Combined conditions
        player_input.run_if(
            in_state(GameState::Playing)
                .and_then(not(resource_exists::<Paused>))
        ),
    ));
}

fn should_spawn_enemy(
    time: Res<Time>,
    enemy_count: Query<&Enemy>,
) -> bool {
    enemy_count.iter().count() < 10 && time.elapsed_secs() > 5.0
}
```

**Fixed Timestep**
```rust
fn configure_fixed_timestep(app: &mut App) {
    app.insert_resource(Time::<Fixed>::from_seconds(1.0 / 60.0));

    app.add_systems(FixedUpdate, (apply_forces, integrate_positions).chain());
}

fn integrate_positions(
    time: Res<Time>, // in FixedUpdate this is the fixed clock
    mut query: Query<(&mut Transform, &Velocity)>,
) {
    let dt = time.delta_secs();
    for (mut transform, velocity) in &mut query {
        transform.translation += velocity.0.extend(0.0) * dt;
    }
}
```

The default rate is 64 Hz. FixedUpdate runs zero or more times per frame, so read
`just_pressed` input in `Update` (or `PreUpdate`) and store it; a fixed system can miss it.

## Change Detection

**Reactive Systems**
```rust
// React to component changes
fn on_health_change(
    query: Query<(Entity, &Health), Changed<Health>>,
    mut deaths: MessageWriter<Died>,
) {
    for (entity, health) in &query {
        if health.0 <= 0.0 {
            deaths.write(Died(entity));
        }
    }
}

// React to component additions
fn on_enemy_spawn(
    query: Query<Entity, Added<Enemy>>,
    mut enemy_count: ResMut<EnemyCount>,
) {
    for entity in &query {
        enemy_count.0 += 1;
        println!("Enemy spawned: {:?}", entity);
    }
}

// Track if component was changed
fn track_changes(
    query: Query<Ref<Transform>, With<Player>>,
) {
    for transform in &query {
        if transform.is_changed() {
            println!("Player moved to: {:?}", transform.translation);
        }
        if transform.is_added() {
            println!("Player spawned!");
        }
    }
}
```

`Changed<T>` is true for any mutable access, even one that writes the same value. Use
`set_if_neq` on the `Mut<T>` to avoid false changes. The filter still visits every entity
that has `T`; it saves the work in the loop, not the iteration.

To react to an addition or removal at once, use an observer (`On<Add, Enemy>`,
`On<Remove, Enemy>`) instead of polling with `Added<T>`.

**Deferred Operations**
```rust
// Commands are applied at the next sync point. Bevy inserts one between two systems
// that are ordered (.after, .chain) when the first uses Commands.
fn spawn_system(mut commands: Commands) {
    let entity = commands.spawn(Enemy).id();
    // The id is valid, but no query finds the entity yet
}

// For immediate access, use World directly (exclusive systems)
fn exclusive_spawn(world: &mut World) {
    let entity = world.spawn(Enemy).id();
    // Components are immediately accessible
    world.entity_mut(entity).insert(Health(100.0));
}
```

## Performance Patterns

**Parallel Iteration**
```rust
use bevy::prelude::*;

fn parallel_update(
    mut query: Query<(&mut Transform, &Velocity)>,
) {
    // Splits the entities over the task pool. Pays off for thousands of entities or
    // heavy work per entity; below that a plain loop is faster.
    query.par_iter_mut().for_each(|(mut transform, velocity)| {
        transform.translation += velocity.0.extend(0.0);
    });
}
```

**Do Less per Frame**
```rust
use bevy::time::common_conditions::on_timer;
use std::time::Duration;

// Iterating a query is cheap; caching its entities in a Vec only makes them stale.
// Run expensive logic less often instead.
fn configure_ai(app: &mut App) {
    app.add_systems(Update, plan_paths.run_if(on_timer(Duration::from_millis(100))));
}
```

**Component Storage Hints**
```rust
// SparseSet for frequently added/removed components
#[derive(Component)]
#[component(storage = "SparseSet")]
struct Burning;

// Table storage (default) for stable components
#[derive(Component)]
struct Health(f32);

// Use marker components efficiently
#[derive(Component)]
struct Player;  // Zero-sized type (ZST)
```

**Batch Operations**
```rust
fn batch_spawn(mut commands: Commands) {
    // More efficient than individual spawns
    commands.spawn_batch((0..1000).map(|i| (
        Enemy,
        Health(100.0),
        Transform::from_xyz(i as f32 * 10.0, 0.0, 0.0),
    )));
}
```

## Entity Commands Pattern

```rust
// Extend Commands with custom operations
trait SpawnEnemyExt {
    fn spawn_enemy(&mut self, position: Vec3, health: f32) -> Entity;
}

impl SpawnEnemyExt for Commands<'_, '_> {
    fn spawn_enemy(&mut self, position: Vec3, health: f32) -> Entity {
        self.spawn((
            Enemy,
            Health(health),
            Transform::from_translation(position),
            Sprite::default(),
        )).id()
    }
}

// Usage
fn spawn_wave(mut commands: Commands) {
    for i in 0..10 {
        commands.spawn_enemy(Vec3::new(i as f32 * 50.0, 0.0, 0.0), 100.0);
    }
}
```

## Best Practices

**Query Design**
- Use the most specific query possible
- Use `Changed<T>` to skip work for unchanged entities
- `Option<&T>` widens the match to every entity with the other components
- Profile systems with Tracy (`--features bevy/trace_tracy`); `bevy_diagnostic` shows only frame-level numbers

**System Design**
- Keep systems small and focused
- Use messages or observers for cross-system communication
- Link entities with a relationship rather than a plain `Entity` field, which stays after the target is despawned
- Use run conditions to skip unnecessary work

**Memory Layout**
- Group related components that are accessed together
- Use SparseSet storage for temporary components
- Consider archetype fragmentation with many component combinations

**Debugging**
```rust
// DefaultPlugins already includes DiagnosticsPlugin
app.add_plugins((
    bevy::diagnostic::FrameTimeDiagnosticsPlugin::default(),
    bevy::diagnostic::EntityCountDiagnosticsPlugin::default(),
    bevy::diagnostic::LogDiagnosticsPlugin::default(), // prints them
));
```
