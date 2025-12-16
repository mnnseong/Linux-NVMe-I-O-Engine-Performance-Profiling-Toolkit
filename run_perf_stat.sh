#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 {io_uring|libaio|spdk}" >&2
  exit 1
fi

ENGINE="$1"

BASE_DIR="$(pwd)"

FIO_BIN="${BASE_DIR}/fio/fio"
JOB_IOURING="${BASE_DIR}/io_uring_test.fio"
JOB_LIBAIO="${BASE_DIR}/libaio_test.fio"
JOB_SPDK="${BASE_DIR}/spdk_test.fio"

SPDK_PRELOAD="${BASE_DIR}/spdk/build/fio/spdk_nvme"

EVENTS="cycles,instructions,task-clock,context-switches,cpu-migrations"

TS="$(date +%y%m%d%H%M)"
OUT_DIR="${BASE_DIR}/${ENGINE}_${TS}"
mkdir -p "${OUT_DIR}"

echo "[info] ENGINE=${ENGINE}"
echo "[info] output dir: ${OUT_DIR}"

case "${ENGINE}" in
  spdk)
    CMD=(sudo perf stat -e "${EVENTS}" -x, -- \
            env LD_PRELOAD="${SPDK_PRELOAD}" \
           "${FIO_BIN}" "${JOB_SPDK}")
    ;;
  io_uring)
    CMD=(sudo perf stat -e "${EVENTS}" -x, -- \
           "${FIO_BIN}" "${JOB_IOURING}")
    ;;
  libaio|aio)
    CMD=(sudo perf stat -e "${EVENTS}" -x, -- \
           "${FIO_BIN}" "${JOB_LIBAIO}")
    ;;
  *)
    echo "Unknown ENGINE=${ENGINE}"
    exit 1
    ;;
esac

CSV="${OUT_DIR}/perf_stat.csv"
TXT="${OUT_DIR}/perf_stat.txt"
FIO="${OUT_DIR}/fio_output.txt"

echo "[info] running fio + perf"
"${CMD[@]}" > "${FIO}" 2> "${CSV}"

echo "[info] generating human readable TXT"
python3 - <<EOF > "${TXT}"
import csv
data = {}
with open("${CSV}") as f:
    r = csv.reader(f)
    for row in r:
        if len(row) < 3:
            continue
        val_str, unit, name = row[0], row[1], row[2]

        if "not counted" in val_str:
            continue

        try:
            val = float(val_str)
        except ValueError:
            continue

        data[name] = (val, unit)

print("=== PERF SUMMARY ===")
for name, (v, u) in data.items():
    print(f"{name:20s}: {v} {u}")

if "cycles" in data and "instructions" in data:
    c = data["cycles"][0]
    i = data["instructions"][0]
    if c != 0:
        print(f"\nIPC: {i/c:.3f}")

EOF

echo "[info] done."
echo "[info] fio_output     = ${FIO}"
echo "[info] perf csv (raw) = ${CSV}"
echo "[info] perf txt (fmt) = ${TXT}"

