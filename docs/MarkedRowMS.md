# ΩMS: omega-marked-row matrix system

`omega-marked-row-ms` (display name `ΩMS`, MN group) is a candidate notation
ported from the reference JavaScript definition (`Ω行DBMS试作.js`, v0.5).
It is registered last in `idOrder` because it is not part of the C++
`kMetaArray` order yet.

## Input

The canonical input is a matrix of marked rows:

```
()(1^1)(2^1,1^2)
```

Each column is a parenthesised list of `mark^row` cells. A row is a count
code (`1,2,1`), a nested matrix (`(1^1)(2^1)`), or a CNF ordinal
(`ω^{ω+1}`). A bare count sequence such as `1,2,3` is read as the count
code and decoded. `Limit` and `Limit[n]` denote the standard limit.

## Engine

The implementation keeps the reference semantics rather than an external
expander:

- a column is a list of `(parent, row)` cells; appending it walks the row's
  ancestry inside the parent grid, so stored rows are the full chain;
- every grid is rebuilt from the actual left environment (seeds, above,
  below, origin, layer, prev, section);
- the count inverse reconstructs columns from counts by choosing parent
  candidates in strictly decreasing value order;
- `down`, `transport`, `path` and insertion ceilings follow the reference
  definitions, including the `INSERTION_SEAM` check;
- `FS` validates before and after expansion and requires strictly
  decreasing counts; `RESOURCE_LIMIT` aborts at 3,000,000 tick operations
  (the reference default).

CNF is display-only: a row is printed as an ordinal when its forest reading
exists, otherwise as its count code.

## Verification

`test/corpus/markedrow.txt` holds a small corpus and
`test/golden_markedrow.json` holds the reference outputs; both are replayed
by `test/check_markedrow.py` in CI. The port was differentially tested
against the JavaScript definition on 969 cases (count codes up to length 5,
three display modes, terms 1-3, `Limit[1..5]`): every successfully expanded
case matched byte for byte, and every rejected case was rejected on both
sides.
