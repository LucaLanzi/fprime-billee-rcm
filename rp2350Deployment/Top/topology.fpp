module rp2350Deployment {

  # ----------------------------------------------------------------------
  # Symbolic constants for port numbers
  # ----------------------------------------------------------------------

  enum Ports_RateGroups {
    rateGroup1
    rateGroup2
    rateGroup3
  }

  topology rp2350Deployment {

  # ----------------------------------------------------------------------
  # Subtopology imports
  # ----------------------------------------------------------------------
    import CdhCore.Subtopology
    import ComCcsds.Subtopology
    import DataProducts.Subtopology
    import FileHandling.Subtopology
    
  # ----------------------------------------------------------------------
  # Instances used in the topology
  # ----------------------------------------------------------------------
    instance chronoTime
    instance rateGroup1
    instance rateGroup2
    instance rateGroup3
    instance rateGroupDriver
    instance systemResources
    instance timer
    instance comDriver
    instance cmdSeq

  # ----------------------------------------------------------------------
  # BILLEE Component instances
  # ----------------------------------------------------------------------
    instance subsystemManager
    instance drive1EnableGpio
    instance drive2EnableGpio
    instance drive3EnableGpio
    instance drive4EnableGpio
    instance drive5EnableGpio
    instance drive6EnableGpio
    instance armEnableGpio
    instance scienceEnableGpio
    instance eStopStatusGpio
    instance mcpManager
    instance mcpI2cBusDriver
    instance inaManager
    instance inaI2cBusDriver
    instance fpManager
    instance dataProducer

  # ----------------------------------------------------------------------
  # Pattern graph specifiers
  # ----------------------------------------------------------------------

    command connections instance CdhCore.cmdDisp
    event connections instance CdhCore.events
    telemetry connections instance CdhCore.tlmSend
    text event connections instance CdhCore.textLogger
    health connections instance CdhCore.$health
    param connections instance FileHandling.prmDb
    time connections instance chronoTime

  # ----------------------------------------------------------------------
  # Telemetry packets (only used when TlmPacketizer is used)
  # ----------------------------------------------------------------------

    # include "rp2350DeploymentPackets.fppi"

  # ----------------------------------------------------------------------
  # Direct graph specifiers
  # ----------------------------------------------------------------------

    connections ComCcsds_CdhCore {
      # Core events and telemetry to communication queue
      CdhCore.events.PktSend -> ComCcsds.comQueue.comPacketQueueIn[ComCcsds.Ports_ComPacketQueue.EVENTS]
      CdhCore.tlmSend.PktSend -> ComCcsds.comQueue.comPacketQueueIn[ComCcsds.Ports_ComPacketQueue.TELEMETRY]

      # Router to Command Dispatcher
      ComCcsds.fprimeRouter.commandOut -> CdhCore.cmdDisp.seqCmdBuff
      CdhCore.cmdDisp.seqCmdStatus -> ComCcsds.fprimeRouter.cmdResponseIn
      
    }

    connections ComCcsds_FileHandling {
      # File Downlink to Communication Queue
      FileHandling.fileDownlink.bufferSendOut -> ComCcsds.comQueue.bufferQueueIn[ComCcsds.Ports_ComBufferQueue.FILE]
      ComCcsds.comQueue.bufferReturnOut[ComCcsds.Ports_ComBufferQueue.FILE] -> FileHandling.fileDownlink.bufferReturn

      # Router to File Uplink
      ComCcsds.fprimeRouter.fileOut -> FileHandling.fileUplink.bufferSendIn
      FileHandling.fileUplink.bufferSendOut -> ComCcsds.fprimeRouter.fileBufferReturnIn
    }

    connections Communications {
      # ComDriver buffer allocations
      comDriver.allocate      -> ComCcsds.commsBufferManager.bufferGetCallee
      comDriver.deallocate    -> ComCcsds.commsBufferManager.bufferSendIn
      
      # ComDriver <-> ComStub (Uplink)
      comDriver.$recv                     -> ComCcsds.comStub.drvReceiveIn
      ComCcsds.comStub.drvReceiveReturnOut -> comDriver.recvReturnIn
      
      # ComStub <-> ComDriver (Downlink)
      ComCcsds.comStub.drvSendOut      -> comDriver.$send
      comDriver.ready         -> ComCcsds.comStub.drvConnected
    }

    connections FileHandling_DataProducts {
      # Data Products to File Downlink, through dataProducer so it can delete each file from
      # /lfs once it has been sent (param DELETE_AFTER_DOWNLINK)
      DataProducts.dpCat.fileOut -> dataProducer.fileSendIn
      dataProducer.fileSendOut -> FileHandling.fileDownlink.SendFile
      FileHandling.fileDownlink.FileComplete -> dataProducer.fileDoneIn
      dataProducer.fileDoneOut -> DataProducts.dpCat.fileDone
    }

    connections DataProducer {
      # Every INA780B reading also goes to the recorder
      inaManager.powerReadingOut[1] -> dataProducer.powerReadingIn

      # Containers from / back to the DataProducts subtopology (dpMgr -> dpWriter -> /lfs/dp)
      dataProducer.productGetOut -> DataProducts.Subtopology.productGetIn
      dataProducer.productSendOut -> DataProducts.Subtopology.productSendIn

      # START_DATA_PRODUCTS builds the catalog and starts streaming (once per boot)
      dataProducer.catalogCmdOut -> DataProducts.dpCat.CmdDisp
    }

    connections RateGroups {
      # timer to drive rate group
      timer.CycleOut -> rateGroupDriver.CycleIn

      # Rate group 1 (10 Hz): safety-critical polling, the uplink driver and the sequencer
      rateGroupDriver.CycleOut[Ports_RateGroups.rateGroup1] -> rateGroup1.CycleIn
      rateGroup1.RateGroupMemberOut[0] -> comDriver.schedIn
      rateGroup1.RateGroupMemberOut[1] -> subsystemManager.run
      rateGroup1.RateGroupMemberOut[2] -> inaManager.run
      # 10 Hz like the SCM: delayed sequence commands fire within 100 ms of their time
      # (zero-delay commands don't wait for a tick at all)
      rateGroup1.RateGroupMemberOut[3] -> cmdSeq.schedIn
      # fileManager.ListDirectory emits one entry per tick (FILES_PER_RATE_TICK = 1); without
      # this connection a listing starts and never progresses
      rateGroup1.RateGroupMemberOut[4] -> FileHandling.fileManager.schedIn

      # Rate group 2 (1 Hz): telemetry/downlink housekeeping (same rate as before) + thermal
      rateGroupDriver.CycleOut[Ports_RateGroups.rateGroup2] -> rateGroup2.CycleIn
      rateGroup2.RateGroupMemberOut[0] -> CdhCore.tlmSend.Run
      rateGroup2.RateGroupMemberOut[1] -> FileHandling.fileDownlink.Run
      rateGroup2.RateGroupMemberOut[2] -> systemResources.run
      rateGroup2.RateGroupMemberOut[3] -> ComCcsds.comQueue.run
      rateGroup2.RateGroupMemberOut[4] -> ComCcsds.aggregator.timeout
      rateGroup2.RateGroupMemberOut[5] -> mcpManager.run

      # Rate group 3
      rateGroupDriver.CycleOut[Ports_RateGroups.rateGroup3] -> rateGroup3.CycleIn
      rateGroup3.RateGroupMemberOut[0] -> CdhCore.$health.Run
      rateGroup3.RateGroupMemberOut[1] -> ComCcsds.commsBufferManager.schedIn
      rateGroup3.RateGroupMemberOut[2] -> DataProducts.dpBufferManager.schedIn
      rateGroup3.RateGroupMemberOut[3] -> DataProducts.dpWriter.schedIn
      rateGroup3.RateGroupMemberOut[4] -> DataProducts.dpMgr.schedIn
    }

    connections CdhCore_cmdSeq {
      # Command Sequencer
      cmdSeq.comCmdOut -> CdhCore.cmdDisp.seqCmdBuff
      CdhCore.cmdDisp.seqCmdStatus -> cmdSeq.cmdResponseIn
    }

    connections rp2350Deployment {
      # Subsystem power-enable GPIO wiring
      subsystemManager.Drive1Set -> drive1EnableGpio.gpioWrite
      subsystemManager.Drive2Set -> drive2EnableGpio.gpioWrite
      subsystemManager.Drive3Set -> drive3EnableGpio.gpioWrite
      subsystemManager.Drive4Set -> drive4EnableGpio.gpioWrite
      subsystemManager.Drive5Set -> drive5EnableGpio.gpioWrite
      subsystemManager.Drive6Set -> drive6EnableGpio.gpioWrite
      subsystemManager.ArmSet -> armEnableGpio.gpioWrite
      subsystemManager.ScienceSet -> scienceEnableGpio.gpioWrite

      # E-STOP status input
      subsystemManager.EStopRead -> eStopStatusGpio.gpioRead

      # MCP9808 temperature sensors (I2C1)
      mcpManager.mcpWriteRead -> mcpI2cBusDriver.writeRead

      # INA780B power monitors (I2C0)
      inaManager.busWriteRead -> inaI2cBusDriver.writeRead
    }

    connections FPManager {
      # Sensor readings feeding fault protection
      inaManager.powerReadingOut[0] -> fpManager.powerReadingIn
      mcpManager.thermalReadingOut -> fpManager.thermalReadingIn

      # Fault latch: FPManager inhibits/releases subsystems, bypassing the ground-command path
      fpManager.faultInhibitOut -> subsystemManager.faultInhibitIn

      # Actual power-state changes feed FPManager's undervoltage gating
      subsystemManager.powerStateOut -> fpManager.powerStateIn
    }

  }

}
