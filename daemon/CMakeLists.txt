cmake_minimum_required(VERSION 3.22)
project(yohaku-core VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

option(BUILD_TESTING "Build CTest unit tests" ON)
option(BUILD_STYLE_PLUGIN "Build Qt6 Yohaku QStyle plugin (libyohakuqt6)" ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets DBus)

add_compile_options(-Wall -Wextra -Wpedantic)

# Shared common library used by yohakud, yohaku CLI, libyohakuqt6, and tests
add_library(yohaku_common STATIC
  src/common/settings_store.cpp
  src/common/settings_store.hpp
  src/common/token_sync.cpp
  src/common/token_sync.hpp
  src/common/dbusmenu_parser.cpp
  src/common/dbusmenu_parser.hpp
)
target_include_directories(yohaku_common PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(yohaku_common PUBLIC Qt6::Core Qt6::Gui Qt6::DBus)

# System, Theme & Global Menu Daemon (yohakud)
add_executable(yohakud
  src/yohakud/main.cpp
  src/yohakud/appmenu_registrar.cpp
  src/yohakud/appmenu_registrar.hpp
  src/yohakud/yohaku_daemon.cpp
  src/yohakud/yohaku_daemon.hpp
)
target_link_libraries(yohakud PRIVATE yohaku_common Qt6::Core Qt6::Gui Qt6::DBus)

# CLI tool (yohaku)
add_executable(yohaku
  src/cli/main.cpp
)
target_link_libraries(yohaku PRIVATE yohaku_common Qt6::Core Qt6::DBus)

# Custom Qt6 QProxyStyle Plugin (Sliders, Switches, Scrollbars, Mineral/Moss Palette)
if(BUILD_STYLE_PLUGIN)
  add_library(yohakuqt6 MODULE
    src/qtstyle/yohaku_style_plugin.cpp
    src/qtstyle/yohaku_style_plugin.hpp
    src/qtstyle/yohaku_proxy_style.cpp
    src/qtstyle/yohaku_proxy_style.hpp
  )
  target_link_libraries(yohakuqt6 PRIVATE yohaku_common Qt6::Core Qt6::Gui Qt6::Widgets)
  set_target_properties(yohakuqt6 PROPERTIES PREFIX "lib")
endif()

include(GNUInstallDirs)
install(TARGETS yohakud yohaku RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
if(BUILD_STYLE_PLUGIN)
  # Install into standard Qt6 styles plugin path on Ubuntu/Debian multiarch or generic
  if(DEFINED YOHAKU_QT_STYLE_INSTALL_DIR)
    install(TARGETS yohakuqt6 LIBRARY DESTINATION "${YOHAKU_QT_STYLE_INSTALL_DIR}")
  else()
    install(TARGETS yohakuqt6 LIBRARY DESTINATION "${CMAKE_INSTALL_LIBDIR}/qt6/plugins/styles")
  endif()
endif()

if(BUILD_TESTING)
  enable_testing()
  find_package(Qt6 REQUIRED COMPONENTS Test)
  add_executable(yohaku_tests
    tests/test_yohaku_common.cpp
  )
  target_link_libraries(yohaku_tests PRIVATE yohaku_common Qt6::Test Qt6::DBus)
  add_test(NAME yohaku_common_tests COMMAND yohaku_tests)
  set_tests_properties(yohaku_common_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=C.UTF-8")
endif()
