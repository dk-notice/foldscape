# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **`OrbitBenchmark` reports `0–1 frames` on very slow (>300 ms) `Full` preview runs** (seen 2026-12-21 while verifying `scripts/benchmark.sh` on `Fossil Reliquary` at `3566×2248`, `preview=full`): `Fossil Reliquary (Full/Raw)` logged `GPU 305.1 ms` and `0 frames` over 2 s, and `Fossil Reliquary (Full/Denoise)` logged `GPU 341.1 ms` and `1 frames` over 5 s, while faster scenes (`Default`, `Obsidian Geode`, `Bioluminescent Cavern`, and all four under `Auto/Denoise`) logged expected frame counts. Reproduced twice (Raw and Denoise); first guess is `CAMetalDrawable.presentedTime` returning `0` (dropped) or `addPresentedHandler` lagging/skipped under macOS's compositor when GPU frames exceed ~250–300 ms.
