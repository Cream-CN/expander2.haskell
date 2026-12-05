# FOS 族本地释放记录

## 1 方式

用 `tools/fos_hash_diff.py` 对发布包做 SHA-256 差异释放。发布包由云电脑上的 `repo/` 生成：

- `payload/`：按仓库相对路径存放的 32 个新增文件；
- `manifest.json`：每个文件的 SHA-256 与字节数；
- `registry_fos.patch`：`src/OmegaY/Registry.hs` 的参考 diff。

## 2 脚本行为

```powershell
python tools\fos_hash_diff.py --source <payload> --target . --apply
```

- 默认 dry-run，只打印 `create/update/skip`；
- 先校验 manifest 里每个源文件的 SHA-256 与字节数，包损坏则整体拒绝；
- 逐文件比较目标哈希：相同跳过，缺失新建，不同则先备份到 `.fos-backup/<UTC 时间戳>/` 再覆盖；
- 拒绝绝对路径、`..` 与盘符路径。

## 3 本次结果

- 第一次 dry-run：`create=32 update=0 skip=0`；
- 第一次 apply：`create=32 update=0 skip=0`；
- 第二次 apply：`create=0 update=0 skip=32`，幂等；
- 32 个文件全部为新增，没有覆盖任何已有文件，因此备份目录为空。

`src/OmegaY/Registry.hs` 没有走整文件覆盖，而是按 patch 手工加了三处：

1. `import qualified OmegaY.Fam.FOS.Family as FOS`；
2. `notationPool` 末尾 `++ FOS.familyNotations`；
3. `idOrder` 末尾 `"fos-ordseq"`、`"bfos-l1"`。

同时把头部与 `idOrder` 注释的 119 改为 121。这样保留了本地对 Registry 的其他改动。

## 4 本地验证

Windows、GHC 9.14.1：

```powershell
.\build.ps1
.\build\expander2-hs.exe --list | Select-String 'fos-ordseq|bfos-l1'
python docs\FOS\smoke.py --bin .build\expander2-hs.exe
ghc -O0 -isrc -outputdir .build-fos-unit -o .build-fos-unit\fos-unit.exe test\fos_unit.hs
.\.build-fos-unit\fos-unit.exe
```

结果：

- `build.ps1` 编译 112 个模块，链接 `.build\expander2-hs.exe`；
- `--list` 可见 `fos-ordseq`、`bfos-l1`；
- `smoke.py`：`cases=141 fail=0`；
- `fos-unit.exe`：6 项断言全过。

样例：

```text
(0,1,2)[3]   = (0,1,1,1)
(0,1,0)[1]   = (0,1)
```

## 5 未提交

本次释放只写工作树，没有 `git add` / `git commit`。`git status` 显示：

- `M src/OmegaY/Registry.hs`
- `?? FOS_交付说明.md`
- `?? docs/FOS/`
- `?? src/OmegaY/Fam/FOS/`
- `?? test/corpus/fos_bfos_l1.txt`
- `?? test/corpus/fos_ordseq.txt`
- `?? test/fos_unit.hs`
- `?? tools/`

`.gitignore` 增加了 `/.fos-backup/`，避免后续差异释放的备份进入版本库。

## 6 2026-12-04 增量（FOS 2.0）

收到《FOS 2.0 (1).docx》后新增：

- `docs/FOS/SPEC_FOS2.md`：2.0 全量规则抽取；`OPEN.md` 1.5/1.6、`PLAN.md` 表 1 与 4.5 同步；
- `src/OmegaY/Fam/FOS/Nested.hs`：阶/值/自然数按阶展开/父项/PS_k/次序列/根集；
- `src/OmegaY/Fam/FOS/FOS812.hs` 与 id `fos812-l1`（一阶片段，域同 `bfos-l1`）；
- `test/corpus/fos_812_l1.txt`（22 条）、`test/fos_unit.hs` 扩到 22 项、`smoke.py` 三条语料。

验证（Windows 原生 GHC 9.14.1，CLI-only 入口；完整入口的 `OmegaY.Tui.Term` 依赖 `System.Posix`）：

```text
cases=207 fail=0
fos-unit: all ok（22 项）
```

完整 `fos812`/`fos910`/`fos911` 仍未注册，阻塞点见 `OPEN.md` 1.5.3。

## 7 2026-12-04 增量二（[Preview] 双读法）

应委托方要求，对 `OPEN.md` 1.5.3 的四条语义歧义各做两种读法，新增 `src/OmegaY/Fam/FOS/Preview.hs` 与 8 个 `[Preview]` 记号（`pv812-ps-strict/loose`、`pv812-one-struct/value`、`pv812-root-direct/proj`、`pv812-pad-off/on`）。共享行引擎的明示近似列在 `OPEN.md` 1.7；这些 id 是假设版，不是规范实现。

验证：`cases=495 fail=0`；`fos-unit` 30 项全过（含 `preview/*` 分歧断言）。

## 2026-12-05 补充轮（云主机验证）

- 新增 `src/OmegaY/Fam/FOS/RowEngine.hs`（Variant 参数化行引擎，覆盖 812/729/729rev/910/911）与 `PreviewPPMPN.hs`（pPMPN 坐标模型：父项/右腿/左腿四分支/根项/末列展开）。
- `Preview.hs` 改为复用 RowEngine；`[Preview]` id 共 26 个（pv812 ×8、pv729/729rev ×4、basis/ret ×4、pv910 ×3、pv911 ×3、pv-ppmpn ×4）。
- 注册 18 个新 id（`Family.hs`/`Registry.hs`/`NotationTable.hs`）。
- 验证（GHC 9.14.1 / Ubuntu 22.04）：`cases=783 fail=0`；`fos-unit` 36 项全过（含 `pv729/*`、`pv910-vs-911/*`、`ppmpn/*` 分歧断言）。

## 2026-12-05 二档补完（Z-4 / Z-7 / Z-8，云主机验证）

- 新增 `src/OmegaY/Fam/FOS/Remainder.hs`：812 §2.2.1/§2.2.2（链节余项）、§2.3（祖父余项）、§2.4.2（根集余项）、§3.1①②③（余项提前）、§3.3③（舍弃策略）。
- `RowEngine.hs` 重构为单一展开链 `expandRowWith`：`Nothing` 保持原行为，`Just RemPolicy` 启用余项；新增 `remainderReport`（余项诊断）与 `previewBody`（供断言直接比较）。
- 新增 12 个 `[Preview]` id（`[Preview]` 共 38 个）：
  - 整链：`pv812-rem-map0`、`-map1`、`-drop-del`、`-drop-zero`、`-ret1`、`-retmax`
  - 诊断：`pv812-remdump-map0`、`-map1`、`-drop-del`、`-drop-zero`、`-ret1`、`-retmax`
- 实测分歧：Z-4 在 `(1,(1,2,1),(1,2),(1,2,1,2))` 等 35 个行上余项集不同；Z-7 在合成 3.1②（行 `(1,2,3,4)`、根集余项 `{1,3}`、祖父余项 `{1,2}`）上得 `(1,2,4)` / `(1,2,0,4)`；Z-8 在 `(1,1)+ₚ(1,1,2)` 上得 `(1,1,1,2)` / `(1,1,2)`。
- 诚实记录：整链输出上 Z-7/Z-8 的两种读法在 2500 个结构化行上未观察到差异（3.1② 极少成立，且提前后还要过 2.4.3 复检），差异在诊断与模块层可观测。
- 验证（GHC 9.14.1 / Ubuntu 22.04）：`cases=1071 fail=0`；`fos-unit` 42 项全过。
