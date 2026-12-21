module rp2350Deployment {

  # ----------------------------------------------------------------------
  # Base ID Convention
  # ----------------------------------------------------------------------
  #
  # All Base IDs follow the 8-digit hex format: 0xDSSCCxxx
  #
  # Where:
  #   D   = Deployment digit (1 for this deployment)
  #   SS  = Subtopology digits (00 for main topology, 01-05 for subtopologies)
  #   CC  = Component digits (00, 01, 02, etc.)
  #   xxx = Reserved for internal component items (events, commands, telemetry)
  #

  # ----------------------------------------------------------------------
  # Defaults
  # ----------------------------------------------------------------------

  module Default {
    constant QUEUE_SIZE = 8
    constant STACK_SIZE = 8 * 1024
  }

  # ----------------------------------------------------------------------
  # Active component instances
  # ----------------------------------------------------------------------

  instance rateGroup1: Svc.ActiveRateGroup base id 0x10001000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 43

  instance rateGroup2: Svc.ActiveRateGroup base id 0x10002000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 42

  instance rateGroup3: Svc.ActiveRateGroup base id 0x10003000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 41

  instance cmdSeq: Svc.CmdSequencer base id 0x10004000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 40

  # ----------------------------------------------------------------------
  # BILLEE Component instances
  # ----------------------------------------------------------------------
 
  instance subsystemManager: Billee.SubsystemManager base id 0x10015000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 44

  instance mcpManager: Billee.McpManager base id 0x10020000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 39

  instance inaManager: Billee.InaManager base id 0x10022000 \
    queue size Default.QUEUE_SIZE \
    stack size Default.STACK_SIZE \
    priority 38

  # Queue size is larger than Default.QUEUE_SIZE: InaManager fires 9 powerReadingOut sends
  # back-to-back within a single run_handler call, and McpManager fires 4 (3 sensors, with
  # the shared arm/science sensor counted twice). Even with `drop` set on the receiving ports
  # (see FPManager.fpp) as a hard backstop, size the queue to comfortably hold a full burst
  # from both managers so readings aren't routinely dropped in normal operation.
  # State-machine signals and power-state changes share this queue too. Kept at 16 (heap is
  # tight): every FPManager input drops or hooks on overflow instead of asserting, and a dropped
  # fault signal is re-sent on the next out-of-bounds sample. Watch FpReadingsDropped.
  instance fpManager: Billee.FPManager base id 0x10024000 \
    queue size 16 \
    stack size Default.STACK_SIZE \
    priority 37

  # Power data products (START_DATA_PRODUCTS). Priority below the Billee managers: recording
  # must never delay fault protection. Queue: one InaManager burst is 9 readings, 24 holds 2+.
  instance dataProducer: Billee.DataProducer base id 0x10026000 \
    queue size 24 \
    stack size Default.STACK_SIZE \
    priority 25

  # ----------------------------------------------------------------------
  # Queued component instances
  # ----------------------------------------------------------------------


  # ----------------------------------------------------------------------
  # Passive component instances
  # ----------------------------------------------------------------------

  instance chronoTime: Zephyr.ZephyrTime base id 0x10010000

  instance rateGroupDriver: Svc.RateGroupDriver base id 0x10011000

  instance systemResources: Svc.SystemResources base id 0x10012000

  instance timer: Zephyr.ZephyrRateDriver base id 0x10013000

  instance comDriver: Zephyr.ZephyrUartDriver base id 0x10014000

  # ----------------------------------------------------------------------
  # Subsystem power-enable GPIO driver instances
  # ----------------------------------------------------------------------

  instance drive1EnableGpio: Zephyr.ZephyrGpioDriver base id 0x10016000

  instance drive2EnableGpio: Zephyr.ZephyrGpioDriver base id 0x10017000

  instance drive3EnableGpio: Zephyr.ZephyrGpioDriver base id 0x10018000

  instance drive4EnableGpio: Zephyr.ZephyrGpioDriver base id 0x10019000

  instance drive5EnableGpio: Zephyr.ZephyrGpioDriver base id 0x1001A000

  instance drive6EnableGpio: Zephyr.ZephyrGpioDriver base id 0x1001B000

  instance armEnableGpio: Zephyr.ZephyrGpioDriver base id 0x1001C000

  instance scienceEnableGpio: Zephyr.ZephyrGpioDriver base id 0x1001D000

  instance eStopStatusGpio: Zephyr.ZephyrGpioDriver base id 0x1001F000

  # ----------------------------------------------------------------------
  # MCP9808 temperature sensor I2C driver instance
  # ----------------------------------------------------------------------

  instance mcpI2cBusDriver: Zephyr.ZephyrI2cDriver base id 0x10021000

  # ----------------------------------------------------------------------
  # INA780B power monitor I2C driver instance
  # ----------------------------------------------------------------------

  instance inaI2cBusDriver: Zephyr.ZephyrI2cDriver base id 0x10023000

}
