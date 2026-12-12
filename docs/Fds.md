# FDS: fan-descendant sequence

`fds-fan-descendant-20261212` (display name `FDS`, group `FDS`) is ported from
the reference JavaScript definition `FDS.ne-rewritten.js` (its own display name
there is `FDS · 扇列`). It is registered last in `idOrder` because it is not
part of the C++ `kMetaArray` order yet.

Only the expansion kernel is ported: the JS `expand(a, n)` / `FS(a, n)` pair.
Not ported: the `TOP = "Limit"` branch, the `∅` / `()` empty-set parsing in
`read()`, the display helpers `plain` / `heights` / `counts` / `restore` /
`graph`, and the registry metadata `compare` / `is_limit` / `init`. The `cap`
argument of the JS `expand` only served `restore()` and is dropped with it; at
`cap = Infinity` the JS behaviour is exactly what is reproduced here.

## Input

An address sequence: entry `i` (0-based) is the 1-based position of the parent
of position `i + 1`, and `0` is the root, so `0 <= a[i] <= i`. `0,1,2` is the
trunk, `0,1,1` sits below `0,1`, `0,0,2` is a root child with a grandchild.
Positions are counted from 1; the sequence itself is written as the usual
comma-separated list, and an empty sequence is printed as `[]`.

## Engine

For `a` of length `length`, let `p` be the last entry, `q = a[p-1]` and
`d = length - p`. The output starts as `a` without its last entry and is then
extended by `n` blocks:

- `fan` holds when the first `p` entries are exactly `0,1,...,p-1`; then block
  `b` spreads every entry of the tail into `b` entries, so the result has
  `d * n (n+1) / 2` new entries;
- otherwise every block copies the tail once, giving `d * n` new entries.

Each new entry takes its parent from three sources: `x <= q` keeps the old
parent, `q < x < p` uses `right[x] + (b-1) * d` (the rightmost descendant of
`x`, shifted once per earlier block), and `x >= p` uses the copy of the old
node `x` inside the new block, `start + (x-p) * width + r`. `right[]` is only
built when `q + 1 < p`, which the fan case rules out, so the middle branch and
the table always come together. The result length is known before the first
write (`out.length + d * (fan ? n(n+1)/2 : n)`), so the output array is
allocated once.

## Guards

`MAX = 60000` bounds both the input length and the result length, as in the JS
source. Illegal input raises an error that `OmegaY.Guard` reports as an illegal
expression:

| condition | message |
| --- | --- |
| `n < 0` | `fds: term must be a non-negative integer` |
| `length a > 60000` | `fds: input too long` |
| some `a[i]` outside `0 <= a[i] <= i` | `fds: input is not a legal address sequence` |
| result length `> 60000` | `fds: result too long` |

The first and last messages are the JS `ok()` texts `指标应为非负整数` and
`结果过长` in English, because the CLI writes errors to a console code page
that mangles non-ASCII text. The two input checks are new: the JS `read()`
rejected malformed text, but its kernel indexes out of range for such input and
the CLI parser (`OmegaY.Parse.parseSequence`) accepts it, so the port refuses it
instead of reproducing the JS garbage. `n = 0` and an empty sequence return the
input without its last entry (resp. the empty sequence), exactly as in the JS
kernel; the shared sequence front-end rejects an empty input before the kernel
runs.

## Verification

`test/golden_fds.json` holds 203 cases whose expected outputs come from the JS
reference, replayed by `test/check_fds.py` in CI. The port was differentially
tested against the reference on 1084 cases (lengths 1-90, terms 0-60000, the
exact `MAX` boundary, fan and non-fan shapes, and every branch of the inner
loop): all 1080 expandable cases matched byte for byte, and the 4 rejected
cases were rejected on both sides. On illegal address sequences the two sides
disagree by design: the reference returns silent garbage (`0,NaN,NaN,3,...`),
the port reports `fds: input is not a legal address sequence`.
