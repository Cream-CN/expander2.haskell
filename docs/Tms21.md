# TMS2.1.120822: Tree Matrix System 2.1

`tms2.1.120822` is the Tree-group notation for TMS2.1 (Tree Matrix System
2.1, 120822). It is a Haskell transcription of Alice's
`TMS2.1-ne-rewritten.js`; only the notation-facing part is kept: parse,
display and `FS`.

## Input

A matrix is a sequence of parenthesised columns:

```
()(1^(1^1))(2^(2^2))(3^(3^2))
```

A cell is written `p#i^(b^h)` or, when the parent index is omitted,
`p^(b^h)`. Here `p` is the parent column, `i` the parent item (zero-based),
`b` the target column of the second parent, and `h` the height. The old
spelling `p^(b^h)#i` is accepted as well. `#i` may be omitted only when the
left parent column has a single item; otherwise the cell is rejected.

`Limit` and `Infinity` denote the standard limit. `0` and the empty string
denote the empty matrix.

## Expansion

`FS n` applies `extendAfterDecrement` `n` times and drops the last column
of the result, matching the reference definition. A step first builds the
decremented column of the last item (left parent, second parent, sibling
heights, copies of the parent column), then copies the columns between the
parent and the end, links the copied items, covers the source items and
finally normalizes the columns from left to right.

The implementation follows the reference data layout: an item stores
`(pcol, pidx, b, h)` with `EMPTY = -1` and `PENDING = -2`; columns are
lists of items and expression are lists of columns.

## Scope

The JavaScript file also contains counting, inverse counting, diagram and
HTML helpers. They are not ported: an expander2 notation has a single text
representation, and the CLI only calls parse -> `FS` -> display.

## Verification

The port was differentially tested against the JavaScript definition:

- 304 fixed cases (`Limit` 0-9, terms 0-8, empty-column variants,
  `limitCols(k)` evolution and prefixes): 304/304 identical;
- 18,154 random/mutated cases: 18,154/18,154 identical after the last fix
  (`ref2` was compared before applying the decrement/copy coordinate map);
- 50,600 longer random evolutions (up to 12 columns, up to 20 steps,
  terms 0-8): 50,600/50,600 identical.

`test/golden_tms21.json` holds 160 representative inputs and reference
outputs; `test/check_tms21.py` replays them through the Haskell binary and
is run by CI.

## Acknowledgement

TMS2.1 (120822) was written by Alice as `TMS2.1-ne-rewritten.js`.
