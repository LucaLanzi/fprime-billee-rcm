# CLAUDE.md: notes for the next agent

F´ (v4.2.2) flight software for the BILLEE Rover Control Module: RP2350
(Pico 2 footprint, W25Q128JV 16 MB flash) on Zephyr. The README is the full
manual. Below is what you need to work safely and the traps that have
already cost time.

## Repo layout

| Path | What |
|---|---|
| `rp2350Deployment/Top/` | Topology: `instances.fpp` (ids, queues, priorities), `topology.fpp` (wiring), `rp2350DeploymentTopology.cpp` (hand-written config: /lfs paths, GPIO, I2C, `dataProducer.configure`) |
| `lib/fprime-billee/` | **Submodule** (github LucaLanzi/fprime-billee, branch `lucadev`): Billee components, state machines and types |
| `lib/fprime`, `lib/fprime-zephyr`, `lib/zephyr-workspace` | Framework / platform / Zephyr (west). Don't edit; override instead |
| `config/rp2350-overrides/` | Subtopology config overrides (DataProducts, CdhCore, ComCcsds, FileHandling, DpCatalog, PrmDb) |
| `FprimeBilleeRcm/Config/` | Project-wide F´ constant overrides (`FpConstants.fpp`, `PlatformCfg.fpp`, `TlmChanImplCfg.hpp`) |
| `FprimeBilleeRcm/Os/` | `Os_File_ZephyrRewind`: fprime-zephyr's file/directory implementation with a working `Directory::rewind()` (chosen in `rp2350Deployment/CMakeLists.txt`) |
| `boards/rpi_pico2_rp2350a_m33.overlay` | Devicetree: GPIOs, I2C0/1, USB CDC console, 16 MB flash, LittleFS partition |
| `prj.conf` | Zephyr Kconfig (threads, heap, LittleFS, USB) |
| `Sequences/` | `.seq` command sequences (`make sequences` compiles them) |
| `DataProducerHelper/` | `dp_to_csv.py`: downlinked power data products → CSVs (`make dp-csv`) |
| `docs/` | `OPERATOR_MANUAL.md`, `DEBUG.md`, this file |

Billee components (`lib/fprime-billee/Components`): `SubsystemManager` (power
enables, E-STOP), `InaManager` (9 × INA780B on I2C0, 10 Hz), `McpManager`
(MCP9808 on I2C1, 1 Hz), `FPManager` (fault protection, one `FPStateMachine`
latch per subsystem), `DataProducer` (power data products, below).

## Make targets

`make setup` / `make setup-zephyr` (once; on a new machine check that
`lib/zephyr-workspace/modules/fs/littlefs` exists: without the littlefs west
module Kconfig silently drops LittleFS, `/lfs` never mounts, and sequences,
saved parameters and data products all fail; `west update littlefs` fetches it), `make build-rp2350` (clean
generate + build → `build-artifacts/zephyr.uf2` and the dictionary),
`make cpfirm [mac|wsl]` (flash; on Linux uses picotool `-f`, which reboots
a running board into BOOTSEL), `make gds [mac|wsl]`, `make sequences`,
`make dp-csv`. Incremental rebuild that keeps hand edits to generated
files: `fprime-venv/bin/fprime-util build zephyr`.

## Hard rules (each one has broken the board before)

- **Thread pool is exact.** `CONFIG_DYNAMIC_THREAD_POOL_SIZE` (prj.conf) must
  be ≥ the number of active components; it is 21 with exactly 21 in use
  (count the `.start(` calls in the generated rp2350DeploymentTopologyAc.cpp).
  A new active component needs +1 (8 KiB static RAM each). Every active
  component's stack must equal `CONFIG_DYNAMIC_THREAD_STACK_SIZE` (8192).
- **Telemetry buckets are exact.** `TLMCHAN_HASH_BUCKETS`
  (`FprimeBilleeRcm/Config/TlmChanImplCfg.hpp`) must be ≥ the dictionary's
  channel count, or the first write of the extra channel asserts. Count with
  `python3 -c "import json;print(len(json.load(open('build-artifacts/zephyr/fprime-zephyr-deployment/dict/rp2350DeploymentTopologyDictionary.json'))['telemetryChannels']))"`.
- **Heap is tight and invisible in the build output.** The heap is all RAM
  after `_end`, so the linker's RAM % says nothing about it. Queue depths,
  BufferManager bins, DpCatalog slots and `allocateBuffer` calls all come out
  of it at boot. When boot goes silent or a BufferManager/Serializable
  assert fires, measure with the heap probe (README → "Runtime heap
  management"). Remove probe calls before committing: printk shares the
  GDS UART.
- **Async ports fed by a rate group need `drop` (or `hook`).** F´'s default
  overflow kind asserts *in the sender's thread*: a full queue on
  inaManager's `run` once killed rateGroup1 (uplink and all) when slow I2C
  reads outlasted the 10 Hz tick. The same goes for `ComQueue.comStatusIn`:
  it shares comQueue's message queue with every event and telemetry packet,
  and asserts in the aggregator's thread when an event burst fills it, which
  stops all downlink. Keep `ComCcsdsConfig.QueueSizes.comQueue` (72) above the
  largest burst (a dpCat catalog build logs 2 events per file).
- **Paths must be absolute under `/lfs`.** Zephyr can't resolve relative
  paths (prmDb and DataProducts both shipped with `./...` and failed).
- **FPP config overrides** replace the framework file by *filename*: copy
  the whole file and change values, or later constants go undefined.
- **Flash is 16 MB** on the RCM. `/lfs` = 13 MB LittleFS at offset 3 MB.
  Never flash the 16 MB layout onto a stock 4 MB Pico 2: addresses wrap,
  and LittleFS overwrites the firmware. Resizing the partition reformats
  `/lfs` (re-upload sequences, re-run `prmDb.PRM_SAVE_FILE`).

## /lfs layout

`/lfs/seq/*.bin` sequences · `/lfs/PrmDb.dat` saved parameters ·
`/lfs/dp/Dp_*.fdp` power data products (transient: deleted after downlink) ·
`/lfs/DpState.dat` DpCatalog's transmitted-state file.

## Power data products (DataProducer)

```
inaManager.powerReadingOut[1] → dataProducer (keeps every 2nd 10 Hz poll = 5 Hz)
  → PowerContainer (16 polls × 9 sensors × 26 B = 3744 B, ~3.2 s) → dpMgr → dpWriter → /lfs/dp
  → dpCat (streaming, remainActive) → dataProducer.fileSendIn → fileDownlink → GDS
fileDownlink.FileComplete → dataProducer.fileDoneIn (deletes the file) → dpCat.fileDone
```

- `START_DATA_PRODUCTS` / `STOP_DATA_PRODUCTS`. The state machine
  (`StateMachines/DataProducerStateMachine`): `IDLE`/`RECORDING` → choice
  `CHECK`. Starting while recording stops (sends the partial container),
  clears, and begins again. Containers are taken lazily, so no empty files.
- On the **first start after boot**, DataProducer sends `dpCat.BUILD_CATALOG`
  and `START_XMIT_CATALOG NO_WAIT true` itself (port `catalogCmdOut` →
  `dpCat.CmdDisp`; dpCat's opcodes are mirrored in DataProducer.cpp because
  the generated constants are protected). It never rebuilds after that:
  rebuilding while a file is in flight leaves dpCat's in-flight node dangling.
- dpCat needs `Os::Directory::readDirectory()`, which rewinds the directory;
  fprime-zephyr's `rewind()` is just `NOT_SUPPORTED`, so `FprimeBilleeRcm/Os`
  replaces the platform's `Os_File_Zephyr` with one whose rewind closes and
  reopens (paths up to 95 chars; `FW_DIRECTORY_HANDLE_MAX_SIZE` = 112 holds it).
  Without it every `BUILD_CATALOG` fails with status 10. `/lfs/dp` is created
  in `configureTopology()`: neither dpWriter nor dpCat creates it.
- `DELETE_AFTER_DOWNLINK` (param, default true) deletes each file once
  FileDownlink reports STATUS_OK. That means *handed to the link*, not
  acknowledged by the GDS: with no GDS attached, files are deleted unseen.
  Set it false for such runs, then run `Sequences/DownlinkDataProducts.seq`.
- Sizing ties: `DataProducer::CONTAINER_DATA_SIZE` is static_asserted (in
  rp2350DeploymentTopology.cpp) to fit
  `DataProductsConfig::BuffMgr::dpBufferStoreSize` (4096 × 3 buffers = 12 KiB
  heap). `DP_MAX_FILES = 32` (`config/rp2350-overrides/DpCatalogCfg.hpp`) is
  the backlog dpCat can track (~100 s if the link drops). Further files stay
  on flash until the next BUILD_CATALOG.
- Ground: the GDS scripts pass `--file-storage-directory
  DataProducerHelper/downlink`, so files land in
  `DataProducerHelper/downlink/fprime-downlink/` (named
  `_lfs_dp_Dp_<id>_<sec>_<usec>.fdp`: the GDS flattens the board path); `make dp-csv` decodes them
  with the build's dictionary (fprime-gds's `DataProductDecoder`, in-process)
  into `DataProducerHelper/output/<run>/{logic,arm,science,drive}.csv`.
  Runs are split where board time jumps back or pauses > 2 s (or > 5 poll
  intervals when polls are slower, as on the sensorless bench). An immediate
  START-while-recording stays in the same CSV run.
  `python DataProducerHelper/dp_to_csv.py --selftest` checks the CSV logic.
  Downlinked files and CSVs are gitignored.
- Decoding needs the dictionary of the firmware that **recorded** the data.
  Renumbering record ids or changing `PowerSample` breaks older files.

## Test bench

A Jetson Orin Nano (`luquitolanzi@192.168.4.97`, repo at
`~/billee-hardware-2027/fprime-billee-rcm`) has a test RP2350 on
`/dev/ttyBILLEE_RCM` and runs the GDS as the `billee-lan-gds` systemd
service (web UI on :5000; `make gds-service-status`, `make gds-attach`). The
test RP2350 has **no sensors**: INA reads fail and come through as
`valid=false` zeros, which still exercises the whole data-product path. It has no I2C pull-ups
either, so after a warm boot every read times out (100 ms each) and polls
run at ~0.5 Hz instead of 10 Hz: a container takes ~30 s, not ~3 s.

Test-bench-only edits, never committed: the overlay's 4 MB flash layout
(see "Flash is 16 MB" above), and the 1200-baud reboot-to-BOOTSEL hook in
`rp2350Deployment/Main.cpp` that lets `picotool load -x` reflash without the
button. Ask
the user for credentials; don't store them in the repo. A Claude Code CLI
is installed there (`~/.local/bin/claude`).

## Git

Work on `lucadev`. Billee component changes are committed in the
`lib/fprime-billee` submodule first, then the superproject's submodule
pointer is bumped. Only commit or push when the user asks.
