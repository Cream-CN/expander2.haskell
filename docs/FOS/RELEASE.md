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
