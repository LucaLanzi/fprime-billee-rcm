// Embedded RP2350 sizing for the data-product catalog.
#ifndef SVC_DPCATALOG_CONFIG_HPP_
#define SVC_DPCATALOG_CONFIG_HPP_

#include <Fw/FPrimeBasicTypes.hpp>

namespace Svc {
static const FwIndexType DP_MAX_DIRECTORIES = 2;
// Files dpCat can track at once. While streaming only ~1 is pending; 32 = ~100 s of backlog
// (a 3.2 s file each) if the link drops. Files beyond that stay on /lfs and are picked up by
// the next BUILD_CATALOG. Each slot costs ~100 B of heap.
static const FwIndexType DP_MAX_FILES = 32;
}  // namespace Svc

#endif  // SVC_DPCATALOG_CONFIG_HPP_
