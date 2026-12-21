// ======================================================================
// \title  FprimeBilleeRcm/Os/ZephyrRewindDirectory.hpp
// \brief  Os::Directory for Zephyr with a working rewind()
//
// fprime-zephyr's ZephyrDirectory returns NOT_SUPPORTED from rewind(), and
// Os::Directory::readDirectory() and getFileCount() rewind before and after
// reading, so both always fail on Zephyr (DpCatalog's BUILD_CATALOG uses
// readDirectory). Zephyr's fs API has no rewind, so this one keeps the path
// given to open() and rewinds by closing and reopening the directory.
// ======================================================================
#ifndef FPRIMEBILLEERCM_OS_ZEPHYRREWINDDIRECTORY_HPP
#define FPRIMEBILLEERCM_OS_ZEPHYRREWINDDIRECTORY_HPP
#include <zephyr/fs/fs_interface.h>
#include "Os/Directory.hpp"

namespace Os {
namespace Zephyr {
namespace Directory {

//! Longest directory path (with its terminator) that can be rewound. Longer
//! paths still open and read; only rewind() on them fails, as before.
constexpr FwSizeType REWIND_PATH_SIZE = 96;

struct ZephyrRewindDirectoryHandle : public DirectoryHandle {
    struct fs_dir_t m_directory_descriptor = {};
    char m_path[REWIND_PATH_SIZE] = {};  //!< path given to open(), empty if too long
};

class ZephyrRewindDirectory : public DirectoryInterface {
  public:
    ZephyrRewindDirectory();
    ~ZephyrRewindDirectory() = default;

    DirectoryHandle* getHandle() override;
    Status open(const char* path, OpenMode mode) override;
    //! Closes and reopens the directory at the path open() was given
    Status rewind() override;
    Status read(char* fileNameBuffer, FwSizeType buffSize) override;
    void close() override;

  private:
    ZephyrRewindDirectoryHandle m_handle;
};

}  // namespace Directory
}  // namespace Zephyr
}  // namespace Os
#endif  // FPRIMEBILLEERCM_OS_ZEPHYRREWINDDIRECTORY_HPP
