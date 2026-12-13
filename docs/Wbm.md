# WBM: wired Bashicu matrices

`wired-bashicu-matrices-20261212` (display name `WBM`, group `WBM`) is ported
from the reference JavaScript definition `WBM.ne-rewritten.js`, defined by
Sigmoid. It is registered last in `idOrder` because it is not part of the C++
`kMetaArray` order yet.

Only the expansion kernel is ported: the JS `read` / `returns` / `widen` /
`reduce` / `recover` chain and the text surface that feeds it (count sequences,
column lists and the `S<n>[i]...` sugar). Not ported: the `TOP = null` branch
and its `Limit of WBM` spelling (also `TOP` / `WBM` / `∞`), the `"0"` / `∅`
empty-set input branch (an empty matrix still *prints* as `0`), the web budget
(`budget()` and every `tick()` call served only the browser stop button; at
`stop = Infinity` the JS behaviour is what is reproduced here), and the display
layer (`matrix` / `matrixTeX` / `diagram` / `mountain` / `compare`).

## Input

A matrix is a sequence of columns `[d, P, q, b, a, M]`:

- `d` — the number of rows of the column;
- `P` — the parents, bottom to top, each the index of an earlier column;
- `q` — the number of rows available for expansion;
- `b`, `a` — the position pair; `b === a` marks the column;
- `M` — wires, each `[k, u, v]` connecting row `k` of column `u` to row `k` of
  column `v`.

Three spellings are accepted, exactly as in the JS `parse`:

- a count sequence, `1,3,5,8`, `1 3 5 8`, or `1,2,4`; each entry is a column
  height and the matrix is rebuilt by `recover`, which keeps only standard
  matrices (the rebuilt list must print back to the same input);
- a column list, `[][2:0;1;0][2:1,1;2;1]`, where a group `[d:P;q;b;a;...]` only
  reads `d` and `P` and the rest is validated by the same round-trip; the
  trailing `;...` part is the wire list (`1→1,2→2`);
- `S<n>[i][j]...`, i.e. seed `n` followed by one `widen` step per bracket.

Empty matrices print as `0`; `S4[3][1]` is the pre-expanded seed spelling.

## Engine

Write `w[i][j]` for the weight of column `i` at row `j` (0-based from the
bottom): `w[i][j] = 1 + w[P[i][j]][j]` when the parent column at that height
reaches row `j`, and `1` otherwise. The entry of a column is
`digit(i) = (d_i or 1) + w[i][0] - 1`, and `counts(A)` is the digit of every
column.

`returns(A)` is the reverse "return wire" search over the last column `x`:

- only the columns `lo..x` take part, where `lo` is the smallest index whose
  `d` reaches the top row of `x` (`lo >= x` returns no wires);
- for every height `k = 1..d_x` it searches compressed tuples `(p, v, f, g)`
  — `p` a column, `v` its parent at that height, `f`/`g` the weights — in a
  breadth-first order, keeping the smallest `p` per key and skipping tuples
  whose `p` is itself reached;
- marked columns contribute the full pair table `[k, u, u]`, so a marked column
  wires to itself at every height;
- the output is `[k, u, v]` for each found `(k, u, v)` plus, for every height,
  an extra wire `[k, z, x]` where `z` runs over the columns of `vs` that no
  found wire covers (`vs` being the spine of the last column).

`widen(A, n)` appends `n` blocks, block `b` (1-based) copying the tail
`A[p..x]` (`p = P[x]`, `r = length P - 1`):

- column `u < p` of the block copies `A[u]`, its parents shifted by `b - 1`;
- column `p` copies `A[p]` with its first `r` parents shifted and the rest taken
  from `A[p]`'s own parents (the "parent chain" fixpoint);
- every copied column keeps its `q`, `b`, `a` and gets its wires remapped:
  wires inside the block are shifted, wires pointing at the last column become
  `[k, z, copy]` with the fresh return set from `returns`;
- the block ends with one extra column `[d_x, P[x], q_x, x, x, M]` holding the
  reversed wires.

`reduce(counts, target)` walks the columns of the rebuilt matrix: a column
whose `digit` is at most `target` is replaced by `seed(target)`, otherwise the
shrink stack pops parents until the digit fits, subtracting from the row count
`q` as it goes. `recover(word)` rebuilds the matrix column by column, `widen`ing
every intermediate column with `stop = i` so that the shape of the previous
columns is reused.

## Guards

The JS limits are kept as resource guards, reported as illegal expressions.
Every message is the JS `ok()` text in English (the CLI writes errors to a
console code page that mangles non-ASCII text):

| JS text | port message | when |
| --- | --- | --- |
| `需要自然数指标` | `wbm: term must be a positive integer` | CLI `term < 1` (the kernel itself accepts `n >= 0`) |
| `WBM 网页层数上限` | `wbm: layer count above the limit` | `n > MAX_D + 2` in `seed`, or `word[1] > MAX_D + 1` in `recover` |
| `WBM 网页列数上限` | `wbm: result above the column limit` | the widened matrix would pass 4096 columns |
| `WBM 网页表格容量上限` | `wbm: table above the size limit` | more than 350000 units (`parents + 3 per wire + 1 per column`) |
| `WBM 网页列数上限` | `wbm: input above the column limit` | more than 4096 count entries, or a list with more than 4096 groups |
| `计数须由 1 开始，每列均为正整数` | `wbm: counts must start at 1 and be positive` | a count sequence starting elsewhere or holding a non-positive entry |
| `第 i 列不属于标准式（从 0 计）` | `wbm: column <i> is not standard` | the rebuilt matrix is not standard at column `i` |
| `WBM 网页输入过长` | `wbm: input too long` | over 2 500 000 chars, or one count entry longer than 1500 digits |
| `WBM 网页展开次数上限` | `wbm: expansion count above the limit` | more than 4096 brackets after `S<n>` |
| `WBM 列表不符合标准式` | `wbm: column list is not standard` | a group header that does not read back, a parent out of range, or a list that does not round-trip |
| `请输入计数序列、列表、S4[3][1] 或 TOP` | `wbm: expected a count sequence, a column list, or S<n>[...]` | none of the three spellings |
| `WBM 网页计算上限，请减小指标或宽度` | — | the web budget, dropped with `budget()` |

Two internal invariants are also guarded: `wbm: parent column out of range`
(the kernel indexes an earlier column only) and `wbm: last column has no parent`
(the text surface only widens non-empty matrices). `MAX_UNITS` is checked at
every column append, as `tick()` did in the JS `widen`.

## Verification

`test/golden_wbm.json` holds 84 cases whose expanding entries come from the JS
reference, replayed by `test/check_wbm.py` in CI. The port was differentially
tested against the reference on more than 20000 cases across three surfaces
(count sequence, column list, and parse round-trip), including every seed
`S1..S6` with terms 0..3, the exhaustive count sequences up to length 6, random
matrices with up to 6 rows and 40 columns, and the exact limit boundaries;
every expandable case matched byte for byte. A first version built the rows of
`towers` in the wrong order and was caught by `1,2,4`; the fix and a re-run of
the whole corpus are part of that comparison. Empty matrices print `0`, but
`0`, `∅`, `TOP`, `∞`, `WBM` and `Limit of WBM` are rejected by design, and the
rejection is pinned in the golden file.
