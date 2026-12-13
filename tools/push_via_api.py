# -*- coding: utf-8 -*-
"""
用 GitHub Git Data API 推送提交（绕开 git 协议的 CONNECT 隧道）。

本机 github.com 域名走沙箱代理会 502，但 api.github.com 可达，
所以直接用 REST API 建 blob/tree/commit 再更新 ref。

用法：python push_via_api.py owner/repo branch "commit message" file1 file2 ...
"""
import base64
import json
import subprocess
import sys


def gh(args, stdin=None):
    p = subprocess.run(["gh"] + args, input=stdin, capture_output=True)
    if p.returncode != 0:
        raise SystemExit("gh 失败: %s\n%s" % (" ".join(args), p.stderr.decode("utf-8", "replace")))
    out = p.stdout.decode("utf-8", "replace").strip()
    return json.loads(out) if out else None


def main():
    repo, branch, message = sys.argv[1], sys.argv[2], sys.argv[3]
    files = sys.argv[4:]

    ref = gh(["api", "repos/%s/git/ref/heads/%s" % (repo, branch)])
    parent = ref["object"]["sha"]
    base_tree = gh(["api", "repos/%s/git/commits/%s" % (repo, parent)])["tree"]["sha"]
    print("parent commit:", parent[:10], "| base tree:", base_tree[:10])

    entries = []
    for path in files:
        raw = open(path, "rb").read()
        payload = json.dumps({
            "content": base64.b64encode(raw).decode("ascii"),
            "encoding": "base64",
        }).encode("utf-8")
        blob = gh(["api", "repos/%s/git/blobs" % repo, "--input", "-"], stdin=payload)
        entries.append({"path": path.replace("\\", "/"), "mode": "100644",
                        "type": "blob", "sha": blob["sha"]})
        # 仓库内文件的真实路径
        print("  blob %-32s %6d B -> %s" % (path, len(raw), blob["sha"][:10]))

    tree = gh(["api", "repos/%s/git/trees" % repo, "--input", "-"],
              stdin=json.dumps({"base_tree": base_tree, "tree": entries}).encode("utf-8"))
    print("new tree:", tree["sha"][:10])

    commit = gh(["api", "repos/%s/git/commits" % repo, "--input", "-"],
                stdin=json.dumps({"message": message, "tree": tree["sha"],
                                  "parents": [parent]}).encode("utf-8"))
    print("new commit:", commit["sha"][:10])

    gh(["api", "-X", "PATCH", "repos/%s/git/refs/heads/%s" % (repo, branch),
        "--input", "-"],
       stdin=json.dumps({"sha": commit["sha"], "force": False}).encode("utf-8"))
    print("ref updated:", branch, "->", commit["sha"][:10])


if __name__ == "__main__":
    main()
