import re
import sys
from collections import defaultdict

CATEGORY_PATTERNS = {
    "idle": [
        r"intel_idle",
        r"^cpuidle_",
        r"^do_idle$",
        r"^cpu_startup_entry$",
        r"^start_secondary$",
        r"^poll_idle$",
        r"^arch_cpu_idle",
    ],
    "nvme": [
        r"^nvme_",
    ],
    "blk": [
        r"^blk_",
        r"^blkdev_",
        r"^bio_",
        r"^__bio_",
        r"^wbt_",
        r"^rq_qos_",
        r"^bvec_",
        r"^submit_bio$",
        r"^generic_make_request",
        r"^__blk_",
    ],
    "io_uring": [
        r"^__x64_sys_io_uring_enter$",
        r"^io_ring_",
        r"^io_submit_sqe$",
        r"^io_queue_sqe$",
        r"^__io_queue_sqe$",
        r"^__io_submit_sqe$",
        r"^io_cqring_",
        r"^io_prep_",
        r"^io_write$",
        r"^io_wq",
        r"^io_uring_",
        r"^io_put_req$",
    ],
    "aio": [
        r"^io_submit_one$",
        r"^aio_read_events$",
        r"^aio_complete_rw$",
        r"^lookup_ioctx$",
        r"^io_submit$",
        r"^io_getevents$",
        r"^io_destroy$",
        r"^aio_complete$",
    ],
    "scheduler": [
        r"^__sched_text_start$",
        r"^schedule$",
        r"^__switch_to",
        r"^enqueue_task_",
        r"^dequeue_task_",
        r"^enqueue_entity$",
        r"^dequeue_entity$",
        r"^pick_next_task_",
        r"^pick_next_entity$",
        r"^update_curr$",
        r"^update_load_avg",
        r"^update_blocked_averages$",
        r"^update_cfs_group$",
        r"^newidle_balance$",
        r"^load_balance$",
        r"^check_preempt_curr$",
        r"^select_task_rq_",
        r"^psi_task_change$",
        r"^native_sched_clock$",
        r"^enqueue_entity$",
        r"^dequeue_entity$",
    ],
    "syscall": [
        r"^do_syscall_64$",
        r"^entry_SYSCALL_64",
        r"^syscall_return_via_sysret$",
        r"^swapgs_restore_regs_and_return_to_usermode$",
        r"^prepare_exit_to_usermode$",
        r"^__x64_sys_",
    ],
    "mm": [
        r"^gup_",
        r"^get_user_pages",
        r"^clear_page_erms$",
        r"^kmem_cache_",
        r"^__alloc_pages_",
        r"^alloc_pages_",
        r"^handle_mm_fault$",
        r"^do_page_fault$",
        r"_fault$",
        r"memset_erms",
        r"^release_pages$",
    ],
}

CATEGORY_ORDER = [
    "idle",
    "nvme",
    "blk",
    "io_uring",
    "aio",
    "scheduler",
    "syscall",
    "mm",
]

compiled_patterns = {
    cat: [re.compile(p) for p in pats]
    for cat, pats in CATEGORY_PATTERNS.items()
}

def classify_symbol(command, dso, symbol):
    if dso != "[kernel.kallsyms]" and not dso.startswith("[kernel"):
        return "userspace"
    if command == "swapper":
        for pat in compiled_patterns["idle"]:
            if pat.search(symbol):
                return "idle"
    for cat in CATEGORY_ORDER:
        if cat == "idle":
            continue
        for pat in compiled_patterns[cat]:
            if pat.search(symbol):
                return cat
    return "kernel_other"

def parse_perf_report(path):
    buckets = defaultdict(float)
    unknown = []
    with open(path) as f:
        for line in f:
            m = re.match(r"\s*([\d\.]+)%\s+(\S+)\s+(\S+)\s+(.+)", line)
            if not m:
                continue
            pct = float(m.group(1))
            cmd = m.group(2)
            dso = m.group(3)
            sym = m.group(4).strip()
            if sym.startswith("[k] "):
                sym = sym[4:]
            elif sym.startswith("[.] "):
                sym = sym[4:]
            cat = classify_symbol(cmd, dso, sym)
            buckets[cat] += pct
            if cat == "kernel_other":
                unknown.append((pct, cmd, dso, sym))
    return buckets, unknown

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "perf_report.txt"
    buckets, unknown = parse_perf_report(path)
    total = sum(buckets.values())
    print("=== Category summary ===")
    for cat, pct in sorted(buckets.items(), key=lambda x: -x[1]):
        print(f"{cat:12s}: {pct:6.2f}%")
    print(f"\n(Visible categories sum: {total:.2f}%)")

    print("\n=== Category summary (raw order) ===")
    for cat, pct in buckets.items():
        print(f"{cat:12s}: {pct:6.2f}%")

    print("\n=== Top 20 kernel_other symbols ===")
    for pct, cmd, dso, sym in sorted(unknown, reverse=True)[:20]:
        print(f"{pct:6.2f}%  {cmd:10s}  {dso:20s}  {sym}")

if __name__ == "__main__":
    main()

