# wSelfY 1.1.01: self-indexed Ω-Y sequence

`omega-self-y-1101` (display name `wSelfY 1.1.01`, Y-sequence group) is the
Haskell port of the expansion engine inside `Ω-Y展开器_1.1.01.html`. Only the
core expansion is kept: the mountain diagram, the SVG view, the JPG export and
the web worker are dropped, and the four engine blocks are transcribed
function by function. The reference is a self-indexed Ω-Y:
a bad root row is expanded by the same engine that consumes it, so row
arithmetic and expansion share one implementation.

The original author of the reference file could not be traced; see the
acknowledgement list in `README.md`.

## Input

A sequence of positive integers, in any of the separators the CLI accepts:

```
1,3
```

The term is the number of copies of the bad part; the CLI requires a positive
term, the engine itself also accepts `0` (delete the last entry). A sequence
must start with `1`, has at most 1200 entries, and every entry has at most
1000 decimal digits.

## Engine

The port keeps the reference control flow rather than an external expander:

- rows are opaque words of natural numbers; `compare`, `add`, `gap` and the
  boundary test follow the reference word arithmetic, with the same
  `MAX_SAFE_INTEGER` normalisation;
- the base case (`[1,2]` and below) is expanded by the 1-Y machine embedded in
  the reference, and the result is cross-checked against the general path
  (`OMEGA_BASE_MISMATCH` when they disagree);
- the general path builds the mountain (ancestor climb, strictly rising rows),
  takes the difference columns, and copies the bad part block by block,
  re-planning each copied column from the segment boundaries;
- a copied column is accepted only when it is rebuilt from its own ancestors
  (`Y_GRAFT_CANONICAL`), keeps the height ordering of the block
  (`Y_BLOCK_PLAN`), and does not conflict with the column to its left;
- row steps are memoised per cap `[1,b+1]`, and expansion results per sequence
  prefix with their bad-part length.

Resource guards are deterministic: 8,000,000 operations, 350,000 mountain
nodes, 1200 columns and 1000 digits (`OMEGA_RESOURCE`, `SELF_ROW_RESOURCE`,
`OMEGA_COLUMN`, `OMEGA_DIGITS`). The reference additionally aborts on wall
clock (6 s per row step, 20 s overall); those two budgets are not reproduced,
because they change which guard fires with machine speed. Inputs that are
rejected by the node or operation budget here are rejected by the wall-clock
budget there.

## Verification

`test/golden_selfy.json` holds 131 cases whose expected output was produced by
the reference JavaScript definition; `test/check_selfy.py` replays them through
the binary in CI. Beyond that corpus the port was tested differentially against
the reference on 11 handwritten cases, 63 exhaustive cases (length ≤ 3, entries
≤ 4, term ≤ 2), and 620 cases of length 2-4. Every case where both sides
produced a sequence produced the same sequence; the remaining ones hit a
resource guard on both sides, sometimes a different guard, as described above.
