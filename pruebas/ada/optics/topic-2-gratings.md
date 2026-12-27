# Topic 2 — Diffraction gratings

## On one page

| Formula | What it says |
|---|---|
| d·sin θ = m·λ | Where each maximum falls |
| R = m·N | What separates two colours: order times slits |

- **Order**: how many wavelengths of difference there are

## 1. What a diffraction grating is

Lots and lots of equal slits, very close together: hundreds per millimetre. The maxima fall at the same angles as with two,
but they’re **much sharper**, and that’s why it’s good for separating colours.

- `d` comes from the lines per millimetre: with 500, `d = 1/500 mm = 2 µm`.
- The order can’t be whatever you like: `sin θ` never goes above 1, so `m ≤ d/λ`.

## 2. Telling two colours apart: the resolving power

`R = λ/Δλ = m·N`, where `N` is the number of slits lit up. The two sodium lines (589.0 and 589.6 nm) need `R ≈ 982`: in the
first order that takes about a thousand slits; in the second, half as many.

## 3. How it differs from a single slit

A slit of width `a` has **minima** where `a·sin θ = m·λ`. The grating, with its `d`, has **maxima** there. The formula
is the same and says the opposite: it’s the classic mistake.

## 4. A grating problem, step by step

The question almost always gives the lines per millimetre and the colour, and asks for an angle.

**First**, the spacing: `d = 1/N`, with the lines per metre. With 600 per millimetre, 1.67 µm.

**Second**, the order. If it doesn’t say, the first one.

**Third**, the sine: `sin θ = m·λ/d`. For 500 nm:

| Order | sin θ | θ |
|---|---|---|
| 1 | 0.30 | 17.5° |
| 2 | 0.60 | 36.9° |
| 3 | 0.90 | 64.2° |

**Fourth**, the one people forget: check that the order exists. The fourth would need a sine of 1.2, and there’s no such thing.

**Fifth**, the screen: at a distance `L`, the spot falls at `L·tan θ`. With angles this big you can’t swap the tangent for the sine.
