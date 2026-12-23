# CranKlown

A crank-powered clowns-and-balloons game for [Playdate](https://play.date). Two
clowns take turns in the air — slide the seesaw under the falling one, catch him
on the raised end, and the plank flips to catapult his partner into three rows of
balloons. How far out on the end you catch him decides how high his partner
flies, and only a catch right on the tip reaches the top row.

**[Get it on itch.io →](https://kurbelgeist.itch.io/cranklown)**

## Controls

| Input | Action |
| --- | --- |
| Crank | Slide the seesaw — one revolution sweeps the whole tent |
| D-pad Left/Right | Slide the seesaw (works alongside the crank, always) |
| A | Call the next clown off his platform |
| B | Flip the plank while a clown is in the air |

## Building

Requires the [Playdate SDK](https://play.date/dev/) (`pdc` on your PATH).

```sh
pdc source CranKlown.pdx
open CranKlown.pdx   # launches the Simulator on macOS
```

`build_waves.py` compiles `waves/waves.txt` into the generated
`source/waves.lua` — run it after editing the wave table, it exits non-zero on a
curve it does not like. `generate_assets.py` (Python 3 + Pillow) regenerates the
launcher card set and the store art from the illustrations in `../art/source/`.

## Tests

```sh
lua tests/test_model.lua    # rows, seesaw, clown ballistics
lua tests/test_game.lua     # the controller, headless, no stub needed
lua tests/test_render.lua   # every draw path, playdate stubbed
```

`game.lua` and everything under `model/` never touch the `playdate` global, so
the whole rules engine runs under stock `lua` with no stub at all. `main.lua` is
the only file that talks to the hardware.

## Design notes

- **The lever arm is the skill.** Landing on the raised end launches; landing on
  the flat of the plank is a weak rebound with no launch and no aim; missing the
  plank is a splat. Where within the end zone he lands sets the launch height,
  and the plank's own velocity sets the aim, so the shot is fully deterministic —
  period reviews complained the arcade's trajectories felt random.
- **Ink density is the value scale.** Solid black is worth most, 50% dither
  next, outline least — that is the 100/50/20 balloon scoring table drawn rather
  than written, and the same rule dresses the marquee and the results banner.
- **Difficulty is a time scale, not just scroll speed.** Row speed changes how
  hard the balloons are to hit but cannot threaten the player at all, since the
  only way to lose a clown is to miss the plank. Each wave multiplies gravity by
  k² and every launch velocity by k, which leaves each trajectory's shape and
  apex identical while the flight happens k times faster.
- **A thud always imparts horizontal motion.** Damping it to zero let a clown
  bounce in a fixed column forever — alive, scoring nothing, and unable to die,
  so the run could not end.

## Credits

An original game by Kai Kunze, made as an homage to Edward Valeau and Howell
Ivey's arcade classic *Circus* (Exidy, 1977) — a game played with an analog
spinner on a black-and-white monitor, which is to say a game already written for
the Playdate's crank and screen. Designed from public documentation; all code
and art original.

## License

[MIT](LICENSE)
