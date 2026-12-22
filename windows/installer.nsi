; Per-user installer, so it never asks for an administrator password.
Unicode true
!include "MUI2.nsh"

Name "LinkPicker"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\LinkPicker"
RequestExecutionLevel user
SetCompressor /SOLID lzma

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "LinkPicker"
VIAddVersionKey "FileDescription" "LinkPicker Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" ""

!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\LinkPicker.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Set up LinkPicker as the default browser"
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

!define CLIENT "Software\Clients\StartMenuInternet\LinkPicker"
!define UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\LinkPicker"

!macro UrlClass id
  WriteRegStr HKCU "Software\Classes\${id}" "" "URL:LinkPicker"
  WriteRegStr HKCU "Software\Classes\${id}" "URL Protocol" ""
  WriteRegStr HKCU "Software\Classes\${id}\DefaultIcon" "" "$INSTDIR\LinkPicker.exe,0"
  WriteRegStr HKCU "Software\Classes\${id}\shell\open\command" "" '"$INSTDIR\LinkPicker.exe" "%1"'
!macroend

Section
  SetOutPath "$INSTDIR"
  File "/oname=LinkPicker.exe" "${EXE}"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\LinkPicker.lnk" "$INSTDIR\LinkPicker.exe"

  !insertmacro UrlClass "LinkPickerURL"
  !insertmacro UrlClass "linkpicker"

  ; Lists LinkPicker as a browser in Settings > Default apps.
  WriteRegStr HKCU "${CLIENT}" "" "LinkPicker"
  WriteRegStr HKCU "${CLIENT}\DefaultIcon" "" "$INSTDIR\LinkPicker.exe,0"
  WriteRegStr HKCU "${CLIENT}\shell\open\command" "" '"$INSTDIR\LinkPicker.exe"'
  WriteRegStr HKCU "${CLIENT}\Capabilities" "ApplicationName" "LinkPicker"
  WriteRegStr HKCU "${CLIENT}\Capabilities" "ApplicationDescription" "Choose which browser opens a link"
  WriteRegStr HKCU "${CLIENT}\Capabilities" "ApplicationIcon" "$INSTDIR\LinkPicker.exe,0"
  WriteRegStr HKCU "${CLIENT}\Capabilities\URLAssociations" "http" "LinkPickerURL"
  WriteRegStr HKCU "${CLIENT}\Capabilities\URLAssociations" "https" "LinkPickerURL"
  WriteRegStr HKCU "Software\RegisteredApplications" "LinkPicker" "${CLIENT}\Capabilities"

  WriteRegStr HKCU "${UNINSTALL}" "DisplayName" "LinkPicker"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayIcon" "$INSTDIR\LinkPicker.exe"
  WriteRegStr HKCU "${UNINSTALL}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINSTALL}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL}" "NoRepair" 1
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\LinkPicker.exe"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\LinkPicker.lnk"
  DeleteRegKey HKCU "Software\Classes\LinkPickerURL"
  DeleteRegKey HKCU "Software\Classes\linkpicker"
  DeleteRegKey HKCU "${CLIENT}"
  DeleteRegValue HKCU "Software\RegisteredApplications" "LinkPicker"
  DeleteRegKey HKCU "${UNINSTALL}"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd
