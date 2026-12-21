# Sequences

Command sequences for the RCM (`rp2350Deployment`). Each `.seq` file is plain
text, one command per line. `cmdSeq` runs the commands one at a time and stops
at the first one that fails. Full syntax and workflow:
[`docs/OPERATOR_MANUAL.md` → Command sequences](../docs/OPERATOR_MANUAL.md#command-sequences-cmdseq).

Commands marked `R00:00:00` go out as soon as the previous one answers. The
`Configure*On` sequences wait 1 s before power-ON so the fault clear takes effect.

| Sequence | What it does |
|---|---|
| `ConfigureDrivetrainOn.seq` | Powers the drivetrain off, sets `DRIVETRAIN_BOUNDS` to 13.6 V / 20 V / 80 A and saves it to flash, clears the DRIVETRAIN fault latch, then powers the drivetrain on. |
| `ConfigureArmOn.seq` | The same for the arm: `ARM_BOUNDS` 18.6 V / 28 V / 80 A. |
| `ConfigureScienceOn.seq` | The same for science: `SCIENCE_BOUNDS` 18.6 V / 28 V / 80 A. |
| `TestBoardDrivetrainTeleop.seq` | Clears the DRIVETRAIN and SCIENCE fault latches, exempts wheel 4 (`DRIVE4`) from fault protection, sets `SCIENCE_BOUNDS` to the drivetrain's 13.6 V / 35 V / 100 A, then powers on the drivetrain and science. The two parameter changes aren't saved, so a reboot reverts them. |

No power-on sequence can get past an engaged E-STOP. The power-ON command is
refused (`PowerOnRejected`), and the sequence stops there. Release the button
and run the sequence again.

## Running them

Flashing a board and loading the `Configure*On` sequences from scratch? Follow
[`docs/OPERATOR_MANUAL.md`](../docs/OPERATOR_MANUAL.md#flash-the-board-and-load-the-configureon-sequences).

1. Build the firmware so the dictionary exists (`make build-rp2350`). Then
   `make sequences` compiles every `.seq` here into
   `build-artifacts/sequences/<name>.bin`. A typo or a wrong argument fails
   at this step instead of on the board.
2. Upload: either paste or load the `.seq` in the GDS **Sequence** tab and press
   **Uplink** (it compiles and sends to `/lfs/seq/<name>.bin`), or upload the
   `.bin` to `/lfs/seq/` from the **Uplink** tab. Wait for `FileReceived`.
3. `cmdSeq.CS_VALIDATE /lfs/seq/<name>.bin`, then
   `cmdSeq.CS_RUN /lfs/seq/<name>.bin BLOCK`.

Uploaded sequences stay on the board across reboots and reflashes, so step 2
is only needed when a sequence changes. **Before uploading a changed version,
delete the old one:** `fileManager.RemoveFile /lfs/seq/<name>.bin false`.
