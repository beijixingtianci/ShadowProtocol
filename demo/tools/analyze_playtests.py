"""실험 모드 기록 분석 — 참가자별 세션 표 · 평균 · 체감 ↔ 계산 긴장도 상관

게임의 실험 모드가 남긴 <참가자>_sNN_<시각>.json 들을 모아서
  1) 세션마다 한 줄 (결과, 진행도, DTW 들, 걸음별 상관계수)
  2) 참가자별 평균
  3) 전체: 체감(자기 보고) 과 구조 / 실시간 / 목표 곡선의 걸음별 피어슨 r
을 마크다운으로 출력하고 CSV 로 저장한다. 표준 라이브러리만 쓴다.

  python tools/analyze_playtests.py
  python tools/analyze_playtests.py --dir "D:/playtests" --out playtest_report.csv
"""
import argparse
import csv
import glob
import json
import os
import statistics
from collections import defaultdict


def default_dir() -> str:
    appdata = os.environ.get("APPDATA", os.path.expanduser("~/.local/share"))
    win = os.path.join(appdata, "Godot", "app_userdata", "ShadowProtocol", "playtests")
    if os.path.isdir(win):
        return win
    return os.path.expanduser("~/.local/share/godot/app_userdata/ShadowProtocol/playtests")


def pearson(a, b):
    n = min(len(a), len(b))
    if n < 3:
        return None
    a, b = a[:n], b[:n]
    if statistics.pstdev(a) == 0 or statistics.pstdev(b) == 0:
        return None
    return statistics.correlation(a, b)


def load(path):
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
    s = d.get("summary", {})
    exp = d.get("experiment", {})
    sr = s.get("self_report")
    self_tr = sr["trace"] if sr else None
    struct_tr = s.get("player_tension_trace", [])
    live_tr = s.get("player_live_peak_trace", [])
    target_tr = s.get("target_sampled_for_player", [])
    return {
        "participant": exp.get("participant", "?"),
        "session": exp.get("session", 0),
        "file": os.path.basename(path),
        "curve": s.get("target_curve_name", ""),
        "result": s.get("result", ""),
        "progress": s.get("progress_at_end", ""),
        "steps": s.get("total_rooms_visited", ""),
        "time_s": round(s.get("total_time_ms", 0) / 1000.0, 1),
        "detections": s.get("detection_count", ""),
        "kills": s.get("kill_count", ""),
        "dtw_struct_target": s.get("dtw_player_vs_target"),
        "dtw_live_target": s.get("dtw_live_vs_target"),
        "dtw_self_target": s.get("dtw_self_vs_target"),
        "dtw_self_live": s.get("dtw_self_vs_live"),
        "dtw_self_struct": s.get("dtw_self_vs_structural"),
        "self_mean": sr.get("mean") if sr else None,
        "r_self_struct": pearson(self_tr, struct_tr) if self_tr else None,
        "r_self_live": pearson(self_tr, live_tr) if self_tr else None,
        "r_self_target": pearson(self_tr, target_tr) if self_tr else None,
        "_self": self_tr, "_struct": struct_tr, "_live": live_tr, "_target": target_tr,
    }


def fmt(v):
    if v is None or v == "":
        return "–"
    if isinstance(v, float):
        return f"{v:.3f}"
    return str(v)


def mean_of(rows, key):
    vals = [r[key] for r in rows if isinstance(r.get(key), (int, float))]
    return statistics.fmean(vals) if vals else None


COLS = ["participant", "session", "curve", "result", "progress", "steps", "time_s", "detections", "kills",
        "dtw_struct_target", "dtw_live_target", "dtw_self_target", "dtw_self_live", "dtw_self_struct",
        "self_mean", "r_self_struct", "r_self_live", "r_self_target", "file"]
NUM = ["progress", "steps", "time_s", "detections", "dtw_struct_target", "dtw_live_target", "dtw_self_target",
       "dtw_self_live", "dtw_self_struct", "self_mean", "r_self_struct", "r_self_live", "r_self_target"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", default=default_dir())
    ap.add_argument("--out", default="playtest_report.csv")
    args = ap.parse_args()

    files = sorted(glob.glob(os.path.join(args.dir, "*_s*.json")))
    if not files:
        print(f"기록 없음: {args.dir}")
        return
    rows = [load(p) for p in files]
    rows.sort(key=lambda r: (r["participant"], r["session"]))

    print(f"## 세션별 ({len(rows)}개, {args.dir})\n")
    show = [c for c in COLS if c != "file"]
    print("| " + " | ".join(show) + " |")
    print("|" + "---|" * len(show))
    for r in rows:
        print("| " + " | ".join(fmt(r[c]) for c in show) + " |")

    print("\n## 참가자별 평균\n")
    by = defaultdict(list)
    for r in rows:
        by[r["participant"]].append(r)
    keys = ["dtw_struct_target", "dtw_live_target", "dtw_self_target", "dtw_self_live", "r_self_struct", "r_self_live"]
    print("| participant | sessions | clear | " + " | ".join(keys) + " |")
    print("|" + "---|" * (len(keys) + 3))
    for pid, rs in sorted(by.items()):
        clear = sum(1 for r in rs if r["result"] == "clear")
        print(f"| {pid} | {len(rs)} | {clear} | " + " | ".join(fmt(mean_of(rs, k)) for k in keys) + " |")

    # 전체: 모든 세션의 걸음을 이어 붙인 상관 (세션 길이가 달라도 걸음 단위로 짝)
    print("\n## 전체 — 체감 ↔ 계산 긴장도 (걸음 단위 피어슨 r)\n")
    pooled = {"struct": ([], []), "live": ([], []), "target": ([], [])}
    for r in rows:
        if not r["_self"]:
            continue
        for k, src in (("struct", "_struct"), ("live", "_live"), ("target", "_target")):
            n = min(len(r["_self"]), len(r[src]))
            pooled[k][0].extend(r["_self"][:n])
            pooled[k][1].extend(r[src][:n])
    reported = sum(1 for r in rows if r["_self"])
    print(f"자기 보고가 있는 세션 {reported}/{len(rows)}, 걸음 {len(pooled['struct'][0])}개\n")
    for k, label in (("struct", "구조 긴장도"), ("live", "실시간 긴장도(최고값)"), ("target", "목표 곡선")):
        print(f"- 체감 ↔ {label}: r = {fmt(pearson(*pooled[k]))}")

    with open(args.out, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(COLS)
        for r in rows:
            w.writerow(["" if r[c] is None else r[c] for c in COLS])
    print(f"\nCSV 저장: {os.path.abspath(args.out)}")


if __name__ == "__main__":
    main()
