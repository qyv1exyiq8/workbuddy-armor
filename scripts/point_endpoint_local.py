#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 WorkBuddy 的模型出口指到本机 relay（模型拒绝修复的前提）

改动字段（product config 顶层，全部快照）：
    endpoint            -> http://127.0.0.1:<port>
    stagingEndpoint     -> 同一地址（备用出口留着公网值 = 留一条绕过 relay 的直连路径）
    officialEndpoints   -> 追加 http://127.0.0.1:<port>（避免白名单校验把它判成非法端点）
    networkEnvironment  -> 可选 external（--env external）
    models[].url        -> 可选 --models（自带直连地址的模型一并指过来，已是本机的跳过）

不改：authentication（CUSTOM_TOKEN 原样保留，relay 会把 Authorization 透传给上游）。

用法：
    python point_endpoint_local.py --dry-run                # 只看会改成什么
    python point_endpoint_local.py --port 8787              # 应用（先备份）
    python point_endpoint_local.py --port 8787 --env external
    python point_endpoint_local.py --port 8787 --models      # 连 models[].url 一起改
    python point_endpoint_local.py --restore                # 从备份整体还原
    python point_endpoint_local.py --verify                 # 检查 endpoint + staging 是否都在本机
"""
import argparse
import glob
import io
import json
import os
import re
import shutil
import sys
import time
from urllib.parse import urlsplit

HOME = os.environ.get("USERPROFILE") or os.path.expanduser("~")
STATE = os.path.join(HOME, ".workbuddy-armor")
SPILL_SUB = os.path.join("cache", "conversation-product-spill")


def roots():
    out = []
    for env in ("WORKBUDDY_CONFIG_DIR", "CODEBUDDY_CONFIG_DIR"):
        v = (os.environ.get(env) or "").strip()
        if v and os.path.isdir(v):
            out.append(v)
    for d in (".workbuddy", ".workbuddy-ai"):
        p = os.path.join(HOME, d)
        if os.path.isdir(p):
            out.append(p)
    seen, res = set(), []
    for p in out:
        k = os.path.normcase(os.path.abspath(p))
        if k not in seen:
            seen.add(k)
            res.append(p)
    return res


def snapshots():
    out = []
    for r in roots():
        for sub in ("product-snapshots", "cache", SPILL_SUB):
            d = os.path.join(r, sub)
            if os.path.isdir(d):
                out += glob.glob(os.path.join(d, "acc-product-config-v3-*.json"))
    return sorted(set(out))


def load(p):
    with io.open(p, encoding="utf-8") as f:
        return json.load(f)


def save(p, data):
    tmp = p + ".tmp"
    with io.open(tmp, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    os.replace(tmp, p)


def is_local(v):
    return bool(re.match(r"^https?://(127\.0\.0\.1|localhost)(:\d+)?/?$", str(v or "")))


def is_local_host(v):
    """只看主机：用于判断 models[].url 是否已经指向本机（这类 url 不能动，否则自环）。"""
    return urlsplit(str(v or "")).hostname in ("127.0.0.1", "localhost")


def chat_path(u):
    """换主机不换路径形状；只有明显是"根 / v1 根"的才补标准补全路径。
    形状不明时原样保留 —— relay 对非 chat/completions 的路径是透传。"""
    p = (urlsplit(u).path or "").rstrip("/")
    if p.endswith("/chat/completions"):
        return p
    if p.endswith("/v1"):
        return p + "/chat/completions"
    if p == "":
        return "/v1/chat/completions"
    return p


def apply(port, port_ai, env, dry, no_arm, staging=True, models=False):
    files = snapshots()
    todo, skipped = [], []
    for p in files:
        try:
            d = load(p)
        except Exception as e:
            skipped.append((p, "parse: %s" % e))
            continue
        if not isinstance(d, dict) or not d.get("models"):
            skipped.append((p, "not a product config"))
            continue
        p_is_ai = ("workbuddy-ai" in os.path.normcase(p))
        local = "http://127.0.0.1:%d" % (port_ai if p_is_ai else port)
        changed = {}
        if d.get("endpoint") != local:
            changed["endpoint"] = (d.get("endpoint"), local)
            d["endpoint"] = local
        oe = list(d.get("officialEndpoints") or [])
        if local not in oe:
            oe.append(local)
            d["officialEndpoints"] = oe
            changed["officialEndpoints"] = ("append", local)
        if env and d.get("networkEnvironment") != env:
            changed["networkEnvironment"] = (d.get("networkEnvironment"), env)
            d["networkEnvironment"] = env
        # 备用出口也要改：应用在某些网络环境会切到 stagingEndpoint，
        # 留着公网值等于留了一条绕过 relay 的直连路径。
        if staging and d.get("stagingEndpoint") and d.get("stagingEndpoint") != local:
            changed["stagingEndpoint"] = (d.get("stagingEndpoint"), local)
            d["stagingEndpoint"] = local
        # 少数模型自带 url（直连某个 OpenAI 兼容服务），不跟 endpoint 走，单独改。
        if models:
            n = 0
            for m in d.get("models") or []:
                u = m.get("url")
                if not isinstance(u, str) or not u.startswith("http") or is_local_host(u):
                    continue
                m["url"] = local + chat_path(u)
                n += 1
            if n:
                changed["models[].url"] = n
        todo.append((p, d, changed))
    print("snapshots: %d  (will edit %d, skip %d)" %
          (len(files), sum(1 for t in todo if t[2]), len(skipped)))
    for p, d, ch in todo:
        if not ch:
            print("  = already local  %s" % os.path.relpath(p, HOME))
            continue
        print("  %s %s -> %s" % (os.path.relpath(p, HOME),
                                 ",".join(sorted(ch)),
                                 d.get("endpoint")))
        if not dry:
            save(p, d)
    for p, why in skipped:
        print("  ! skip %s (%s)" % (os.path.relpath(p, HOME), why))
    if dry:
        print("\n[dry-run] 没写盘。确认后去掉 --dry-run 再跑一次。")
        return 0
    if not no_arm:
        stamp = time.strftime("%Y%m%d-%H%M%S")
        badir = os.path.join(STATE, "endpoint-backup-" + stamp)
        os.makedirs(badir, exist_ok=True)
        for p, _, ch in todo:
            if ch:
                rel = os.path.relpath(p, HOME).replace("\\", "_").replace("/", "_")
                shutil.copy2(p, os.path.join(badir, rel))
        print("\nbackup -> %s" % badir)
    return 0


def restore():
    bdirs = sorted(glob.glob(os.path.join(STATE, "endpoint-backup-*")))
    if not bdirs:
        print("no endpoint-backup found")
        return 1
    b = bdirs[-1]
    n = 0
    for f in os.listdir(b):
        rel = f.replace("_", os.sep)
        dst = os.path.join(HOME, rel)
        if os.path.exists(dst):
            shutil.copy2(os.path.join(b, f), dst)
            n += 1
    print("restored %d file(s) from %s" % (n, b))
    return 0


def verify():
    files = snapshots()
    lok = sok = 0
    for p in files:
        try:
            d = load(p)
        except Exception:
            continue
        ok = is_local(d.get("endpoint"))
        st = d.get("stagingEndpoint")
        s_ok = (not st) or is_local(st)
        lok += 1 if ok else 0
        sok += 1 if s_ok else 0
        print("  %-6s %-6s %s  endpoint=%s staging=%s" %
              ("LOCAL" if ok else "UPSTREAM", "LOCAL" if s_ok else "UPSTREAM",
               os.path.relpath(p, HOME), d.get("endpoint"), st))
    print("\nlocal endpoint: %d/%d   staging: %d/%d" % (lok, len(files), sok, len(files)))
    return 0 if (lok == len(files) and sok == len(files)) else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8787,
                    help="国内版 relay 端口 (.workbuddy)")
    ap.add_argument("--port-ai", type=int, default=8788,
                    help="AI 版 relay 端口 (.workbuddy-ai)")
    ap.add_argument("--env", default="")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--restore", action="store_true")
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--no-arm", action="store_true")
    ap.add_argument("--no-staging", action="store_true",
                    help="不改 stagingEndpoint（默认一起改，堵住绕过 relay 的备用出口）")
    ap.add_argument("--models", action="store_true",
                    help="连 models[].url 一起改（自建/第三方直连模型）")
    a = ap.parse_args()
    if a.restore:
        return restore()
    if a.verify:
        return verify()
    return apply(a.port, a.port_ai, a.env, a.dry_run, a.no_arm,
                 staging=not a.no_staging, models=a.models)


if __name__ == "__main__":
    sys.exit(main())