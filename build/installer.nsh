# Оформление и защита папок для установщика (подключается через nsis.include).

!define YTM_RUN_KEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define YTM_TRAY_ARG "--start-in-tray"

# При настоящем удалении (не при обновлении) убираем программу из автозапуска
!macro customUnInstall
  ${ifNot} ${isUpdated}
    DeleteRegValue HKCU "${YTM_RUN_KEY}" "${APP_ID}"
  ${endIf}
!macroend

!ifndef BUILD_UNINSTALLER
  Var ytmDesktopBox
  Var ytmAutoStartBox
  Var ytmInTrayBox
  !include LogicLib.nsh
  !include WinMessages.nsh
  !include FileFunc.nsh

  !define YTM_BG "0F0F0F"
  !define YTM_FIELD "212121"
  !define YTM_TEXT "F1F1F1"

  !define MUI_BGCOLOR "${YTM_BG}"
  !define MUI_TEXTCOLOR "${YTM_TEXT}"
  !define MUI_CUSTOMFUNCTION_GUIINIT ytmGuiInit

  # Тёмная тема для стандартного элемента Windows (кнопки, поле ввода).
  !macro ytmDarkControl HANDLE
    System::Call 'uxtheme::SetWindowTheme(p ${HANDLE}, w "DarkMode_Explorer", p 0)'
  !macroend

  !macro ytmText HANDLE
    SetCtlColors ${HANDLE} "${YTM_TEXT}" "${YTM_BG}"
  !macroend

  !macro ytmCollapse ID
    GetDlgItem $0 $HWNDPARENT ${ID}
    System::Call 'user32::MoveWindow(p r0, i 0, i 0, i 0, i 0, i 0)'
  !macroend

  Function ytmGuiInit
    # Windows 10 1903+: тёмные элементы управления и заголовок окна. На старых версиях вызовы ничего не делают.
    System::Call 'uxtheme::#135(i 2)'
    System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 20, *i 1, i 4)'
    SetCtlColors $HWNDPARENT "${YTM_TEXT}" "${YTM_BG}"

    # 1 — «Далее», 2 — «Отмена», 3 — «Назад»
    GetDlgItem $0 $HWNDPARENT 1
    !insertmacro ytmDarkControl $0
    GetDlgItem $0 $HWNDPARENT 2
    !insertmacro ytmDarkControl $0
    GetDlgItem $0 $HWNDPARENT 3
    !insertmacro ytmDarkControl $0

    # Подпись и разделители стандартного окна NSIS. MUI сам включает их видимость
    # на каждой странице, поэтому не прячем, а сжимаем до нуля.
    !insertmacro ytmCollapse 1028
    !insertmacro ytmCollapse 1256
    !insertmacro ytmCollapse 1035
    !insertmacro ytmCollapse 1036
    !insertmacro ytmCollapse 1045
  FunctionEnd

  !macro customWelcomePage
    !define MUI_WELCOMEPAGE_TITLE "$(ytmWelcomeTitle)"
    !define MUI_WELCOMEPAGE_TEXT "$(ytmWelcomeText)"
    !insertmacro MUI_PAGE_WELCOME
  !macroend

  # Ставим только для текущего пользователя: права администратора не нужны,
  # а страница «для всех / только для меня» не показывается.
  !macro customInstallMode
    StrCpy $isForceCurrentInstall "1"
  !macroend

  # Страницу выбора папки вставляем сами, а не через allowToChangeInstallationDirectory:
  # в шаблоне её оформление перехватывает страница режима установки, а к пути прежней
  # установки (youtube-music) дописывается лишняя подпапка.
  !macro customPageAfterChangeDir
    !insertmacro skipPageIfUpdated
    !define MUI_DIRECTORYPAGE_TEXT_TOP "$(ytmDirectoryText)"
    !define MUI_PAGE_CUSTOMFUNCTION_SHOW ytmDirectoryShow
    !insertmacro MUI_PAGE_DIRECTORY

    !define MUI_PAGE_CUSTOMFUNCTION_PRE ytmPickSafeDir
    !define MUI_PAGE_CUSTOMFUNCTION_SHOW ytmInstFilesShow
  !macroend

  !macro customFinishPage
    Function StartApp
      ${If} ${isUpdated}
        StrCpy $1 "--updated"
      ${Else}
        StrCpy $1 ""
      ${EndIf}
      ${StdUtils.ExecShellAsUser} $0 "$launchLink" "open" "$1"
    FunctionEnd

    !define MUI_FINISHPAGE_TITLE "$(ytmFinishTitle)"
    !define MUI_FINISHPAGE_TEXT "$(ytmFinishText)"
    !define MUI_FINISHPAGE_RUN
    !define MUI_FINISHPAGE_RUN_TEXT "$(ytmFinishRun)"
    !define MUI_FINISHPAGE_RUN_FUNCTION "StartApp"
    !define MUI_PAGE_CUSTOMFUNCTION_SHOW ytmFinishShow
    !define MUI_PAGE_CUSTOMFUNCTION_LEAVE ytmFinishLeave
    !insertmacro MUI_PAGE_FINISH
  !macroend

  !macro customHeader
  Function ytmDirectoryShow
    SetCtlColors $mui.DirectoryPage "${YTM_TEXT}" "${YTM_BG}"
    !insertmacro ytmText $mui.DirectoryPage.Text
    !insertmacro ytmText $mui.DirectoryPage.SpaceRequired
    !insertmacro ytmText $mui.DirectoryPage.SpaceAvailable
    # Рамка группы рисуется темой и не перекрашивается, поэтому тему у неё снимаем
    System::Call 'uxtheme::SetWindowTheme(p $mui.DirectoryPage.DirectoryBox, w " ", w " ")'
    !insertmacro ytmText $mui.DirectoryPage.DirectoryBox
    SetCtlColors $mui.DirectoryPage.Directory "${YTM_TEXT}" "${YTM_FIELD}"
    !insertmacro ytmDarkControl $mui.DirectoryPage.BrowseButton
  FunctionEnd

  Function ytmInstFilesShow
    SetCtlColors $mui.InstFilesPage "${YTM_TEXT}" "${YTM_BG}"
    !insertmacro ytmText $mui.InstFilesPage.Text
    !insertmacro ytmDarkControl $mui.InstFilesPage.ShowLogButton
    # Полоса прогресса в цвет значка (COLORREF — 0xBBGGRR)
    System::Call 'uxtheme::SetWindowTheme(p $mui.InstFilesPage.ProgressBar, w " ", w " ")'
    SendMessage $mui.InstFilesPage.ProgressBar 0x409 0 0x5E3CEE
    SendMessage $mui.InstFilesPage.ProgressBar 0x2001 0 0x212121
  FunctionEnd

  Function ytmFinishShow
    # Галочка с темой Windows не принимает цвет текста
    System::Call 'uxtheme::SetWindowTheme(p $mui.FinishPage.Run, w " ", w " ")'
    !insertmacro ytmText $mui.FinishPage.Run

    # Ярлык к этому моменту уже создан установщиком; при обновлении его может не быть,
    # если пользователь удалил его сам
    ${NSD_CreateCheckbox} 120u 106u 195u 10u "$(ytmDesktop)"
    Pop $ytmDesktopBox
    System::Call 'uxtheme::SetWindowTheme(p $ytmDesktopBox, w " ", w " ")'
    !insertmacro ytmText $ytmDesktopBox
    ${If} ${FileExists} "$newDesktopLink"
      ${NSD_Check} $ytmDesktopBox
    ${EndIf}

    ${NSD_CreateCheckbox} 120u 122u 195u 10u "$(ytmAutoStart)"
    Pop $ytmAutoStartBox
    ${NSD_CreateCheckbox} 130u 138u 185u 10u "$(ytmInTray)"
    Pop $ytmInTrayBox
    System::Call 'uxtheme::SetWindowTheme(p $ytmAutoStartBox, w " ", w " ")'
    System::Call 'uxtheme::SetWindowTheme(p $ytmInTrayBox, w " ", w " ")'
    !insertmacro ytmText $ytmAutoStartBox
    !insertmacro ytmText $ytmInTrayBox
    ${NSD_OnClick} $ytmAutoStartBox ytmAutoStartClick

    # При обновлении показываем то, что уже выбрано
    ReadRegStr $0 HKCU "${YTM_RUN_KEY}" "${APP_ID}"
    ${If} $0 != ""
      ${NSD_Check} $ytmAutoStartBox
      StrLen $1 "${YTM_TRAY_ARG}"
      StrCpy $0 $0 "" -$1
      ${If} $0 == "${YTM_TRAY_ARG}"
        ${NSD_Check} $ytmInTrayBox
      ${EndIf}
    ${Else}
      ShowWindow $ytmInTrayBox ${SW_HIDE}
    ${EndIf}
  FunctionEnd

  # «В трее» имеет смысл только вместе с автозапуском
  Function ytmAutoStartClick
    Pop $0
    ${NSD_GetState} $ytmAutoStartBox $0
    ${If} $0 == ${BST_CHECKED}
      ShowWindow $ytmInTrayBox ${SW_SHOW}
    ${Else}
      ${NSD_Uncheck} $ytmInTrayBox
      ShowWindow $ytmInTrayBox ${SW_HIDE}
    ${EndIf}
  FunctionEnd

  # Автозапуск включаем сразу, а настройки программа заберёт из файла при первом
  # запуске (src/providers/login-item.ts), чтобы галочки в её меню совпадали.
  Function ytmFinishLeave
    ${NSD_GetState} $ytmDesktopBox $0
    ${If} $0 != ${BST_CHECKED}
      Delete "$newDesktopLink"
    ${ElseIfNot} ${FileExists} "$newDesktopLink"
      CreateShortCut "$newDesktopLink" "$appExe" "" "$appExe" 0
      WinShell::SetLnkAUMI "$newDesktopLink" "${APP_ID}"
    ${EndIf}
    ClearErrors

    ${NSD_GetState} $ytmAutoStartBox $0
    ${NSD_GetState} $ytmInTrayBox $1
    StrCpy $2 "false"
    StrCpy $3 "false"
    ${If} $0 == ${BST_CHECKED}
      StrCpy $2 "true"
      ${If} $1 == ${BST_CHECKED}
        StrCpy $3 "true"
        WriteRegStr HKCU "${YTM_RUN_KEY}" "${APP_ID}" '"$appExe" ${YTM_TRAY_ARG}'
      ${Else}
        WriteRegStr HKCU "${YTM_RUN_KEY}" "${APP_ID}" '"$appExe"'
      ${EndIf}
    ${Else}
      DeleteRegValue HKCU "${YTM_RUN_KEY}" "${APP_ID}"
    ${EndIf}

    CreateDirectory "$APPDATA\${PRODUCT_NAME}"
    ClearErrors
    FileOpen $4 "$APPDATA\${PRODUCT_NAME}\installer-options.json" w
    ${IfNot} ${Errors}
      FileWrite $4 '{"startAtLogin":$2,"startAtLoginInTray":$3}'
      FileClose $4
    ${EndIf}
  FunctionEnd

  # Удаление программы стирает папку установки целиком. Поэтому ставим только в пустую
  # папку или туда, где программа уже стоит; в остальных случаях добавляем подпапку.
  Function ytmPickSafeDir
    ${If} ${FileExists} "$INSTDIR\${APP_EXECUTABLE_FILENAME}"
    ${AndIf} ${FileExists} "$INSTDIR\resources\app.asar"
      Return
    ${EndIf}

    ${GetFileName} "$INSTDIR" $0
    ${If} $0 != "${APP_FILENAME}"
      StrCpy $INSTDIR "$INSTDIR\${APP_FILENAME}"
    ${EndIf}

    ${Do}
      ${If} ${FileExists} "$INSTDIR\${APP_EXECUTABLE_FILENAME}"
      ${AndIf} ${FileExists} "$INSTDIR\resources\app.asar"
        ${ExitDo}
      ${EndIf}

      StrCpy $1 "0"
      ClearErrors
      FindFirst $2 $3 "$INSTDIR\*.*"
      ${DoWhile} $3 != ""
        ${If} $3 != "."
        ${AndIf} $3 != ".."
          StrCpy $1 "1"
          ${ExitDo}
        ${EndIf}
        ClearErrors
        FindNext $2 $3
        ${If} ${Errors}
          ${ExitDo}
        ${EndIf}
      ${Loop}
      FindClose $2
      ClearErrors

      ${If} $1 == "0"
        ${ExitDo}
      ${EndIf}
      StrCpy $INSTDIR "$INSTDIR\${APP_FILENAME}"
    ${Loop}
  FunctionEnd

    BrandingText " "
    LangString ytmWelcomeTitle ${LANG_ENGLISH} "Hi! Let's turn the music on"
    LangString ytmWelcomeTitle ${LANG_RUSSIAN} "Привет! Включаем музыку"
    LangString ytmWelcomeText ${LANG_ENGLISH} "YouTube Music as a separate app, no browser needed: your library, playlists and recommendations in one window, plus plugins such as ad blocking, synced lyrics and themes. This is an unofficial build, not affiliated with Google.$\r$\n$\r$\nIf the app is already installed, it will be updated. Your sign-in and settings will stay.$\r$\n$\r$\nClose YouTube Music and click Next."
    LangString ytmWelcomeText ${LANG_RUSSIAN} "YouTube Music отдельной программой, без браузера: твоя медиатека, плейлисты и рекомендации в одном окне. А ещё плагины: блокировка рекламы, текст песен, темы оформления и другие. Это неофициальная сборка, с Google она не связана.$\r$\n$\r$\nЕсли программа уже стоит, она обновится. Вход в аккаунт и настройки останутся.$\r$\n$\r$\nЗакрой YouTube Music и нажми «Далее»."
    LangString ytmDirectoryText ${LANG_ENGLISH} "Where should the app live? Click Browse to pick another folder. A YouTube Music subfolder will be created inside it."
    LangString ytmDirectoryText ${LANG_RUSSIAN} "Куда поставить программу? Нажми «Обзор», чтобы выбрать другую папку. Внутри неё появится своя подпапка «YouTube Music»."
    LangString ytmFinishTitle ${LANG_ENGLISH} "All set!"
    LangString ytmFinishTitle ${LANG_RUSSIAN} "Готово, можно слушать!"
    LangString ytmFinishText ${LANG_ENGLISH} "YouTube Music is installed. You can turn on extra features in the Plugins menu."
    LangString ytmFinishText ${LANG_RUSSIAN} "YouTube Music установлен. Дополнительные возможности включаются в меню «Плагины»."
    LangString ytmDesktop ${LANG_ENGLISH} "Desktop shortcut"
    LangString ytmDesktop ${LANG_RUSSIAN} "Ярлык на рабочем столе"
    LangString ytmAutoStart ${LANG_ENGLISH} "Start when the PC turns on"
    LangString ytmAutoStart ${LANG_RUSSIAN} "Запускать при включении ПК"
    LangString ytmInTray ${LANG_ENGLISH} "Start in the tray, without a window"
    LangString ytmInTray ${LANG_RUSSIAN} "При этом сразу прятать в трей"
    LangString ytmFinishRun ${LANG_ENGLISH} "Launch YouTube Music"
    LangString ytmFinishRun ${LANG_RUSSIAN} "Запустить YouTube Music"
  !macroend
!endif
