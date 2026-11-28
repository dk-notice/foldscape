# How KIFS fractals work

## The idea

An iterated function system (IFS) defines a shape as smaller copies of itself. A Menger sponge is
20 copies of itself, each ⅓ the size. Drawing it by copying would need 20ⁿ copies after n levels.

The kaleidoscopic trick runs it backwards: transform the *point*, not the shape. Mirror folds map every
copy onto one "fundamental" copy, so each point follows a single path. Like a kaleidoscope: one wedge
plus mirrors looks like a whole pattern.

## A fold

For a plane through the origin with unit normal **n**:

    p ← p − 2·min(0, p·n)·n

If the point is behind the plane, reflect it to the front. Otherwise leave it alone.
`abs(p.x)` is the same fold across the x = 0 plane.

## One iteration

1. Fold through each plane in turn (2–7 planes).
2. Rotate: `p ← R·p` (the post-transform).
3. Scale away from a centre **c**: `p ← s·p − (s−1)·c`, with s > 1.

Points near the centre keep getting folded back in. Points away from it get pushed further out.
The points that stay bounded are the fractal.

## The distance estimate

Folds and rotations don't change distances. Only scaling distorts them, by exactly s per iteration.
After n iterations, with a final shape of radius r:

    d = (|p| − r) / sⁿ

This is a safe lower bound on the distance to the surface. That's why KIFS is cheap and stable
compared with the Mandelbulb or Mandelbox, which need a running derivative.

## Sphere tracing

Step along each camera ray by d until `d < ε·t`, where t is the distance travelled and ε is about
one pixel's angular size. That keeps detail pixel-sharp at every depth. The surface normal is the
gradient of d, from finite differences.

## Menger example (Metal)

```metal
float de(float3 p) {
    const float s = 3.0;
    for (int i = 0; i < 12; i++) {
        p = abs(p);                           // 3 axis folds
        if (p.x < p.y) p.xy = p.yx;           // diagonal folds
        if (p.x < p.z) p.xz = p.zx;
        if (p.y < p.z) p.yz = p.zy;
        p = s * p - (s - 1.0) * float3(1.0);  // scale about corner
        if (p.z < -0.5 * (s - 1.0)) p.z += s - 1.0;  // Menger-specific: cuts the holes
    }
    return (length(p) - 1.5) * pow(s, -12.0);
}
```

## Colour

Record which folds actually reflected the point. Blend a colour per fold plane from that record.
Orbit traps (the closest the point came to some shape during iteration) and the surface slope are
other useful colour sources.

## Path tracing, briefly

- Start rays at the camera. At each hit, bounce in a random direction (cosine-weighted for matte
  surfaces) and multiply the path's throughput by the surface colour.
- **Next event estimation:** at every hit, also send a shadow ray straight at the sun. Without it, a
  small bright light is almost never hit by chance, and the image stays noisy.
- Average many samples per pixel. Reset the average whenever anything changes.

## The key design rule

The only fractal-specific code is the distance estimate. Everything else (marching, lighting, lens, post)
only asks "how far am I from the surface?" Keeping that boundary clean lets new formula families slot in
without touching the renderer.
