cmake_minimum_required(VERSION 3.22)
project(yohaku-hub VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Qml Quick QuickControls2 DBus)

add_compile_options(-Wall -Wextra -Wpedantic)

set(YOHAKU_COMMON_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../daemon/src")

add_executable(yohaku-hub
  src/main.cpp
  src/hub_backend.cpp
  src/hub_backend.hpp
  ${YOHAKU_COMMON_DIR}/common/settings_store.cpp
  ${YOHAKU_COMMON_DIR}/common/settings_store.hpp
  ${YOHAKU_COMMON_DIR}/common/token_sync.cpp
  ${YOHAKU_COMMON_DIR}/common/token_sync.hpp
  qml/hub.qrc
)

target_include_directories(yohaku-hub PRIVATE
  ${CMAKE_CURRENT_SOURCE_DIR}/src
  ${YOHAKU_COMMON_DIR}
)

target_link_libraries(yohaku-hub PRIVATE
  Qt6::Core
  Qt6::Gui
  Qt6::Widgets
  Qt6::Qml
  Qt6::Quick
  Qt6::QuickControls2
  Qt6::DBus
)

include(GNUInstallDirs)
install(TARGETS yohaku-hub RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES yohaku-hub.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES yohaku-welcome.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES yohaku-notes.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES yohaku-installer.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-settings\" SYMBOLIC)")
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-welcome\" SYMBOLIC)")
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-screencast-picker\" SYMBOLIC)")
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-notes\" SYMBOLIC)")
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-preview\" SYMBOLIC)")
install(CODE "file(CREATE_LINK yohaku-hub \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_BINDIR}/yohaku-installer\" SYMBOLIC)")
