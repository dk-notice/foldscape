# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Curve Editor: a flat curve of a percent setting, typed past its usual span, is drawn on
  an axis of about ±50 %** (noticed 2026-12-27 in step 72-3's review; read from the code,
  not reproduced in the app). `YScale.fit` (`TimelineCurveEditor.swift`) gives a flat curve
  outside the setting's `defaultDisplayRange` a span of at least ±0.5 in model units, which
  for a fraction shown as a percentage (Aperture, Grain, Chromatic and Depth aberration) is
  ±50 percentage points. Step 72-3 widened Aperture's and Chromatic aberration's spans to
  their bars, so only typed values reach it (Aperture past 8 %, Chromatic aberration past
  2.5 %, Grain past 5 %, Depth aberration past 0.5 %). First guess at the fix: make the
  floor a share of the setting's default span, not 0.5.
