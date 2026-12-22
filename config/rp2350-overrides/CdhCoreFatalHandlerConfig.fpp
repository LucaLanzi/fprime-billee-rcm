module CdhCore {

    # F Prime's default handler raises SIGABRT, which hangs this board with the power enables
    # still latched. The Zephyr one reboots, and boot drives every enable LOW (Main.cpp).
    instance fatalHandler: Zephyr.FatalHandler base id CdhCoreConfig.BASE_ID + 0x07000

}
