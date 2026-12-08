# Created on Mon Dec  7 18:14:00 2026
#
# @author: macbuildssys

cmake_minimum_required(VERSION 3.22)
project(perch VERSION 0.0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# Plasma only looks for widgets and modules under /usr
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX /usr CACHE PATH "Install location" FORCE)
endif()

find_package(ECM 6.0 REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)

find_package(Qt6 6.10 REQUIRED COMPONENTS Core DBus Gui Qml Quick)
find_package(KF6 REQUIRED COMPONENTS KIO Service Solid WindowSystem)
qt_standard_project_setup(REQUIRES 6.10)

qt_add_qml_module(islandplugin
    URI org.macbuildssys.perch
    VERSION 1.0
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/org/macbuildssys/perch
    SOURCES plugin/islandplugin.h plugin/islandplugin.cpp
)
target_include_directories(islandplugin PRIVATE plugin)
target_link_libraries(islandplugin PRIVATE Qt6::Core Qt6::DBus Qt6::Gui Qt6::Qml Qt6::Quick KF6::KIOGui KF6::Service KF6::Solid KF6::WindowSystem)

install(TARGETS islandplugin islandpluginplugin
    LIBRARY DESTINATION ${KDE_INSTALL_QMLDIR}/org/macbuildssys/perch)
install(FILES
    ${CMAKE_BINARY_DIR}/qml/org/macbuildssys/perch/qmldir
    ${CMAKE_BINARY_DIR}/qml/org/macbuildssys/perch/islandplugin.qmltypes
    DESTINATION ${KDE_INSTALL_QMLDIR}/org/macbuildssys/perch)
install(DIRECTORY package/ DESTINATION ${KDE_INSTALL_DATADIR}/plasma/plasmoids/org.macbuildssys.perch)
install(FILES icons/perch.svg icons/perch-symbolic.svg
    DESTINATION ${KDE_INSTALL_ICONDIR}/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${KDE_INSTALL_DATADIR}/doc/perch RENAME copyright)

set(CPACK_GENERATOR DEB)
set(CPACK_PACKAGE_CONTACT "macbuildssys")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "A bird's-eye view of everything going on in KDE Plasma")
set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS "plasma-workspace (>= 4:6.6), plasma-pa, powerdevil, qml6-module-org-kde-layershell, qml6-module-org-kde-bluezqt, qml6-module-org-kde-kirigami, qml6-module-qtquick, qml6-module-qtquick-window, qml6-module-qtquick-shapes, qml6-module-qtquick-effects")
set(CPACK_DEBIAN_FILE_NAME "perch_amd64.deb")
# A name the widget briefly had, so installing this one takes that away
set(CPACK_DEBIAN_PACKAGE_CONFLICTS "plasma-island")
set(CPACK_DEBIAN_PACKAGE_REPLACES "plasma-island")
include(CPack)
