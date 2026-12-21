// ======================================================================
// \title  FprimeBilleeRcm/Os/DefaultFile.cpp
// \brief  Os_File_ZephyrRewind delegates: fprime-zephyr's File and FileSystem,
//         and ZephyrRewindDirectory in place of its ZephyrDirectory
// ======================================================================
#include "FprimeBilleeRcm/Os/ZephyrRewindDirectory.hpp"
#include "Os/Delegate.hpp"
#include "Os/Directory.hpp"
#include "Os/File.hpp"
#include "Os/FileSystem.hpp"
#include "fprime-zephyr/Os/File.hpp"
#include "fprime-zephyr/Os/FileSystem.hpp"

namespace Os {
FileInterface* FileInterface::getDelegate(FileHandleStorage& aligned_new_memory, const FileInterface* to_copy) {
    return Os::Delegate::makeDelegate<FileInterface, Os::Zephyr::File::ZephyrFile>(aligned_new_memory, to_copy);
}
FileSystemInterface* FileSystemInterface::getDelegate(FileSystemHandleStorage& aligned_new_memory) {
    return Os::Delegate::makeDelegate<FileSystemInterface, Os::Zephyr::FileSystem::ZephyrFileSystem>(
        aligned_new_memory);
}
DirectoryInterface* DirectoryInterface::getDelegate(DirectoryHandleStorage& aligned_new_memory) {
    return Os::Delegate::makeDelegate<DirectoryInterface, Os::Zephyr::Directory::ZephyrRewindDirectory>(
        aligned_new_memory);
}
}  // namespace Os
