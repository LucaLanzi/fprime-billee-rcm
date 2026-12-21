module DataProductsConfig {
    constant BASE_ID = 0x04000000

    module QueueSizes {
        constant dpCat = 8
        constant dpMgr = 8
        constant dpWriter = 8
        constant dpBufferManager = 8
    }

    module StackSizes {
        constant dpCat = 8 * 1024
        constant dpMgr = 8 * 1024
        constant dpWriter = 8 * 1024
        constant dpBufferManager = 8 * 1024
    }

    module Priorities {
        constant dpCat = 24
        constant dpMgr = 23
        constant dpWriter = 22
        constant dpBufferManager = 21
    }

    @ Power data-product containers (Billee.DataProducer): one being filled, one being written
    @ by dpWriter, one spare. 4096 = one LittleFS block; DataProducer's container size is
    @ static_asserted against it in rp2350DeploymentTopology.cpp. 12 KiB of heap.
    module BuffMgr {
        constant dpBufferStoreSize = 4096
        constant dpBufferStoreCount = 3
        constant dpBufferManagerId = 300
    }

    @ Absolute /lfs paths: Zephyr can't resolve relative ones (same as prmDb). The state file is
    @ kept outside dpDir so BUILD_CATALOG doesn't try to parse it as a data product.
    module Paths {
        constant dpDir = "/lfs/dp"
        constant dpState = "/lfs/DpState.dat"
    }
}
