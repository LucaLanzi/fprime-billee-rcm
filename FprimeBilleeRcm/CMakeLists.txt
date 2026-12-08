# This CMake file is intended to register project-wide objects.
# This allows for reuse between deployments, or other projects.

add_fprime_subdirectory("${CMAKE_CURRENT_LIST_DIR}/Config")
add_fprime_subdirectory("${CMAKE_CURRENT_LIST_DIR}/Os")
add_fprime_subdirectory("${CMAKE_CURRENT_LIST_DIR}/Components")
