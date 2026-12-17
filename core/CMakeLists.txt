cmake_minimum_required(VERSION 3.22)
project(orion-core VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Qml Quick)
include(GNUInstallDirs)

set(ORION_QML_DIR "${CMAKE_INSTALL_LIBDIR}/qt6/qml" CACHE STRING "Qt QML module directory")

# QML plugin: Orion.Core. Loaded by both the shell (Quickshell) and every app.
add_library(orioncoreplugin MODULE src/sys.cpp src/sys.h src/plugin.cpp)
target_link_libraries(orioncoreplugin PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick)

# Host process for Orion apps: orion-app <name> [args...]
add_executable(orion-app src/main.cpp)
target_link_libraries(orion-app PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick)

install(TARGETS orioncoreplugin LIBRARY DESTINATION "${ORION_QML_DIR}/Orion/Core")
install(FILES src/qmldir DESTINATION "${ORION_QML_DIR}/Orion/Core")
install(TARGETS orion-app RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
