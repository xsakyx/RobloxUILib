# Architecture

## Runtime model

RenLib is currently a single-file Luau library so executor users can load it from one raw GitHub URL. The single-file delivery format is intentional; organization comes from clear subsystems, APIs, documentation, and testable contracts rather than artificial line-count growth.

## Subsystems

- **Runtime ownership** — a new RenLib session unloads the previous session.
- **Utility layer** — instance construction, protected callbacks, independent visual/layout/visibility animation channels, asset normalization, drag recovery, and theme registration.
- **Theme system** — live token registry plus gradient registry and six presets.
- **Window shell** — responsive sizing, navigation, search, profile surface, minimize/restore, and dialogs.
- **Components** — sections, inputs, buttons, toggles, sliders, dropdowns, key pickers, color controls, tabboxes, and informational blocks.
- **Persistence** — discoverable JSON configs with save, load, rename, delete, and startup-safe autoload when executor filesystem APIs exist.

## V6.6 state-coherence rule

Geometry, visual state, and visibility never share a cancellable tween slot. A hover color transition must not cancel a responsive resize, and an active-state color transition must not cancel a label fade. Config autoload is prepared before controls exist; each flagged control consumes its pending value when it registers.
- **Integrations** — explicit, confirmed third-party launch actions such as Infinite Yield.

## V7 state ownership

- `Window:SelectTab` is the only authority that changes page visibility or the active tab.
- `Tab:Activate`, native Overview, Settings, and search result focus all request navigation through that authority.
- Search is non-destructive: it indexes and highlights matches but never hides tabs, sections, controls, categories, or pages.
- Every component inherits the same visibility, lock, loading, tooltip, nested-content, and cleanup lifecycle.
- Addons use an explicit `Init -> Start -> Stop -> Unload` lifecycle and are released before the UI is destroyed.
- The single-file public artifact remains intentional for loadstring compatibility; subsystem contracts and validation checks keep it maintainable.

## Source contract

`RenLib.lua` is canonical. `RenLibBêta.lua` and `RenLibTesting.lua` must be byte-identical before publishing. `Showcase.lua` is the interaction smoke test and public example.

## Reference policy

Luna and Starlight are visual and interaction references. RenLib uses an original implementation and keeps its public API stable. Reference repositories are studied for system-level lessons—density, navigation hierarchy, feedback, device behavior—not copied to inflate the codebase.

Related: [[../Golden Rule - Feature Completion]], [[Feature Completion Checklist]], [[../Design/Visual System]].
## V6.3 composition layers

- `ThemePresets` provides semantic color tokens including a third accent stop.
- `GradientRegistry` accepts any number of theme keys and rebuilds color sequences live.
- `MaterialRegistry` owns solid and frosted transparency for each registered surface.
- `SetMaterialMode` owns the Lighting blur lifecycle and synchronizes every registered surface.
- Tabs expose a responsive header offset used by the dashboard hero.
- Controllers can own a nested surface and reparent other controllers into it.
- Section and page layout updates remain the single source of truth for expanded heights.

The material registry and blur effect must always be cleared by `Unload()`.
