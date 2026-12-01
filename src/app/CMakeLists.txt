# ── Static library: models + AppRoot + QML module (linkable from tests) ─
add_library(logitune-app-lib STATIC
    AppRoot.cpp
    models/DeviceModel.cpp
    models/SettingsModel.cpp
    models/ButtonModel.cpp
    models/ActionFilterModel.cpp
    models/ActionModel.cpp
    models/ProfileModel.cpp
    models/EditorModel.cpp
    services/ActiveDeviceResolver.cpp
    services/DeviceCommandHandler.cpp
    services/ButtonActionDispatcher.cpp
    services/RadialMenuController.cpp
    services/ProfileOrchestrator.cpp
    dialogs/GitHubIssueBuilder.cpp
    dialogs/CrashReportDialog.cpp
    TrayManager.cpp
)

target_include_directories(logitune-app-lib PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${CMAKE_CURRENT_SOURCE_DIR}/models
    ${CMAKE_CURRENT_SOURCE_DIR}/services
)

target_link_libraries(logitune-app-lib PUBLIC logitune-core Qt6::Quick Qt6::Widgets)
if(TARGET LayerShellQt::Interface)
    target_link_libraries(logitune-app-lib PUBLIC LayerShellQt::Interface)
    target_compile_definitions(logitune-app-lib PRIVATE LOGITUNE_LAYER_SHELL)
endif()
target_compile_definitions(logitune-app-lib PUBLIC
    PROJECT_VERSION="${PROJECT_VERSION}"
    PROJECT_VERSION_FULL="${LOGITUNE_DISPLAY_VERSION}"
)

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

# Qt 6.5+ handles QML subdirectories automatically via QTP0004.
# Qt 6.4: QT_RESOURCE_ALIAS maps subdirectory files to flat type names.
if(COMMAND qt_policy)
    qt_policy(SET QTP0004 NEW)
else()
    foreach(_file
        SideNav BatteryChip LogituneSlider LogituneToggle InfoCallout
        DetailPanel KeystrokeCapture ButtonCallout ActionsPanel
        DeviceCard DeviceRender AppProfileBar Toast EditorToolbar
        EditableText ConflictBanner DiffModal HotspotControl RadialMenuRing
        RadialActionIcon RadialMenuEditor RadialActionCatalog RadialMenuEditorRing)
        set_source_files_properties(qml/components/${_file}.qml
            PROPERTIES QT_RESOURCE_ALIAS qml/${_file}.qml)
    endforeach()
    foreach(_file PointScrollPage ButtonsPage EasySwitchPage HapticsPage SettingsPage)
        set_source_files_properties(qml/pages/${_file}.qml
            PROPERTIES QT_RESOURCE_ALIAS qml/${_file}.qml)
    endforeach()
endif()

qt_add_qml_module(logitune-app-lib
    URI Logitune
    VERSION 1.0
    RESOURCE_PREFIX /
    OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/Logitune
    QML_FILES
        qml/Theme.qml
        qml/Main.qml
        qml/RadialMenuOverlay.qml
        qml/RadialMenuEditorPage.qml
        qml/HomeView.qml
        qml/DeviceView.qml
        qml/AppSettingsView.qml
        qml/components/SideNav.qml
        qml/components/BatteryChip.qml
        qml/components/LogituneSlider.qml
        qml/components/LogituneToggle.qml
        qml/components/InfoCallout.qml
        qml/components/DetailPanel.qml
        qml/components/KeystrokeCapture.qml
        qml/components/ButtonCallout.qml
        qml/components/ActionsPanel.qml
        qml/components/DeviceCard.qml
        qml/components/DeviceRender.qml
        qml/components/AppProfileBar.qml
        qml/components/Toast.qml
        qml/components/EditorToolbar.qml
        qml/components/EditableText.qml
        qml/components/ConflictBanner.qml
        qml/components/DiffModal.qml
        qml/components/HotspotControl.qml
        qml/components/RadialMenuRing.qml
        qml/components/RadialActionIcon.qml
        qml/components/RadialMenuEditor.qml
        qml/components/RadialActionCatalog.qml
        qml/components/RadialMenuEditorRing.qml
        qml/pages/PointScrollPage.qml
        qml/pages/ButtonsPage.qml
        qml/pages/EasySwitchPage.qml
        qml/pages/HapticsPage.qml
        qml/pages/SettingsPage.qml
    RESOURCES
        qml/assets/logitune-icon.svg
        qml/assets/logitune-tray.svg
        qml/assets/actions/LICENSE.md
        qml/assets/actions/copy.svg
        qml/assets/actions/clipboard-paste.svg
        qml/assets/actions/scissors.svg
        qml/assets/actions/undo-2.svg
        qml/assets/actions/redo-2.svg
        qml/assets/actions/keyboard.svg
        qml/assets/actions/terminal.svg
        qml/assets/actions/play.svg
        qml/assets/actions/skip-forward.svg
        qml/assets/actions/skip-back.svg
        qml/assets/actions/volume-2.svg
        qml/assets/actions/volume-1.svg
        qml/assets/actions/volume-x.svg
        qml/assets/actions/arrow-left.svg
        qml/assets/actions/arrow-right.svg
        qml/assets/actions/sun.svg
        qml/assets/actions/camera.svg
        qml/assets/actions/monitor.svg
        qml/assets/actions/calculator.svg
        qml/assets/actions/x.svg
        qml/assets/actions/gauge.svg
        qml/assets/actions/mouse.svg
        qml/assets/actions/circle-off.svg
        qml/assets/actions/folder.svg
        qml/assets/actions/sparkles.svg
        qml/assets/actions/grid.svg
        qml/assets/actions/edit.svg
        qml/assets/actions/trash.svg
        qml/assets/actions/more.svg
        qml/assets/actions/help.svg
        qml/assets/actions/settings.svg
        qml/assets/actions/plus.svg
)

# ── Executable: main entry point ─────────────────────────────────────────
qt_add_executable(logitune
    main.cpp
)

set(LOGITUNE_TS_FILES
    ${CMAKE_SOURCE_DIR}/translations/logitune_ru.ts
)
qt_add_translations(logitune
    TS_FILES ${LOGITUNE_TS_FILES}
    RESOURCE_PREFIX /i18n
)

target_link_libraries(logitune PRIVATE logitune-app-lib logitune-app-libplugin Qt6::Svg Qt6::DBus Qt6::Widgets)
target_link_options(logitune PRIVATE -rdynamic)

install(TARGETS logitune DESTINATION bin)
