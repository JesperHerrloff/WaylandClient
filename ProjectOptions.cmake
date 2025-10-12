include(cmake/SystemLink.cmake)
include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(WaylandClient_supports_sanitizers)
  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(WaylandClient_setup_options)
  option(WaylandClient_ENABLE_HARDENING "Enable hardening" ON)
  option(WaylandClient_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    WaylandClient_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    WaylandClient_ENABLE_HARDENING
    OFF)

  WaylandClient_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR WaylandClient_PACKAGING_MAINTAINER_MODE)
    option(WaylandClient_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(WaylandClient_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(WaylandClient_ENABLE_USER_LINKER "Enable user-selected linker" OFF)
    option(WaylandClient_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(WaylandClient_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(WaylandClient_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(WaylandClient_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(WaylandClient_ENABLE_PCH "Enable precompiled headers" OFF)
    option(WaylandClient_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(WaylandClient_ENABLE_IPO "Enable IPO/LTO" ON)
    option(WaylandClient_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(WaylandClient_ENABLE_USER_LINKER "Enable user-selected linker" OFF)
    option(WaylandClient_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(WaylandClient_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(WaylandClient_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(WaylandClient_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(WaylandClient_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(WaylandClient_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(WaylandClient_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(WaylandClient_ENABLE_PCH "Enable precompiled headers" OFF)
    option(WaylandClient_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      WaylandClient_ENABLE_IPO
      WaylandClient_WARNINGS_AS_ERRORS
      WaylandClient_ENABLE_USER_LINKER
      WaylandClient_ENABLE_SANITIZER_ADDRESS
      WaylandClient_ENABLE_SANITIZER_LEAK
      WaylandClient_ENABLE_SANITIZER_UNDEFINED
      WaylandClient_ENABLE_SANITIZER_THREAD
      WaylandClient_ENABLE_SANITIZER_MEMORY
      WaylandClient_ENABLE_UNITY_BUILD
      WaylandClient_ENABLE_CLANG_TIDY
      WaylandClient_ENABLE_CPPCHECK
      WaylandClient_ENABLE_COVERAGE
      WaylandClient_ENABLE_PCH
      WaylandClient_ENABLE_CACHE)
  endif()

  WaylandClient_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (WaylandClient_ENABLE_SANITIZER_ADDRESS OR WaylandClient_ENABLE_SANITIZER_THREAD OR WaylandClient_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(WaylandClient_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(WaylandClient_global_options)
  if(WaylandClient_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    WaylandClient_enable_ipo()
  endif()

  WaylandClient_supports_sanitizers()

  if(WaylandClient_ENABLE_HARDENING AND WaylandClient_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR WaylandClient_ENABLE_SANITIZER_UNDEFINED
       OR WaylandClient_ENABLE_SANITIZER_ADDRESS
       OR WaylandClient_ENABLE_SANITIZER_THREAD
       OR WaylandClient_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${WaylandClient_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${WaylandClient_ENABLE_SANITIZER_UNDEFINED}")
    WaylandClient_enable_hardening(WaylandClient_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(WaylandClient_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(WaylandClient_warnings INTERFACE)
  add_library(WaylandClient_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  WaylandClient_set_project_warnings(
    WaylandClient_warnings
    ${WaylandClient_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  if(WaylandClient_ENABLE_USER_LINKER)
    include(cmake/Linker.cmake)
    WaylandClient_configure_linker(WaylandClient_options)
  endif()

  include(cmake/Sanitizers.cmake)
  WaylandClient_enable_sanitizers(
    WaylandClient_options
    ${WaylandClient_ENABLE_SANITIZER_ADDRESS}
    ${WaylandClient_ENABLE_SANITIZER_LEAK}
    ${WaylandClient_ENABLE_SANITIZER_UNDEFINED}
    ${WaylandClient_ENABLE_SANITIZER_THREAD}
    ${WaylandClient_ENABLE_SANITIZER_MEMORY})

  set_target_properties(WaylandClient_options PROPERTIES UNITY_BUILD ${WaylandClient_ENABLE_UNITY_BUILD})

  if(WaylandClient_ENABLE_PCH)
    target_precompile_headers(
      WaylandClient_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(WaylandClient_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    WaylandClient_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(WaylandClient_ENABLE_CLANG_TIDY)
    WaylandClient_enable_clang_tidy(WaylandClient_options ${WaylandClient_WARNINGS_AS_ERRORS})
  endif()

  if(WaylandClient_ENABLE_CPPCHECK)
    WaylandClient_enable_cppcheck(${WaylandClient_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(WaylandClient_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    WaylandClient_enable_coverage(WaylandClient_options)
  endif()

  if(WaylandClient_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(WaylandClient_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(WaylandClient_ENABLE_HARDENING AND NOT WaylandClient_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR WaylandClient_ENABLE_SANITIZER_UNDEFINED
       OR WaylandClient_ENABLE_SANITIZER_ADDRESS
       OR WaylandClient_ENABLE_SANITIZER_THREAD
       OR WaylandClient_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    WaylandClient_enable_hardening(WaylandClient_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()
