# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Curve Editor: Sun brightness jumps at a key with the sun switched off** (noticed
  2026-12-27 in step 71b-2b's review; not reproduced in the app, read from the code). Since
  step 71b-1 the blend fades the sun to 0 towards a key where it is off, but
  `Timeline.curvePlot` ends the segment at the key's stored brightness, so the curve drops
  and then leaps to a value the picture never shows. First guess at the fix: `isPresent`
  (the sun's switch) and `valueWhenAbsent: 0` on the `sunBrightness` curve parameter, as step
  71b-2b gave Sky brightness and Emissive multiplier; an extra light's brightness with its
  `isOn` off probably needs the same.
