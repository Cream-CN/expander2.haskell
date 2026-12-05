#!/usr/bin/env python3
"""TUI 端到端测试：在伪终端里驱动 expander2-hs，验证 提示符 → tui → 展开/折叠/查找/帮助 → Ctrl+X 退回。

用法：python3 test/tui_pty_test.py [.build/expander2-hs]

判定方式：积累原始输出用于等待关键文案；对界面元素的断言一律取「最后一帧」
（从最后一个 ESC[H 起，即一次整屏重绘）后再剥掉 ANSI，避免多帧叠加导致误判。
"""
import os
import pty
import re
import select
import struct
import subprocess
import sys
import fcntl
import termios
import time

BIN = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".build/expander2-hs")
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b[()][A-Za-z0-9]|\x1b[=>]")


def strip(s: str) -> str:
    return ANSI.sub("", s)


class Session:
    def __init__(self, bin_path, rows=34, cols=110):
        bin_path = os.path.abspath(bin_path)
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.environ["TERM"] = "xterm-kitty"
            os.execvp(bin_path, [bin_path])
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
        # 缓冲区必须存 bytes：macOS 的 pty 缓冲区很小，整屏重绘会被切成多次 read，
        # 按次 decode 会把切在读取边界上的多字节字符永久替换成 U+FFFD，中文断言
        # （如“已展开”）从此再也匹配不上。整段累积 bytes、比较时再整体 decode。
        self.buf = b""

    def text(self) -> str:
        return self.buf.decode("utf-8", "replace")

    def _read_once(self, wait=0.2):
        r, _, _ = select.select([self.fd], [], [], wait)
        if not r:
            return False
        try:
            data = os.read(self.fd, 65536)
        except OSError:
            data = b""
        if not data:
            raise EOFError(f"进程关闭了 pty；当前输出：\n{strip(self.text())[-1500:]}")
        self.buf += data
        return True

    def pump(self, seconds=0.5):
        """尽量吸干当前输出（用于让画面稳定下来）。"""
        end = time.time() + seconds
        while time.time() < end:
            self._read_once(0.1)

    def expect(self, needle, timeout=20.0):
        """等待（去转义后的）累积输出中出现 needle。"""
        deadline = time.time() + timeout
        while True:
            if needle in strip(self.text()):
                return strip(self.text())
            if time.time() > deadline:
                raise TimeoutError(f"等待 {needle!r} 超时；当前输出：\n{strip(self.text())[-2000:]}")
            self._read_once(0.2)

    def frame(self):
        """最后一帧（最近一次 ESC[H 起的整屏重绘），已剥离 ANSI。"""
        text = self.text()
        idx = text.rfind("\x1b[H")
        return strip(text[idx:] if idx >= 0 else text)

    def send(self, s: str, pause=0.3):
        os.write(self.fd, s.encode("utf-8"))
        time.sleep(pause)
        self.pump(pause)

    def reset(self):
        self.buf = b""

    def wait_frame(self, pred, timeout=6.0, what="界面"):
        """等待「最后一帧」满足 pred(frame, alltext)；慢机器上避免定长 sleep 拿旧帧误判。"""
        deadline = time.time() + timeout
        while True:
            f = self.frame()
            if pred(f, strip(self.text())):
                return f
            if time.time() > deadline:
                raise AssertionError(f"{what} 未出现，实际：\n{f[:800]}")
            self._read_once(0.2)

    def close(self):
        try:
            os.close(self.fd)
        except OSError:
            pass
        try:
            os.waitpid(self.pid, 0)
        except ChildProcessError:
            pass


def main() -> int:
    s = Session(BIN)
    try:
        s.expect("expander2-hs>")
        print("✓ 提示符出现")

        s.reset()
        s.send("tui\r", 0.6)
        s.expect("Notation Explorer Rewritten")
        f = s.frame()
        assert "表达式:" in f, "应有表达式输入行"
        assert "BMS" in f, "应有分组行"
        assert "项数:" in f and "层级:" in f, "应有设置栏字段"
        assert "说明:" in f, "应有说明行"
        assert "(0,0)(1,1)" in f, "默认表达式应为 BMS 的 (0,0)(1,1)"
        seps = [ln.strip() for ln in f.split("\n") if ln.strip() and set(ln.strip()) == {"─"}]
        assert seps and max(map(len, seps)) == 110, f"初始就应按 110 列布局（窗口尺寸查询必须生效），实际：\n{f[:300]}"
        print("✓ TUI 已进入（标题栏 / 分组行 / 设置栏 / 表达式 / 说明行）")

        # 导航区 Enter → 表达式；Enter → 重建树并聚焦树；Enter → 展开 3 个子项
        s.send("\r")
        s.send("\r")
        s.send("\r", 0.8)
        s.expect("已展开")
        print("✓ Enter 展开成功")

        # Ctrl+S 导出：应有头信息与 k: 标号
        s.send("\x13", 0.5)
        out = s.expect("已导出到 ")
        path = "ne-tui-bms-v1.txt"
        assert os.path.exists(path), f"导出文件应存在：{path}"
        body = open(path, encoding="utf-8").read()
        assert "基本列项序号" in body and "1:" in body, f"导出内容缺标号：\n{body}"
        os.remove(path)
        print("✓ Ctrl+S 导出带 k: 标号")

        # 再按一次 Enter：对已展开的根不该重复追加而应重绘；仍应看到树
        s.send("\r", 0.8)
        s.expect("已展开")
        s.wait_frame(
            lambda f, t: f.count("├─") >= 2 and "└─" in f and "▼" in f and "1:" in f and "3:" in f,
            what="树线 / 折叠图标 / 基本列标号")
        print("✓ 树线 / 折叠图标 / 基本列标号正常")

        # 向下移动到第一个子节点，再展开一层
        s.send("\x1b[B")
        s.send("\r", 0.8)
        s.wait_frame(lambda f, t: "│" in f, what="子节点展开嵌套树线")
        print("✓ 子节点展开出现嵌套树线")

        # Home 回根，Shift+Enter（kitty CSI 13;2u）= 一层展开
        s.send("\x1b[H")
        s.send("\x1b[13;2u", 1.0)
        s.expect("已展开")
        s.wait_frame(lambda f, t: "│" in f and "├─" in f, what="一层展开两层树")
        print("✓ Shift+Enter (CSI u) 一层展开被识别")

        # 折叠 Ctrl+H（kitty 发 0x08），应出现 ▶
        s.send("\x08", 0.5)
        s.wait_frame(lambda f, t: "▶" in f, what="Ctrl+H 折叠 ▶")
        print("✓ Ctrl+H 折叠显示 ▶")

        # Space 取消折叠
        s.send(" ", 0.5)
        s.wait_frame(lambda f, t: "▼" in f and "▶" not in f, what="Space 取消折叠")
        print("✓ Space 取消折叠")

        # 查找记号：/ prss Enter
        s.reset()
        s.send("/")
        s.expect("查找记号:")
        s.send("prss")
        s.send("\r", 0.6)
        s.expect("已跳转到")
        s.wait_frame(lambda f, t: "PrSS" in f and "0,0,1,1" in f, what="切换到 PrSS")
        print("✓ / 查找切换记号成功")

        # 设置栏：Tab 切过去（树 → 导航 → 设置栏），↑ 项数 3→4
        s.reset()
        s.send("\t", 0.4)
        s.send("\t", 0.4)
        s.expect("设置栏:")
        s.send("\x1b[A", 0.4)
        s.wait_frame(lambda f, t: "项数: 4" in f and "基本列: 1-4" in f, what="设置栏项数 4")
        print("✓ 设置栏调整项数成功")

        # 层级：设置栏里 ← 回绕到「层级」，↑↑ 调到 2 层展开，再回树深度展开
        s.send("\x1b[D", 0.3)
        s.send("\x1b[A", 0.3)
        s.send("\x1b[A", 0.5)
        s.expect("2 层展开")
        print("✓ 层级可调到 2 层展开")

        s.reset()
        s.send("\x14", 0.3)   # Ctrl+T 回树
        s.send("\r", 1.2)
        s.wait_frame(
            lambda f, t: "已展开" in t and ("│  ├─" in f or "│  └─" in f or "│  │" in f),
            what="2 层展开两级缩进")
        print("✓ 2 层展开产生两级子项")

        # tier-1 末子链：铺完首批 N 项后沿末子继续下钻，总子项应超过首批 N
        s.reset()
        s.send("/prss\r", 0.5)
        s.expect("已跳转到")
        s.send("\t\t", 0.3)        # 树 → 导航 → 设置栏
        s.send("\x1b[D", 0.3)      # ← 回绕到「层级」
        s.send("\x1b[B", 0.4)      # ↓ 2 → 1
        s.expect("1 层展开")
        s.send("\x14", 0.3)        # Ctrl+T 回树
        s.reset()
        s.send("\r", 1.5)
        out = strip(s.text())
        m = re.search(r"\+(\d+) 子项", out)
        assert m and int(m.group(1)) > 4, f"tier-1 末子链应超过首批 4 项，实际：{out[-400:]}"
        print("✓ 1 层展开沿末子链下钻（超过首批）")

        # Ctrl+Y 说明行开合
        s.reset()
        s.send("\x19", 0.4)
        s.wait_frame(lambda f, t: "显示说明" in f and "已收起说明行" in t, what="Ctrl+Y 收起说明")
        s.send("\x19", 0.4)
        s.expect("已展开说明行")
        print("✓ Ctrl+Y 说明行开合")

        # Ctrl+D 调试面板 + Alt+↓ 跳到有分析的子节点
        s.reset()
        s.send("\x04", 0.5)
        s.wait_frame(
            lambda f, t: "调试（Ctrl+D 关闭）" in f and "已打开调试面板" in t and "选中节点" in f and "深度 0" in f,
            what="调试面板与深度 0")
        s.send("\x1b[1;3B", 0.5)   # Alt+↓
        s.wait_frame(lambda f, t: "深度 1" in f, what="Alt+↓ 跳到深度 1")
        s.send("\x04", 0.5)
        s.expect("已关闭调试面板")
        print("✓ Ctrl+D 调试面板与 Alt+↓ 跳转")

        # 折叠节点的待展开徽标 (N)
        s.reset()
        s.send("\x12", 0.5)   # Ctrl+R 重置
        s.wait_frame(lambda f, t: "(4)" in f, what="未展开 (N) 徽标")
        print("✓ 未展开节点显示 (N) 徽标")

        # 非法表达式：错误文案不能变成子节点
        s.reset()
        s.send("\x05", 0.3)   # Ctrl+E
        s.send("\x15", 0.3)   # Ctrl+U
        s.send("abc", 0.4)
        s.send("\r", 0.5)
        s.expect("已重建展开树")
        s.send("\r", 0.8)     # 在树上展开 -> 应报错而不是插入 abc 子项
        out = s.expect("无法展开")
        f = s.frame()
        assert "├─" not in f, f"解析失败不应产生子节点，实际：\n{f}"
        print("✓ 解析错误作为错误提示，不生成树节点")

        # 恢复一个正常表达式
        s.send("\x05", 0.3)
        s.send("\x15", 0.3)
        s.send("0,0,1,1", 0.4)
        s.send("\r", 0.5)
        s.expect("已重建展开树")

        # 参数记号：改参数应重置树
        s.reset()
        s.send("/abs-bm1ynss\r", 0.5)
        s.expect("已跳转到")
        s.send("\t", 0.3)
        s.send("\t", 0.4)      # -> 设置栏
        s.send("\x1b[C", 0.3)  # 项数 -> 参数
        s.send("\x1b[A", 0.5)  # 参数 +1
        out = s.expect("参数改为")
        print("✓ 改参数后按新参数重置展开树")

        # 快捷键面板 Ctrl+K，Esc 关闭
        s.reset()
        s.send("\x0b", 0.4)
        s.expect("快捷键")
        s.send("\x1b", 0.4)
        f = s.frame()
        assert "快捷键（ne-rewritten 映射）" not in f, f"Esc 应关闭快捷键面板，实际：\n{f}"
        print("✓ Ctrl+K 快捷键面板开/关正常")

        # Ctrl+G 切换配色
        s.send("\x07", 0.4)
        s.expect("已切换到暗色配色")
        print("✓ Ctrl+G 切换配色")

        # 窗口尺寸变化：无需按键，150ms 轮询自动重绘。用等待条件代替定长 sleep，
        # macOS runner 重绘慢时不至于拿到旧帧误判。
        def wait_cols(cols, timeout=10.0):
            deadline = time.time() + timeout
            while True:
                f = s.frame()
                seps = [ln.strip() for ln in f.split("\n") if ln.strip() and set(ln.strip()) == {"─"}]
                if seps and max(map(len, seps)) == cols:
                    return f
                if time.time() > deadline:
                    raise AssertionError(f"resize 后应自动重绘到 {cols} 列，实际：{f[:300]}")
                s._read_once(0.2)

        s.reset()
        fcntl.ioctl(s.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 34, 90, 0, 0))
        wait_cols(90)
        fcntl.ioctl(s.fd, termios.TIOCSWINSZ, struct.pack("HHHH", 34, 110, 0, 0))
        wait_cols(110)
        print("✓ 窗口尺寸变化自动重绘（无需按键）")

        # Ctrl+X 在查找框打开时也能直接退出
        s.reset()
        s.send("/", 0.4)
        s.expect("查找记号:")
        s.send("\x18", 0.6)
        s.expect("expander2-hs>")
        out = s.expect("已退出 TUI")
        assert "Notation Explorer Rewritten" not in strip(out.split("已退出 TUI")[-1]), "退出后不应再显示 TUI"
        print("✓ Ctrl+X 退回提示符")

        # REPL 命令
        s.reset()
        s.send("list bms\r", 0.5)
        s.expect("共 ")
        print("✓ list 命令正常")

        s.reset()
        s.send("expand prss 0,0,1,1 2\r", 0.5)
        out = s.expect("expander2-hs>")
        lines = [l for l in out.splitlines() if l.strip() and not l.startswith("expander2-hs>")]
        line = lines[-1].strip()
        assert re.fullmatch(r"[0-9,]+", line), f"expand 应输出序列，得到 {line!r}"
        print(f"✓ expand 命令输出 {line}")

        s.reset()
        s.send("expand nosuch 1\r", 0.5)
        s.expect("ERR_NO_NOTATION")
        print("✓ 错误记号 id 报错")

        s.reset()
        s.send("--id prss --expr 0,0,1,1 --term 2\r", 0.5)
        s.expect("0,0,1,0,1")
        print("✓ -- 开头的 CLI 行正常")

        s.reset()
        s.send("--id prss --term 2\r", 0.5)
        s.expect("请用 --expr")
        print("✓ 缺表达式时给提示而不是卡住")

        try:
            s.send("quit\r", 0.4)  # 进程会随即退出，pty 关闭属正常
        except (EOFError, OSError):
            pass
        # 提示符命令冒烟（非 pty，直接子进程跑）；默认表全量自检改由手工执行
        p2 = subprocess.run(
            [BIN, "--repl"],
            input="list prss\nexpand prss 0,0,1,1 2\nquit\n",
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            env={**os.environ, "LC_ALL": "en_US.UTF-8"},
            timeout=30,
        )
        assert "0,0,1,0,1" in p2.stdout, f"提示符 expand 输出不对：\n{p2.stdout[-3000:]}"
        assert "共 1 个记号" in p2.stdout, f"提示符 list 输出不对：\n{p2.stdout[-1000:]}"
        print("✓ 提示符 list / expand 正常")

        print("\n全部通过 ✓")
        return 0
    finally:
        s.close()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (TimeoutError, EOFError, AssertionError) as e:
        print("测试失败 ✗:", e)
        sys.exit(1)
