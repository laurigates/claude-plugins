# Messages and Events

Reference material for [`bevy-game-engine`](../SKILL.md). Load this when
decoupling two systems that must communicate without one querying the other's
components.

| Use | When |
|-----|------|
| `Message` with `MessageWriter`/`MessageReader` | Many per frame, read in batches at a known point in the schedule |
| `Event` with an observer | A reaction that must run at once, often for one entity |

Before Bevy 0.17 both were `Event`, and the writer was `EventWriter::send`.

## Messages

```rust
#[derive(Message)]
struct CollisionMessage {
    entity_a: Entity,
    entity_b: Entity,
}

#[derive(Message)]
struct ScoreMessage(u32);

fn detect_collisions(
    mut collisions: MessageWriter<CollisionMessage>,
    query: Query<(Entity, &Transform, &Collider)>,
) {
    for [(entity_a, transform_a, _), (entity_b, transform_b, _)] in query.iter_combinations() {
        if colliding(transform_a, transform_b) {
            collisions.write(CollisionMessage { entity_a, entity_b });
        }
    }
}

fn handle_collisions(
    mut collisions: MessageReader<CollisionMessage>,
    mut score: MessageWriter<ScoreMessage>,
) {
    for _collision in collisions.read() {
        score.write(ScoreMessage(10));
    }
}
```

Register each message type on the app (`app.add_message::<CollisionMessage>()`);
without it the systems that use it fail parameter validation when they run.

Messages are double-buffered and dropped after two frames, so a reader that runs
before its writer in the schedule reads the message one frame late. When the
latency matters, order the systems explicitly (`.after(detect_collisions)`) —
see the `bevy-ecs-patterns` skill for system ordering and sets.

## Events and Observers

```rust
#[derive(EntityEvent)]
struct Died {
    entity: Entity,
}

fn spawn_boss(mut commands: Commands) {
    commands
        .spawn(Health(500.0))
        // Runs only for this entity
        .observe(|died: On<Died>, mut commands: Commands| {
            commands.entity(died.entity).despawn();
        });
}

fn check_health(query: Query<(Entity, &Health), Changed<Health>>, mut commands: Commands) {
    for (entity, health) in &query {
        if health.0 <= 0.0 {
            commands.trigger(Died { entity });
        }
    }
}
```

`app.add_observer(system)` observes every trigger. The lifecycle events `Add`,
`Insert`, `Replace`, `Remove` and `Despawn` work the same way: `On<Add, Enemy>` runs
when an entity gets the component. Events need no registration.
