import os
import argparse


def count_file_lines(file_path: str, skip_blank: bool = True) -> int:
    """
    统计单个文本文件行数
    :param file_path: 文件路径
    :param skip_blank: 是否跳过空白行
    :return: 行数，读取失败返回0
    """
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            lines = f.readlines()
        if skip_blank:
            return sum(1 for line in lines if line.strip())
        else:
            return len(lines)
    except UnicodeDecodeError:
        print(f"[WARN] 编码解析失败，跳过：{file_path}")
        return 0
    except Exception as e:
        print(f"[WARN] 读取文件失败 {file_path} : {e}")
        return 0


def scan_project(root_dir: str, exts: list[str], skip_blank: bool = True):
    total = 0
    ext_counter = {ext: 0 for ext in exts}
    ext_lines = {ext: 0 for ext in exts}

    for dirpath, _, filenames in os.walk(root_dir):
        for fname in filenames:
            for ext in exts:
                if fname.endswith(ext):
                    full_path = os.path.join(dirpath, fname)
                    cnt = count_file_lines(full_path, skip_blank)
                    ext_counter[ext] += 1
                    ext_lines[ext] += cnt
                    total += cnt
                    break
    return ext_counter, ext_lines, total


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="统计项目 hs/md/txt 文件行数")
    parser.add_argument("path", nargs="?", default=".", help="项目目录，默认当前目录")
    parser.add_argument("--all-line", action="store_true", help="统计所有行（包含空行）")
    args = parser.parse_args()

    target_exts = [".hs", ".md", ".txt"]
    file_count, line_count, sum_total = scan_project(
        args.path, target_exts, skip_blank=not args.all_line
    )

    print("=" * 50)
    print(f"扫描目录：{os.path.abspath(args.path)}")
    print(f"统计规则：{'包含空行' if args.all_line else '不计空白行'}")
    print("=" * 50)
    for ext in target_exts:
        print(f"{ext:>4} 文件数：{file_count[ext]:>4}  总行数：{line_count[ext]:>6}")
    print("-" * 50)
    print(f"合计总行数：{sum_total}")
