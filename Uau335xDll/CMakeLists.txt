add_library(Uau335x SHARED
    src/dllmain.cpp
    src/Uau335xLua.cpp
    src/Uau335xObjects.cpp
    src/Uau335xRuntime.cpp
)

target_compile_features(Uau335x PRIVATE cxx_std_17)

target_include_directories(Uau335x
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/include
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/src
        ${CMAKE_CURRENT_SOURCE_DIR}/..
)

set_target_properties(Uau335x PROPERTIES
    OUTPUT_NAME "Uau335x"
)

if (MSVC)
    target_compile_options(Uau335x PRIVATE
        /W4
        /permissive-
        /Zc:preprocessor
        /Zc:__cplusplus
        /EHsc
    )
endif()

target_compile_definitions(Uau335x PRIVATE
    UAU335X_DLL_BUILD=1
)

target_link_libraries(Uau335x PRIVATE
    version.lib
)

if (UAU335X_WOW_DIR)
    add_custom_command(TARGET Uau335x POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy_if_different
            "$<TARGET_FILE:Uau335x>"
            "${UAU335X_WOW_DIR}/Uau335x.dll"
        COMMENT "Copying Uau335x.dll to WoW folder"
    )
endif()
