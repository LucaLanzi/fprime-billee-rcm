// ======================================================================
// \title  FprimeBilleeRcm/Os/ZephyrRewindDirectory.cpp
// \brief  Os::Directory for Zephyr with a working rewind()
//
// open(), read() and close() are fprime-zephyr's ZephyrDirectory
// (lib/fprime-zephyr/fprime-zephyr/Os/Directory.cpp); open() also keeps the
// path so that rewind() can close and reopen the directory.
// ======================================================================
#include "FprimeBilleeRcm/Os/ZephyrRewindDirectory.hpp"
#include <Fw/Types/Assert.hpp>
#include <Fw/Types/StringUtils.hpp>
#include <Os/Posix/error.hpp>
#include <cstring>
#include <zephyr/fs/fs.h>

namespace Os {
namespace Zephyr {
namespace Directory {

ZephyrRewindDirectory::ZephyrRewindDirectory() : Os::DirectoryInterface(), m_handle() {}

DirectoryHandle* ZephyrRewindDirectory::getHandle() {
    return &this->m_handle;
}

ZephyrRewindDirectory::Status ZephyrRewindDirectory::open(const char* path, OpenMode mode) {
    int errno_status = 0;
    Status status = Status::OP_OK;

    // If one of the CREATE mode, attempt to create the directory
    if (mode == OpenMode::CREATE_EXCLUSIVE || mode == OpenMode::CREATE_IF_MISSING) {
        if ((errno_status = ::fs_mkdir(path)) != 0) {
            status = Os::Posix::errno_to_directory_status(-1 * errno_status);
            // Already existing is fine, except for CREATE_EXCLUSIVE
            if (status != Status::ALREADY_EXISTS || mode == OpenMode::CREATE_EXCLUSIVE) {
                return status;
            }
            status = Status::OP_OK;
        }
    }
    errno_status = ::fs_opendir(&this->m_handle.m_directory_descriptor, path);
    if (errno_status != 0) {
        return Os::Posix::errno_to_directory_status(-1 * errno_status);
    }
    // Keep the path for rewind(); a path that doesn't fit leaves it empty (rewind unsupported)
    if (::strlen(path) < sizeof(this->m_handle.m_path)) {
        (void)Fw::StringUtils::string_copy(this->m_handle.m_path, path, sizeof(this->m_handle.m_path));
    } else {
        this->m_handle.m_path[0] = '\0';
    }
    return status;
}

ZephyrRewindDirectory::Status ZephyrRewindDirectory::rewind() {
    if (this->m_handle.m_path[0] == '\0') {
        return Status::NOT_SUPPORTED;
    }
    int errno_status = ::fs_closedir(&this->m_handle.m_directory_descriptor);
    if (errno_status == 0) {
        errno_status = ::fs_opendir(&this->m_handle.m_directory_descriptor, this->m_handle.m_path);
    }
    if (errno_status != 0) {
        // Left closed; a later rewind() retries the reopen, read() fails until then
        return Os::Posix::errno_to_directory_status(-1 * errno_status);
    }
    return Status::OP_OK;
}

ZephyrRewindDirectory::Status ZephyrRewindDirectory::read(char* fileNameBuffer, FwSizeType bufSize) {
    FW_ASSERT(fileNameBuffer);
    struct fs_dirent direntData;
    const int errno_status = ::fs_readdir(&this->m_handle.m_directory_descriptor, &direntData);
    if (errno_status != 0) {
        return Os::Posix::errno_to_directory_status(-1 * errno_status);
    }
    if (direntData.name[0] == 0) {
        return Status::NO_MORE_FILES;
    }
    (void)Fw::StringUtils::string_copy(fileNameBuffer, direntData.name, bufSize);
    return Status::OP_OK;
}

void ZephyrRewindDirectory::close() {
    (void)::fs_closedir(&this->m_handle.m_directory_descriptor);
    this->m_handle.m_path[0] = '\0';
}

}  // namespace Directory
}  // namespace Zephyr
}  // namespace Os
