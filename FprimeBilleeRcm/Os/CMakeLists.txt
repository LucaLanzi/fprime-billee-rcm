####
# Os_File_ZephyrRewind: fprime-zephyr's Os_File_Zephyr (File, FileSystem, Directory) with a
# Directory whose rewind() works. fprime-zephyr's rewind() returns NOT_SUPPORTED, so
# Os::Directory::readDirectory()/getFileCount() always fail on Zephyr, and with them
# DpCatalog's BUILD_CATALOG. File and FileSystem are fprime-zephyr's own sources, unchanged.
# Chosen in rp2350Deployment/CMakeLists.txt (CHOOSES_IMPLEMENTATIONS), which overrides the
# platform's Os_File_Zephyr.
####
if (FPRIME_PLATFORM STREQUAL "Zephyr")
    set(FPRIME_ZEPHYR_OS_DIR "${FPRIME_PROJECT_ROOT}/lib/fprime-zephyr/fprime-zephyr/Os")
    register_fprime_implementation(
        Os_File_ZephyrRewind
      IMPLEMENTS
        Os_File
      DEPENDS
        Fw_Types
        Fw_Time
        kernel
        Os_Posix_Shared
      SOURCES
        "${FPRIME_ZEPHYR_OS_DIR}/File.cpp"
        "${FPRIME_ZEPHYR_OS_DIR}/FileSystem.cpp"
        "${CMAKE_CURRENT_LIST_DIR}/ZephyrRewindDirectory.cpp"
        "${CMAKE_CURRENT_LIST_DIR}/DefaultFile.cpp"
      HEADERS
        "${CMAKE_CURRENT_LIST_DIR}/ZephyrRewindDirectory.hpp"
    )
endif()
