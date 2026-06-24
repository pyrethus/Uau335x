cmake_minimum_required(VERSION 3.20)

project(Uau335x
    VERSION 0.1.0
    DESCRIPTION "Auditable client-side QoL and information extensions for WoW 3.3.5a"
    LANGUAGES CXX
)

# Uau335x targets the 32-bit WoW 3.3.5a Windows client.
# The DLL is loaded into Wow.exe, so architecture mismatch is a hard error.
if (NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR
        "Uau335x must be built as 32-bit/x86 because WoW 3.3.5a is a 32-bit process. "
        "Use a Win32 generator/platform, for example: "
        "cmake -S . -B build -G \"Visual Studio 17 2022\" -A Win32"
    )
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(UAU335X_BUILD_DLL "Build Uau335x.dll" ON)

set(UAU335X_WOW_DIR "" CACHE PATH
    "Optional WoW folder. If set, built runtime artifacts may be copied there."
)

if (MSVC)
    add_compile_definitions(
        WIN32_LEAN_AND_MEAN
        NOMINMAX
        _CRT_SECURE_NO_WARNINGS
    )
endif()

if (UAU335X_BUILD_DLL)
    add_subdirectory(Uau335xDll)
endif()
