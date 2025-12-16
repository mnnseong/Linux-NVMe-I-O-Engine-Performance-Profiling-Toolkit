#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 {io_uring|libaio|aio|spdk}" >&2
  exit 1
fi

ENGINE="$1"

BASE_DIR="$(pwd)"

FIO_BIN="${BASE_DIR}/fio/fio"
JOB_IOURING="${BASE_DIR}/io_uring_test.fio"
JOB_LIBAIO="${BASE_DIR}/libaio_test.fio"
JOB_SPDK="${BASE_DIR}/spdk_test.fio"

SPDK_PRELOAD="${BASE_DIR}/spdk/build/fio/spdk_nvme"

RUN_TAG="$(date +%y%m%d%H%M)"
OUT_DIR="${BASE_DIR}/${ENGINE}_${RUN_TAG}"

mkdir -p "${OUT_DIR}"

PERF_DATA="${OUT_DIR}/${ENGINE}.data"
REPORT_TXT="${OUT_DIR}/${ENGINE}_perf_report.txt"
RESULT_TXT="${OUT_DIR}/${ENGINE}_perf_result.txt"

echo "[info] engine        : ${ENGINE}"
echo "[info] out dir       : ${OUT_DIR}"
echo "[info] perf output   : ${PERF_DATA}"
echo "[info] report txt    : ${REPORT_TXT}"
echo "[info] profile result: ${RESULT_TXT}"
echo

echo "[step 1] start perf record (system-wide)"
sudo perf record -F 99 -a --call-graph dwarf -o "${PERF_DATA}" -- sleep 100000 &
PERF_WRAPPER_PID=$!

sleep 2
PERF_REAL_PID="$(pgrep -P "${PERF_WRAPPER_PID}" perf)"

if [ -z "${PERF_REAL_PID}" ]; then
  echo "[warn] cannot find real perf PID (pgrep failed)."
  echo "       check 'ps aux | grep perf' manually if needed."
else
  echo "[info] perf running, wrapper pid=${PERF_WRAPPER_PID}, real pid=${PERF_REAL_PID}"
fi

echo
echo "[step 2] run fio workload (${ENGINE})"

case "${ENGINE}" in
  spdk)
    sudo LD_PRELOAD="${SPDK_PRELOAD}" \
         "${FIO_BIN}" "${JOB_SPDK}"
    ;;
  io_uring)
    sudo "${FIO_BIN}" "${JOB_IOURING}"
    ;;
  libaio|aio)
    sudo "${FIO_BIN}" "${JOB_LIBAIO}"
    ;;
  *)
    echo "Unknown ENGINE='${ENGINE}' (use io_uring|libaio|aio|spdk)" >&2
    if [ -n "${PERF_REAL_PID}" ]; then
      sudo kill -INT "${PERF_REAL_PID}" || true
    fi
    exit 1
    ;;
esac

echo
echo "[step 3] stop perf record (SIGINT, like Ctrl+C)"

sudo kill -INT "${PERF_REAL_PID}" || true
wait "${PERF_WRAPPER_PID}" 2>/dev/null || true

sleep 2

echo "[info] perf stopped."
echo

echo "[step 4] run 'perf report' -> ${REPORT_TXT} (warnings hidden)"

sudo perf report -i "${PERF_DATA}" --stdio --no-children > "${REPORT_TXT}" 2>/dev/null

echo "[step 5] run 'python3 perf_kernel_profile.py' and save -> ${RESULT_TXT}"
echo

python3 "${BASE_DIR}/perf_kernel_profile.py" "${REPORT_TXT}" | tee "${RESULT_TXT}"

echo
echo "[done] engine=${ENGINE}"
echo "  - out dir     : ${OUT_DIR}"
echo "  - perf data   : ${PERF_DATA}"
echo "  - perf report : ${REPORT_TXT}"
echo "  - profile res : ${RESULT_TXT}"
