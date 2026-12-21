module ComCcsdsConfig {
    constant BASE_ID = 0x02000000

    module QueueSizes {
        # comQueue's own async-port message queue. Every event and telemetry packet
        # passes through it, and so does the downlink's comStatusIn, which ASSERTS when
        # the queue is full (only the event/telemetry ports drop). The assert fires in
        # the aggregator's thread and stops all downlink. A catalog build emits 2 events
        # per file in ~250 ms (DP_MAX_FILES = 32 -> ~70), and at 16 slots 17 leftover
        # files killed the link on hardware (2026-12-07). 72 covers a full catalog
        # even if comQueue drains nothing meanwhile. ~190 B/slot (FW_COM_BUFFER_MAX_SIZE
        # 160): ~13.7 KiB; measured 34.7 KB still allocatable after boot at 72.
        constant comQueue = 72
        constant aggregator = 8
    }

    module StackSizes {
        constant comQueue = 8 * 1024
        constant aggregator = 8 * 1024
    }

    module Priorities {
        constant aggregator = 30
        constant comQueue = 29
    }

    module QueueDepths {
        # This is ComCcsds.comQueue's INTERNAL priority-queue depth (allocated inside
        # comQueue.configure(), separate from QueueSizes.comQueue above, which is that
        # same active component's own async-port message queue). Measured directly with
        # a heap probe: at the original values (events=16, tlm=32, file=4) this single
        # call consumed 26 KiB of heap -- by far the largest individual allocation in
        # the whole boot sequence, and the reason cmdSeq's later 5 KiB sequence-buffer
        # allocation had nothing left to work with. Halving once (events=8, tlm=16) only
        # left cmdSeq's allocation succeeding by ~300 bytes -- too marginal to survive
        # steady-state runtime allocations. Halved again for real headroom.
        # events raised back to 20 (2026-11-21): a running sequence emits ~3 events per
        # command within milliseconds, and at 4 a 6-command sequence overflowed this queue
        # and dropped its events (seen on hardware). Each slot is one Fw::ComBuffer (~184 B
        # at FW_COM_BUFFER_MAX_SIZE = 160, not the ~0.5 KiB it was when the numbers above
        # were measured), so +16 slots is ~3 KiB of heap.
        constant events = 20
        constant tlm = 8
        constant file = 4
    }

    module QueuePriorities {
        constant events = 0
        constant tlm = 2
        constant file = 1
    }

    module BuffMgr {
        constant frameAccumulatorSize = 1024
        constant commsBuffSize = 1024
        constant commsFileBuffSize = 1024
        constant commsBuffCount = 6
        constant commsFileBuffCount = 2
        constant commsBuffMgrId = 200
    }
}
