# Linux NVMe I/O Engine Performance Profiling Toolkit

This repository contains a reproducible benchmarking and profiling toolkit developed during academic research to analyze and compare the performance characteristics of Linux NVMe I/O engines.

The toolkit focuses on kernel-level CPU cost analysis using `perf`, and supports the following I/O engines:

- io_uring
- libaio
- SPDK (fio + NVMe userspace stack)

It is designed for research environments where precise performance attribution and repeatable experiments are required.

---

## Requirements

- Linux (tested on recent x86_64 kernels)
- fio (built from source, expected at ./fio/fio)
- perf (root privileges required)
- Python 3.x
- SPDK (for fio)

Note:
SPDK experiments require LD_PRELOAD with spdk_nvme built from SPDK.

---

## Quick Start

### 1. perf stat + fio (high-level metrics)

Run a lightweight performance summary:

`./run_perf_stat.sh libaio`
or `./run_perf_stat.sh io_uring`
or `./run_perf_stat.sh spdk`

Outputs:
- perf_stat.csv (raw perf output)
- perf_stat.txt (human-readable summary)
- fio_output.txt

---

### 2. Kernel-level profiling (perf record + report)

Run full system-wide profiling with kernel symbol attribution:

`./run_perf.sh libaio`
or `./run_perf.sh io_uring`
or `./run_perf.sh spdk`

This performs:
1. perf record (system-wide, DWARF call graph)
2. fio workload execution
3. perf report generation
4. Post-processing via perf_kernel_profile.py

---

## Kernel Cost Categorization

The analysis script classifies kernel CPU time into the following categories:

- idle
- nvme
- blk
- io_uring
- aio
- scheduler
- syscall
- mm
- kernel_other
- userspace

This enables direct comparison of where CPU time is spent across different I/O engines, rather than relying solely on throughput or latency metrics.

---

## Output Example

=== Category summary ===  
io_uring     : 32.41%  
nvme         : 18.07%  
blk          : 14.22%  
scheduler    : 11.05%  
syscall      :  8.91%  
mm           :  5.13%  
kernel_other :  3.88%  
idle         :  6.33%

---

## Research Use Case

This toolkit was developed to support:

- Academic performance analysis of Linux I/O stacks
- Comparative studies of kernel vs userspace NVMe paths
- CPU overhead attribution for modern I/O interfaces
- Reproducible benchmarking in research labs

It is particularly suited for OS, storage systems, and performance engineering research.
