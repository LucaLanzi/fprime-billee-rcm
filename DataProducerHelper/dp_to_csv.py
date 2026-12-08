#!/usr/bin/env python3
"""Turn downlinked RCM power data products (.fdp) into per-subsystem CSVs.

    make dp-csv                      # uses the defaults below
    python DataProducerHelper/dp_to_csv.py [--dp-dir D] [--dictionary J] [--out O]
    python DataProducerHelper/dp_to_csv.py --selftest

Reads every *Dp_*.fdp under --dp-dir (the GDS saves them in
DataProducerHelper/downlink/fprime-downlink/, see uart_gds.sh, flattening the
board path into the name: _lfs_dp_Dp_<id>_<sec>_<usec>.fdp), decodes them
with the dictionary of the firmware that recorded them (fprime-gds's own data
product decoder, so it needs the project venv), and writes one folder per
recording run to --out:

    logic.csv, arm.csv, science.csv  runtime_s, elapsed_s, voltage_V, current_A, power_W, valid
    drive.csv                        runtime_s, elapsed_s, drive1_voltage_V ... drive6_valid

runtime_s is the board's clock when the sample was taken (uptime unless the
GDS set the time); elapsed_s starts at 0 for each run. A new run starts wherever
the board time jumps back (reboot) or pauses for more than RUN_GAP_S, or 5
poll intervals if polls are slower than 5 Hz (STOP/START). The device does not compress data products, so there is nothing
to decompress.
"""
import argparse
import csv
import datetime
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DP_DIR = ROOT / "DataProducerHelper" / "downlink"
DEFAULT_DICT = ROOT / "build-artifacts/zephyr/fprime-zephyr-deployment/dict/rp2350DeploymentTopologyDictionary.json"
DEFAULT_OUT = ROOT / "DataProducerHelper" / "output"

# Record name (DataProducer.fpp) -> CSV file
RECORDS = {"LogicPower": "logic", "ArmPower": "arm", "SciencePower": "science", "DrivePower": "drive"}
DRIVES = [f"DRIVE{n}" for n in range(1, 7)]
QUANTITIES = (("voltage", "V"), ("current", "A"), ("power", "W"))
RUN_GAP_S = 2.0  # samples are 0.2 s apart within a run at 5 Hz
GAP_POLLS = 5  # ...or this many poll intervals, if the polls are slower (failing I2C reads)


def samples_from_decoded(decoded):
    """fprime-dp decoder output -> [(csv_name, time_s, sensor, voltage, current, power, valid)]."""
    out = []
    for rec in decoded["Records"]:
        name = rec["Record"]["record_name"].split(".")[-1]
        if name not in RECORDS:
            continue
        d = {k: v["value"] for k, v in rec["Data"].items()}
        out.append((RECORDS[name], d["seconds"] + d["useconds"] / 1e6, str(d["sensor"]),
                    d["voltage"], d["current"], d["power"], bool(d["valid"])))
    return out


def run_gap(samples):
    """Pause that ends a run: RUN_GAP_S, or GAP_POLLS x the median poll interval if larger."""
    times = [s[1] for s in samples]
    steps = sorted(b - a for a, b in zip(times, times[1:]) if b > a)
    return max(RUN_GAP_S, GAP_POLLS * steps[len(steps) // 2]) if steps else RUN_GAP_S


def split_runs(samples):
    """Samples in arrival order -> list of runs, each sorted by time and de-duplicated."""
    gap = run_gap(samples)
    runs, current, last_t = [], [], None
    for s in samples:
        if last_t is not None and (s[1] < last_t - gap or s[1] > last_t + gap):
            runs.append(current)
            current, last_t = [], None
        current.append(s)
        last_t = s[1] if last_t is None else max(last_t, s[1])
    if current:
        runs.append(current)
    # The same file downlinked twice gives the same samples twice
    return [sorted({(s[0], s[1], s[2]): s for s in run}.values(), key=lambda s: (s[1], s[2])) for run in runs]


def write_run(run, out_dir):
    out_dir.mkdir(parents=True, exist_ok=True)
    t0 = run[0][1]
    by_csv = {name: [s for s in run if s[0] == name] for name in RECORDS.values()}
    for name in ("logic", "arm", "science"):
        with open(out_dir / f"{name}.csv", "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(["runtime_s", "elapsed_s"] + [f"{q}_{u}" for q, u in QUANTITIES] + ["valid"])
            for _, t, _, v, i, p, ok in by_csv[name]:
                w.writerow([f"{t:.3f}", f"{t - t0:.3f}", f"{v:.4f}", f"{i:.4f}", f"{p:.4f}", int(ok)])
    # Drive: one row per poll, six wheels side by side
    polls = {}
    for _, t, sensor, v, i, p, ok in by_csv["drive"]:
        polls.setdefault(t, {})[sensor] = (f"{v:.4f}", f"{i:.4f}", f"{p:.4f}", int(ok))
    with open(out_dir / "drive.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["runtime_s", "elapsed_s"] +
                   [f"{d.lower()}_{c}" for d in DRIVES for c in [f"{q}_{u}" for q, u in QUANTITIES] + ["valid"]])
        for t in sorted(polls):
            w.writerow([f"{t:.3f}", f"{t - t0:.3f}"] + [x for d in DRIVES for x in polls[t].get(d, ("",) * 4)])


def run_name(run, first_file_mtime):
    stamp = datetime.datetime.fromtimestamp(first_file_mtime).strftime("%Y-%m-%d_%H-%M-%S")
    return f"{stamp}_t{run[0][1]:.0f}s"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dp-dir", type=Path, default=DEFAULT_DP_DIR)
    ap.add_argument("--dictionary", type=Path, default=DEFAULT_DICT)
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()

    files = sorted(args.dp_dir.rglob("*Dp_*.fdp"), key=lambda p: p.stat().st_mtime)  # arrival order
    if not files:
        sys.exit(f"No *Dp_*.fdp under {args.dp_dir}. Downlinked data products land there when the GDS "
                 "runs with --file-storage-directory DataProducerHelper/downlink (uart_gds.sh does).")
    if not args.dictionary.is_file():
        sys.exit(f"No dictionary at {args.dictionary}. Build the firmware that recorded the data, or pass --dictionary.")
    try:
        from fprime_gds.common.dp.decoder import DataProductDecoder
        from fprime_gds.common.models.dictionaries import Dictionaries
    except ImportError:
        sys.exit("fprime-gds not importable: run with the project venv (make dp-csv does).")

    dictionaries = Dictionaries.load_dictionaries_into_config(str(args.dictionary))
    samples, file_mtime, bad = [], {}, 0
    for path in files:
        try:
            new = samples_from_decoded(DataProductDecoder(dictionaries, str(path)).decode())
        except Exception as e:  # one corrupt/partial file must not lose the rest
            print(f"[WARN] skipping {path.name}: {e}", file=sys.stderr)
            bad += 1
            continue
        for s in new:
            file_mtime.setdefault(s[1], path.stat().st_mtime)
        samples += new
    if not samples:
        sys.exit("No power samples in the data products found.")

    for run in split_runs(samples):
        out_dir = args.out / run_name(run, file_mtime[run[0][1]])
        write_run(run, out_dir)
        span = run[-1][1] - run[0][1]
        print(f"[OK] {out_dir.relative_to(ROOT) if out_dir.is_relative_to(ROOT) else out_dir}: "
              f"{len(run)} samples, {span:.1f} s")
    print(f"{len(files) - bad} files decoded" + (f", {bad} skipped" if bad else ""))


def selftest():
    import tempfile

    def rec(name, t, sensor, v):
        data = {"seconds": int(t), "useconds": round((t % 1) * 1e6), "sensor": sensor,
                "voltage": v, "current": v / 10, "power": v * v / 10, "valid": True}
        return {"Record": {"record_name": f"rp2350Deployment.dataProducer.{name}"},
                "Data": {k: {"value": x} for k, x in data.items()}}

    def poll(t):
        return ([rec("DrivePower", t, d, 14.0 + n) for n, d in enumerate(DRIVES)] +
                [rec("ArmPower", t, "ARM", 24.0), rec("SciencePower", t, "SCIENCE", 24.1),
                 rec("LogicPower", t, "LOGIC", 5.0)])

    first = samples_from_decoded({"Records": [r for t in (10.0, 10.2, 10.4) for r in poll(t)]})
    dup = samples_from_decoded({"Records": poll(10.4)})                    # file downlinked twice
    reboot = samples_from_decoded({"Records": poll(1.0) + poll(1.2)})      # time jumps back
    runs = split_runs(first + dup + reboot)
    assert [len(r) for r in runs] == [27, 18], [len(r) for r in runs]
    # Polls ~3 s apart (failing I2C reads) stay one run; a 30 s pause still splits
    slow = samples_from_decoded({"Records": [r for t in (100.0, 103.1, 105.9, 109.0, 139.0, 142.0) for r in poll(t)]})
    assert [len(r) for r in split_runs(slow)] == [36, 18], [len(r) for r in split_runs(slow)]

    with tempfile.TemporaryDirectory() as tmp:
        write_run(runs[0], Path(tmp))
        logic = list(csv.reader(open(Path(tmp) / "logic.csv")))
        assert logic[0] == ["runtime_s", "elapsed_s", "voltage_V", "current_A", "power_W", "valid"]
        assert logic[1] == ["10.000", "0.000", "5.0000", "0.5000", "2.5000", "1"], logic[1]
        assert [r[1] for r in logic[1:]] == ["0.000", "0.200", "0.400"]
        drive = list(csv.reader(open(Path(tmp) / "drive.csv")))
        assert len(drive) == 4 and len(drive[0]) == 2 + 6 * 4
        assert drive[0][2] == "drive1_voltage_V" and drive[1][2] == "14.0000" and drive[1][-4] == "19.0000"
    print("selftest OK")


if __name__ == "__main__":
    main()
