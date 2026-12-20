# Daemon memory benchmarks

`fangui daemon` runs all the time, so the goal was the lowest possible RAM use
without spending CPU on it.

## How to measure

```sh
make build
bench/daemon_memory.sh -m real -l idle -d 300   # nobody connected
bench/daemon_memory.sh -m real -l poll -d 300   # editor open: status once a second
```

- `-m real` reads the real SMC sensors and never writes (`--read-only`, no root
  needed); `-m demo` uses the simulated hardware.
- `-e "VAR=value"` passes environment variables to the daemon (e.g.
  `GC_FREE_SPACE_DIVISOR=10`).
- The main column is the **physical footprint** (`footprint`), the same number
  as the "Memory" column in Activity Monitor. `ps`'s RSS jumps around a lot on
  macOS (compressed and shared pages) and is only there for reference.

Machine: Apple M4, macOS 27.3, Crystal 1.22.3, 76 temperature sensors.

## Hypotheses tested

Footprint in MB. "5 min" = after 5 minutes; ↗ = still growing.

| #         | Hypothesis                                                       | Start    | Idle 5 min | Editor open 5 min               | CPU in 5 min | Result    |
| --------- | ---------------------------------------------------------------- | -------: | ---------: | ------------------------------: | -----------: | --------- |
| H0        | Baseline (first v0.2)                                            | 3.49     | 5.04 ↗     | 7.10 ↗                          | 1.20 s       | —         |
| H1        | H0 + `GC_FREE_SPACE_DIVISOR=10` / `30` ¹                         | 3.5      | —          | 4.29 / 3.82                     | ≈ same       | helps     |
| H2        | H0 + `GC.collect` every 10 s (± `GC_FORCE_UNMAP_ON_GCOLLECT`) ¹  | 3.5      | —          | 4.14 / 4.19                     | ≈ same       | worse than H1 |
| H3        | Less allocation in the code (details below)                      | 3.20     | 4.11 ↗ ¹   | 4.74 ↗ ¹                        | ≈ same       | **adopted** |
| H4        | H3 + divisor 30 ¹                                                | 3.18     | 3.44       | 3.44                            | ≈ same       | helps     |
| H5        | `GC_MARKERS=1` (no parallel marker threads)                      | −0.34    |            |                                 |              | covered by H6 |
| H6        | H3 + `-Dwithout_mt` (single-thread scheduler)                    | 2.86     | 3.07       | 4.11 ↗                          | −30%         | **adopted** |
| H7        | H6 + divisor 30 (10 and 100 tested too)                          | 2.85     | 3.07       | **3.10** (10: 3.36 · 100: 3.18 ¹) | ≈ same     | **adopted** |
| H8        | H7 + loop without `select … timeout` ("ticker" fiber)            | 2.86     | 2.96       | 3.23                            | +12% ¹       | rejected  |
| H9        | H7 with libgc/pcre2 linked dynamically instead of statically     | 2.94     | —          | 3.17 (static: 3.23)             | ≈ same       | noise; static stays |
| **Final** | **H3 + H6 + divisor 30 set in code**                             | **2.93** | **3.15**   | **3.17** (flat after 90 s)      | **0.72 s**   | —         |

¹ 3-minute runs.

A 15-minute idle run of the final build stays flat: 3.12 MB from minute 5 to
minute 14, 3.14 MB at minute 15, using 2.06 s of CPU (0.23% of one core).

Reference floor: `/bin/sleep` takes 1.0 MB; an empty Crystal program, 1.97 MB.
Most of the daemon's remaining ~1 MB is IOKit and CoreFoundation, which SMC
access requires.

## What each hypothesis showed

**H0: the heap grows without end.** The Boehm GC (Crystal's collector) only
collects after allocating ~1/3 of the heap. The daemon produced ~7 KB of
garbage per second and the heap kept growing instead of being collected: 7.1 MB
after 5 minutes with the editor open, and rising.

**H3: less allocation.** Bytes allocated, measured with `GC.stats`:

| Operation                                 | Before | After  |
| ----------------------------------------- | -----: | -----: |
| Sensor discovery (startup)                | 536 KB | 42 KB  |
| `hardware.temperatures` (76 sensors)      | 6.1 KB | 46 B   |
| One control step (`tick`)                 | 7.0 KB | 266 B  |

- List only the SMC keys starting with `T`, comparing the four-char code
  instead of building 1,369 Strings.
- `read_value` decodes straight from the driver's reply, without copying the
  bytes.
- Averages and maxima computed in the loop, with no arrays per reading.
- The fans' key names (`F0Ac`, `F0Tg`…) are built once.
- 512-byte socket buffers (the default is 8 KB for reading + 8 KB for writing
  per connection) and JSON written straight into the socket.

**H6: Crystal 1.22's SYSMON thread.** An empty Crystal program that only
sleeps allocates 4 to 15 KB/s. The default 1.22 scheduler (execution contexts)
starts a monitor thread that wakes **every 10 ms** (100 times a second), plus
the GC's parallel marker threads: 11 threads in total. The daemon only uses
fibers, so building with `-Dwithout_mt` (the classic scheduler) leaves 1
thread, saves 0.3 to 0.5 MB and cuts CPU by 30%. The editor (TUI) was also
tested this way, over a pty, in both daemon and local modes.

**H7: the GC divisor.** `GC_free_space_divisor = 30` makes the GC collect after
~1/30 of the heap instead of 1/3. The heap levels off at ~3.1 MB and CPU barely
changes, because the live heap is ~300 KB and each collection takes under
1 ms. With 10 it settles at 3.36 MB; with 100, at 3.18 MB (the same as 30, with
more collections). It is set in code (`GC_set_free_space_divisor`) when the
daemon starts; the environment variable, if present, still wins (for
benchmarks).

**H8: rejected.** The loop's `select … timeout(1.second)` allocates ~570 B per
wait. Replacing it with a "ticker" fiber brought that to zero, but the extra
fiber has a stack of its own and wakes twice a second: memory stayed the same
and CPU went up a little. The simpler code stayed.

**H9: static vs dynamic linking.** The difference (64 KB, 4 pages) is within
the noise. libgc and pcre2 stay statically linked for security: a daemon
running as root must not load libraries from `/opt/homebrew`, which the user
can write to.

## Adopted configuration

- `Makefile`: `CRYSTAL_FLAGS ?= --release --no-debug -Dwithout_mt` and static
  linking of `libgc.a` and `libpcre2-8.a`.
- `Daemon::Server::GC_FREE_SPACE_DIVISOR = 30`.
- H3's allocation cuts in `smc/iokit_backend.cr`, `hardware.cr` and
  `daemon/server.cr`.
