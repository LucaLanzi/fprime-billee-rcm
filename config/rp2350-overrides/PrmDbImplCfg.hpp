// Embedded RP2350 sizing for the parameter database. Must be >= the
// deployment's parameter count (17: 10 fpManager, 6 mcpManager, 1 dataProducer): once full, a
// *_PRM_SAVE still answers OK but the value is dropped (PrmDbFull event) and lost at reboot.
#ifndef PRMDB_PRMDBLIMPLCFG_HPP_
#define PRMDB_PRMDBLIMPLCFG_HPP_

namespace {

enum {
    PRMDB_NUM_DB_ENTRIES = 20,
    PRMDB_ENTRY_DELIMITER = 0xA5
};

}

#endif  // PRMDB_PRMDBLIMPLCFG_HPP_
