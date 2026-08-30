param(
  [string]$ReportPath = ""
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ReportPath)) {
  $ReportPath = Join-Path $projectRoot "reports\project_audit_latest.md"
}
$reportPath = [IO.Path]::GetFullPath($ReportPath)
$required = @(
  "README.md", "README_zh.md", "CHANGELOG.md", "LICENSE.md", "docs\README.md", "docs\AGENT_HANDOFF.md",
  "docs\WORKSPACE_PATHS.md", "docs\BUILD_READY.md", "docs\BUILD_TEST.md", "docs\CORE.md", "docs\PROGRESS.md", "docs\PROICONS_ICONS.md", "docs\NEW_CHAT_PROMPT.md",
  "scripts\stage_project_for_build.ps1", "scripts\build_mock_hap.ps1", "scripts\verify_mock_hap.ps1",
  "scripts\build_native_dependencies.ps1", "scripts\build_real_hap.ps1", "scripts\verify_real_hap.ps1",
  "scripts\clean_project.ps1", "scripts\backup_project.ps1", "scripts\update_build_info.ps1",
  ".github\workflows\build-harmonyos.yml", ".github\workflows\test-harmonyos-sdk-token.yml",
  ".github\workflows\cleanup-releases.yml"
)
$checks = @()
foreach ($path in $required) {
  $checks += [PSCustomObject]@{ Name = "required:$path"; Pass = Test-Path -LiteralPath (Join-Path $projectRoot $path) }
}
$app = Get-Content -LiteralPath (Join-Path $projectRoot "AppScope\app.json5") -Raw
$profile = Get-Content -LiteralPath (Join-Path $projectRoot "build-profile.json5") -Raw
$entryProfile = Get-Content -LiteralPath (Join-Path $projectRoot "entry\build-profile.json5") -Raw
$moduleProfile = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\module.json5") -Raw
$mainPages = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\base\profile\main_pages.json") -Raw
$cmake = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\cpp\CMakeLists.txt") -Raw
$repository = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\common\storage\ProfileRepository.ets") -Raw
$nativeHeader = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\cpp\native_ssh_core.h") -Raw
$realCore = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\cpp\native_ssh_libssh2.cpp") -Raw
$mockCore = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\cpp\native_ssh_mock.cpp") -Raw
$napi = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\cpp\napi_init.cpp") -Raw
$localShellPath = Join-Path $projectRoot "entry\src\main\cpp\local_shell.cpp"
$localShell = if (Test-Path -LiteralPath $localShellPath) { Get-Content -LiteralPath $localShellPath -Raw } else { "" }
$terminalPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\TerminalPage.ets") -Raw
$terminalManager = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\common\services\TerminalSessionManager.ets") -Raw
$terminalEmulator = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\common\terminal\TerminalEmulator.ets") -Raw
$sftpPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\SftpPage.ets") -Raw
$indexPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\Index.ets") -Raw
$connectionEditPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\ConnectionEditPage.ets") -Raw
$settingsPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\SettingsPage.ets") -Raw
$entryAbility = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\entryability\EntryAbility.ets") -Raw
$appSettingsPath = Join-Path $projectRoot "entry\src\main\ets\common\AppSettings.ets"
$appSettings = if (Test-Path -LiteralPath $appSettingsPath) { Get-Content -LiteralPath $appSettingsPath -Raw } else { "" }
$appThemePath = Join-Path $projectRoot "entry\src\main\ets\common\AppTheme.ets"
$appTheme = if (Test-Path -LiteralPath $appThemePath) { Get-Content -LiteralPath $appThemePath -Raw } else { "" }
$allPageThemeText = (Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages") -Filter "*.ets" -File |
  ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw }) -join "`n"
$unsafeThemeTextColor = $allPageThemeText.Contains(".fontColor(this.accentColor)") -or
  $allPageThemeText.Contains(".fontColor('#F59E0B')") -or $allPageThemeText.Contains(".fontColor('#38BDF8')") -or
  $allPageThemeText.Contains(".fontColor('#DC2626')") -or $allPageThemeText.Contains(".fontColor('#D92D20')")
$verticallyCenteredPageRoot = [regex]::IsMatch($allPageThemeText,
  "\.width\('100%'\)\s*\.height\('100%'\)\s*\.justifyContent\(FlexAlign\.Center\)")
$i18nPath = Join-Path $projectRoot "entry\src\main\ets\common\I18n.ets"
$i18n = if (Test-Path -LiteralPath $i18nPath) { Get-Content -LiteralPath $i18nPath -Raw } else { "" }
$buildInfoPath = Join-Path $projectRoot "entry\src\main\ets\common\BuildInfo.ets"
$buildInfo = if (Test-Path -LiteralPath $buildInfoPath) { Get-Content -LiteralPath $buildInfoPath -Raw } else { "" }
$releaseBuildWorkflowPath = Join-Path $projectRoot ".github\workflows\build-harmonyos.yml"
$releaseBuildWorkflow = if (Test-Path -LiteralPath $releaseBuildWorkflowPath) { Get-Content -LiteralPath $releaseBuildWorkflowPath -Raw } else { "" }
$releaseBuildWorkflowLines = $releaseBuildWorkflow -split "\r?\n"
$skipPackageVerifyEnvLine = @($releaseBuildWorkflowLines | Where-Object { $_.Contains("SKIP_PACKAGE_VERIFY:") })
$skipPackageVerifyIfLine = @($releaseBuildWorkflowLines | Where-Object { $_.Contains("if: ") -and $_.Contains("inputs[") -and $_.Contains(" != true") })
$releaseBuildVerifyToggleOk = ($skipPackageVerifyEnvLine.Count -gt 0) -and -not (($skipPackageVerifyEnvLine -join "`n").Contains("|| true")) -and ($skipPackageVerifyIfLine.Count -gt 0)
$sdkTokenWorkflowPath = Join-Path $projectRoot ".github\workflows\test-harmonyos-sdk-token.yml"
$sdkTokenWorkflow = if (Test-Path -LiteralPath $sdkTokenWorkflowPath) { Get-Content -LiteralPath $sdkTokenWorkflowPath -Raw } else { "" }
$cleanupWorkflowPath = Join-Path $projectRoot ".github\workflows\cleanup-releases.yml"
$cleanupWorkflow = if (Test-Path -LiteralPath $cleanupWorkflowPath) { Get-Content -LiteralPath $cleanupWorkflowPath -Raw } else { "" }
$auditLogModel = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\common\models\ConnectionAuditLog.ets") -Raw
$auditPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\AuditLogPage.ets"
$auditPage = if (Test-Path -LiteralPath $auditPagePath) { Get-Content -LiteralPath $auditPagePath -Raw } else { "" }
$historyPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\ConnectionHistoryPage.ets"
$historyPage = if (Test-Path -LiteralPath $historyPagePath) { Get-Content -LiteralPath $historyPagePath -Raw } else { "" }
$savedHostsPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\SavedHostsPage.ets"
$savedHostsPage = if (Test-Path -LiteralPath $savedHostsPagePath) { Get-Content -LiteralPath $savedHostsPagePath -Raw } else { "" }
$importExportPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\ConnectionImportExportPage.ets"
$importExportPage = if (Test-Path -LiteralPath $importExportPagePath) { Get-Content -LiteralPath $importExportPagePath -Raw } else { "" }
$importExportServicePath = Join-Path $projectRoot "entry\src\main\ets\common\services\ConnectionImportExportService.ets"
$importExportService = if (Test-Path -LiteralPath $importExportServicePath) { Get-Content -LiteralPath $importExportServicePath -Raw } else { "" }
$groupPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\ConnectionGroupPage.ets"
$groupPage = if (Test-Path -LiteralPath $groupPagePath) { Get-Content -LiteralPath $groupPagePath -Raw } else { "" }
$toolboxPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\ToolboxPage.ets"
$toolboxPage = if (Test-Path -LiteralPath $toolboxPagePath) { Get-Content -LiteralPath $toolboxPagePath -Raw } else { "" }
$allSvgIconFiles = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\rawfile") -Filter "*.svg" -File -ErrorAction SilentlyContinue)
$iconoirIconFiles = $allSvgIconFiles
$iconoirIconsValid = $iconoirIconFiles.Count -eq 77
foreach ($iconFile in $iconoirIconFiles) {
  $iconText = Get-Content -LiteralPath $iconFile.FullName -Raw
  if (-not $iconText.Contains("<svg") -or -not $iconText.Contains('stroke-width="1.5"') -or
    -not $iconText.Contains('stroke="currentColor"') -or $iconText.Contains("Security Checkpoint") -or
    $iconText.Contains("<!DOCTYPE html")) {
    $iconoirIconsValid = $false
  }
}
$svgRepoActionFiles = @("iconoir_link.svg", "iconoir_link_slash.svg", "sr_add.svg", "sr_switch.svg")
$svgRepoActionsValid = $true
foreach ($iconName in $svgRepoActionFiles) {
  $iconPath = Join-Path $projectRoot "entry\src\main\resources\rawfile\$iconName"
  if (-not (Test-Path -LiteralPath $iconPath)) { $svgRepoActionsValid = $false; continue }
  $iconText = Get-Content -LiteralPath $iconPath -Raw
  if (-not $iconText.Contains("<svg") -or $iconText.Contains("Security Checkpoint")) { $svgRepoActionsValid = $false }
}
$terminalSettingsPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\TerminalSettingsPage.ets"
$terminalSettingsPage = if (Test-Path -LiteralPath $terminalSettingsPagePath) { Get-Content -LiteralPath $terminalSettingsPagePath -Raw } else { "" }
$aboutPagePath = Join-Path $projectRoot "entry\src\main\ets\pages\AboutPage.ets"
$aboutPage = if (Test-Path -LiteralPath $aboutPagePath) { Get-Content -LiteralPath $aboutPagePath -Raw } else { "" }
$forwardPage = Get-Content -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\pages\PortForwardPage.ets") -Raw
$fullscreenPageNames = @(
  "Index", "ConnectionEditPage", "ConnectionGroupPage", "SavedHostsPage", "AuditLogPage", "ConnectionHistoryPage", "ConnectionImportExportPage", "TerminalPage", "MonitorWebPage",
  "SftpPage", "PortForwardPage", "SettingsPage", "ToolboxPage", "TerminalSettingsPage", "AboutPage",
  "CredentialManagerPage", "RedisClientPage", "OpsNotesPage"
)
$fullscreenPagesHaveAvoidance = $true
foreach ($pageName in $fullscreenPageNames) {
  $pagePath = Join-Path $projectRoot "entry\src\main\ets\pages\$pageName.ets"
  if (-not (Test-Path -LiteralPath $pagePath)) {
    $fullscreenPagesHaveAvoidance = $false
    break
  }
  $pageSource = Get-Content -LiteralPath $pagePath -Raw
  if ($pageName -eq "Index") {
    if (-not ($pageSource.Contains("avoidStatusBarHeight") -and
        $pageSource.Contains("avoidNavigationBarHeight") -and
        $pageSource.Contains("HeaderOverlay") -and
        $pageSource.Contains("headerOverlayHeight") -and
        $pageSource.Contains("bottomNavBottomInset"))) {
      $fullscreenPagesHaveAvoidance = $false
      break
    }
  } elseif ($pageName -eq "MonitorWebPage") {
    if (-not ($pageSource.Contains("avoidStatusBarHeight") -and
        $pageSource.Contains("avoidNavigationBarHeight") -and
        $pageSource.Contains("Blank().height(this.headerStatusInset())") -and
        $pageSource.Contains(".padding({ bottom: this.avoidNavigationBarHeight })"))) {
      $fullscreenPagesHaveAvoidance = $false
      break
    }
  } else {
    if (-not ($pageSource.Contains("avoidStatusBarHeight") -and
        $pageSource.Contains("avoidNavigationBarHeight") -and
        $pageSource.Contains(".padding({ top: this.avoidStatusBarHeight"))) {
      $fullscreenPagesHaveAvoidance = $false
      break
    }
  }
}
$uiSource = (Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\ets") -Filter *.ets -File -Recurse |
  Get-Content -Raw -Encoding UTF8) -join "`n"
$forbiddenCharacterIconCodes = @(0x2039, 0x203A, 0x21BB, 0x2699, 0x25A3, 0x2261, 0x25A4, 0x26BF,
  0x25A6, 0x25B1, 0x25A1, 0x232F, 0x25F7, 0x25F0, 0x25CE, 0x25A0, 0x21E7, 0x221E,
  0x22EF, 0x2295, 0x24D8, 0x275D, 0x232B, 0x2263, 0x21E9, 0x21F5, 0x25D0, 0x2328
  )
$hasForbiddenCharacterIcon = $uiSource -match '\p{So}'
foreach ($code in $forbiddenCharacterIconCodes) {
  if ($uiSource.Contains([string][char]$code)) {
    $hasForbiddenCharacterIcon = $true
    break
  }
}
$forbiddenDemoPassword = "demo.password = " + "'password'"
$allDocs = (Get-ChildItem -LiteralPath $projectRoot -Filter *.md -File -Recurse | Get-Content -Raw) -join "`n"
$readmes = (Get-Content -LiteralPath (Join-Path $projectRoot "README.md") -Raw) + "`n" +
  (Get-Content -LiteralPath (Join-Path $projectRoot "README_zh.md") -Raw)
$themeI18nSecondaryPages = @($auditPage, $historyPage, $importExportPage, $groupPage, $terminalSettingsPage, $aboutPage)
$themeI18nSecondaryPagesCovered = $true
foreach ($pageSource in $themeI18nSecondaryPages) {
  if (-not ($pageSource.Contains("AppTheme") -and
      $pageSource.Contains("I18n") -and
      $pageSource.Contains("@StorageLink('appThemeMode')") -and
      $pageSource.Contains("@StorageLink('appLanguage')"))) {
    $themeI18nSecondaryPagesCovered = $false
    break
  }
}
$themeI18nPrimaryPages = @($indexPage, $connectionEditPage, $terminalPage, $sftpPage, $forwardPage, $toolboxPage)
$themeI18nPrimaryPagesCovered = $true
foreach ($pageSource in $themeI18nPrimaryPages) {
  if (-not ($pageSource.Contains("AppTheme") -and
      $pageSource.Contains("I18n") -and
      $pageSource.Contains("@StorageLink('appThemeMode')") -and
      $pageSource.Contains("@StorageLink('appLanguage')"))) {
    $themeI18nPrimaryPagesCovered = $false
    break
  }
}
$checks += @(
  [PSCustomObject]@{ Name = "bundle-app"; Pass = $app.Contains('"bundleName": "com.open.tabssh"') },
  [PSCustomObject]@{ Name = "bundle-profile"; Pass = $profile.Contains('"bundleName": "com.open.tabssh"') },
  [PSCustomObject]@{ Name = "tracked-signing-material-absent"; Pass = $profile.Contains('"signingConfigs": []') -and -not $profile.Contains('"keyPassword"') -and -not $profile.Contains('"storePassword"') -and -not $profile.Contains('"certpath"') -and -not $profile.Contains('"storeFile"') },
  [PSCustomObject]@{ Name = "abi-arm64"; Pass = $entryProfile.Contains('"arm64-v8a"') },
  [PSCustomObject]@{ Name = "abi-x86_64"; Pass = $entryProfile.Contains('"x86_64"') },
  [PSCustomObject]@{ Name = "mock-explicit"; Pass = $cmake.Contains("native_ssh_mock.cpp") },
  [PSCustomObject]@{ Name = "real-core-explicit"; Pass = $cmake.Contains("native_ssh_libssh2.cpp") },
  [PSCustomObject]@{ Name = "hostkey-contract"; Pass = $nativeHeader.Contains("ConfirmHostKey") -and $realCore.Contains("kHostKeyChanged") },
  [PSCustomObject]@{ Name = "hostkey-ui-warning"; Pass = $terminalPage.Contains("showHostKeyConfirmation") -and $terminalPage.Contains("statusCode === 1002") -and $terminalPage.Contains("pendingHostKey") },
  [PSCustomObject]@{ Name = "sftp-write-core"; Pass = $realCore.Contains("SftpUpload") -and $realCore.Contains("SftpDownload") -and $realCore.Contains("SftpRename") -and $realCore.Contains("SftpChmod") },
  [PSCustomObject]@{ Name = "sftp-write-async-napi"; Pass = $napi.Contains('{"sftpUpload"') -and $napi.Contains('{"sftpDownload"') -and $napi.Contains("AsyncOperation::SFTP_REMOVE") },
  [PSCustomObject]@{ Name = "sftp-mock-disabled"; Pass = $mockCore.Contains("Mock SFTP upload is disabled") -and $mockCore.Contains("Mock SFTP remove is disabled") },
  [PSCustomObject]@{ Name = "sftp-private-temp-cleanup"; Pass = $sftpPage.Contains("context.cacheDir") -and $sftpPage.Contains("fs.unlinkSync") },
  [PSCustomObject]@{ Name = "sftp-large-file-idle-timeout"; Pass = $realCore.Contains("local destination flush failed") -and $sftpPage.Contains("await fs.copyFile") -and -not $sftpPage.Contains("copyFileSync") },
  [PSCustomObject]@{ Name = "forward-real-local"; Pass = $realCore.Contains("libssh2_channel_direct_tcpip_ex") -and $realCore.Contains("CreateLoopbackListener") },
  [PSCustomObject]@{ Name = "forward-real-remote"; Pass = $realCore.Contains("libssh2_channel_forward_listen_ex") -and $realCore.Contains("libssh2_channel_forward_accept") },
  [PSCustomObject]@{ Name = "forward-real-socks5"; Pass = $realCore.Contains("HandleSocksClient") -and $realCore.Contains("request[3] == 0x04") },
  [PSCustomObject]@{ Name = "forward-disconnect-cleanup"; Pass = $realCore.Contains("StopForwardsForSession(sessionId)") -and $realCore.Contains("forward removed and resources released") },
  [PSCustomObject]@{ Name = "forward-async-napi"; Pass = $napi.Contains("ADD_LOCAL_FORWARD") -and $napi.Contains("ADD_REMOTE_FORWARD") -and $napi.Contains("ADD_DYNAMIC_FORWARD") -and $napi.Contains("REMOVE_FORWARD") },
  [PSCustomObject]@{ Name = "forward-mock-disabled"; Pass = $mockCore.Contains("Mock port forwarding is disabled") -and -not $mockCore.Contains('NextId("lfwd")') },
  [PSCustomObject]@{ Name = "forward-ui-three-types"; Pass = $forwardPage.Contains("addLocal") -and $forwardPage.Contains("addRemote") -and $forwardPage.Contains("addDynamic") -and $forwardPage.Contains("forward.socksD") -and $i18n.Contains("SOCKS5 -D") },
  [PSCustomObject]@{ Name = "reconnect-backoff"; Pass = $terminalPage.Contains("5000 * Math.pow") -and $terminalPage.Contains("300000") -and $terminalPage.Contains("reconnectAttempt") },
  [PSCustomObject]@{ Name = "reconnect-intentional-close"; Pass = $terminalPage.Contains("intentionalClose") -and $terminalPage.Contains("cancelReconnectTimer") },
  [PSCustomObject]@{ Name = "reconnect-session-rebuild"; Pass = $terminalManager.Contains("reconnectTab") -and $terminalManager.Contains("NativeSshCore.disconnect(oldSessionId)") -and $terminalManager.Contains("NativeSshCore.createSession(profile)") },
  [PSCustomObject]@{ Name = "reconnect-eof-status"; Pass = $realCore.Contains("libssh2_channel_get_exit_status") -and $terminalManager.Contains("result.code === 0 ? 1008 : 1007") },
  [PSCustomObject]@{ Name = "shell-keepalive"; Pass = $realCore.Contains("libssh2_keepalive_config") -and $realCore.Contains("libssh2_keepalive_send") },
  [PSCustomObject]@{ Name = "reconnect-network-permission"; Pass = $moduleProfile.Contains("ohos.permission.GET_NETWORK_INFO") },
  [PSCustomObject]@{ Name = "reconnect-network-monitor"; Pass = $terminalPage.Contains("connection.createNetConnection") -and $terminalPage.Contains("connection.hasDefaultNet") -and $terminalPage.Contains("netAvailable") -and $terminalPage.Contains("netLost") },
  [PSCustomObject]@{ Name = "reconnect-network-fallback"; Pass = $terminalPage.Contains("300000") -and $terminalPage.Contains("networkPollTimer") },
  [PSCustomObject]@{ Name = "terminal-sgr-colors"; Pass = $terminalEmulator.Contains("applySgr") -and $terminalEmulator.Contains("xtermColor") -and $terminalEmulator.Contains("extendedColor") },
  [PSCustomObject]@{ Name = "terminal-alt-wide-scroll"; Pass = $terminalEmulator.Contains("setAlternateScreen") -and $terminalEmulator.Contains("characterWidth") -and $terminalEmulator.Contains("setScrollRegion") },
  [PSCustomObject]@{ Name = "terminal-protocol-responses"; Pass = $terminalEmulator.Contains("reportStatus") -and $terminalEmulator.Contains("drainResponses") -and $terminalEmulator.Contains("getTitle") },
  [PSCustomObject]@{ Name = "terminal-styled-ui"; Pass = $terminalPage.Contains("TerminalRenderRun") -and $terminalPage.Contains("Span(run.text)") -and $terminalPage.Contains("backgroundColor(Color.Transparent)") -and $terminalPage.Contains("run.cursor") -and $terminalPage.Contains("copyOption") },
  [PSCustomObject]@{ Name = "terminal-pty-resize"; Pass = $terminalPage.Contains("updateTerminalSize") -and $terminalManager.Contains("NativeSshCore.resize") },
  [PSCustomObject]@{ Name = "terminal-application-modes"; Pass = $terminalPage.Contains("isApplicationCursorKeysEnabled") -and $terminalEmulator.Contains("isBracketedPasteEnabled") },
  [PSCustomObject]@{ Name = "no-user-visible-placeholder-actions"; Pass =
    -not $indexPage.Contains("connections.lanPendingToast") -and
    -not $indexPage.Contains("connections.localTerminalToast") -and
    -not $indexPage.Contains("workbench.keysToast") -and
    -not $indexPage.Contains("workbench.redisToast") -and
    -not $indexPage.Contains("workbench.filesToast") -and
    -not $indexPage.Contains("workbench.lanToast") -and
    -not $indexPage.Contains("workbench.notesToast") -and
    -not $toolboxPage.Contains("toolbox.pending") -and
    -not $aboutPage.Contains("about.pending") -and
    -not $settingsPage.Contains("terminalSettings.fontPickerPending") },
  [PSCustomObject]@{ Name = "completed-workbench-routes"; Pass =
    $mainPages.Contains('"pages/TerminalPage"') -and
    $indexPage.Contains("url: 'pages/TerminalPage', params: { mode: 'local' }") -and
    $mainPages.Contains('"pages/CredentialManagerPage"') -and
    $mainPages.Contains('"pages/RedisClientPage"') -and
    $mainPages.Contains('"pages/OpsNotesPage"') -and
    $indexPage.Contains("pages/CredentialManagerPage") -and
    $indexPage.Contains("pages/RedisClientPage") -and
    $indexPage.Contains("pages/OpsNotesPage") },
  [PSCustomObject]@{ Name = "toolbox-route-params-null-safe"; Pass =
    $toolboxPage.Contains("rawParams === undefined || rawParams === null") -and
    $indexPage.Contains("router.pushUrl({ url: 'pages/ToolboxPage' })") },
  [PSCustomObject]@{ Name = "dedicated-lan-features"; Pass =
    $mainPages.Contains('"pages/LanDiscoveryPage"') -and
    $mainPages.Contains('"pages/LanTransferPage"') -and
    $indexPage.Contains("pages/LanDiscoveryPage") -and
    $indexPage.Contains("pages/LanTransferPage") -and
    -not $indexPage.Contains("openToolKey: 'toolbox.topology'") },
  [PSCustomObject]@{ Name = "toolbox-fullscreen-runner-replaces-tools"; Pass =
    $toolboxPage.Contains("if (this.activeToolKey.length > 0)") -and
    $toolboxPage.Contains("this.ToolRunner()") -and
    $toolboxPage.IndexOf("this.ToolRunner()") -lt $toolboxPage.LastIndexOf("this.LocalInfoCard()") },
  [PSCustomObject]@{ Name = "ipv4-ipv6-mode-wired"; Pass =
    $connectionEditPage.Contains("IP_MODE_IPV4") -and
    $connectionEditPage.Contains("IP_MODE_IPV6") -and
    $realCore.Contains('profile.ipMode = JsonString(json, "ipMode", "auto")') -and
    $realCore.Contains('ipMode == "ipv4" ? AF_INET') },
  [PSCustomObject]@{ Name = "post-connect-script-wired"; Pass =
    $connectionEditPage.Contains("profile.postConnectScript") -and
    $terminalManager.Contains("profile.postConnectScript.replace") -and
    $terminalManager.Contains("NativeSshCore.write(channelId, script)") },
  [PSCustomObject]@{ Name = "connection-filter-ui"; Pass = $indexPage.Contains("searchKeyword") -and $indexPage.Contains("favoriteOnly") -and $indexPage.Contains("SORT_FAVORITE_FIRST") },
  [PSCustomObject]@{ Name = "connection-search-highlight"; Pass = $indexPage.Contains("HighlightedText") -and $indexPage.Contains("matchedField") -and $indexPage.Contains("textBackgroundStyle") },
  [PSCustomObject]@{ Name = "connection-bulk-actions"; Pass = $indexPage.Contains("bulkMode") -and $indexPage.Contains("applyBulkFavorite") -and $indexPage.Contains("applyBulkGroup") -and $indexPage.Contains("removeSelectedProfiles") },
  [PSCustomObject]@{ Name = "connection-group-index-entry"; Pass = $indexPage.Contains("openGroupPage") -and $indexPage.Contains("pages/ConnectionGroupPage") -and $indexPage.Contains("selectedGroupId") -and $indexPage.Contains("filter.groupId") },
  [PSCustomObject]@{ Name = "connection-group-repository"; Pass = $repository.Contains("listGroups") -and $repository.Contains("saveGroup") -and $repository.Contains("removeGroup") },
  [PSCustomObject]@{ Name = "connection-rdb-store"; Pass = $repository.Contains("@ohos.data.relationalStore") -and $repository.Contains("RDB_NAME") -and $repository.Contains("TABLE_PROFILES") -and $repository.Contains("TABLE_GROUPS") },
  [PSCustomObject]@{ Name = "connection-rdb-init"; Pass = $entryAbility.Contains("ProfileRepository.initialize") -and $repository.Contains("getRdbStoreSync") -and $repository.Contains("CREATE TABLE IF NOT EXISTS") },
  [PSCustomObject]@{ Name = "connection-rdb-sensitive-scrub"; Pass = $repository.Contains("stored.password = ''") -and $repository.Contains("stored.privateKeyPassphrase = ''") -and $repository.Contains("persistProfile") },
  [PSCustomObject]@{ Name = "connection-audit-model"; Pass = $auditLogModel.Contains("ConnectionAuditLog") -and $auditLogModel.Contains("AUDIT_CONNECT_SUCCESS") -and $auditLogModel.Contains("AUDIT_BULK_ACTION") },
  [PSCustomObject]@{ Name = "connection-audit-rdb"; Pass = $repository.Contains("TABLE_AUDIT_LOGS") -and $repository.Contains("listAuditLogs") -and $repository.Contains("recordAuditLog") -and $repository.Contains("readAuditLogsFromRdb") },
  [PSCustomObject]@{ Name = "connection-audit-page-route"; Pass = (Test-Path -LiteralPath $auditPagePath) -and $mainPages.Contains('"pages/AuditLogPage"') -and $indexPage.Contains("pages/AuditLogPage") },
  [PSCustomObject]@{ Name = "connection-audit-privacy-copy"; Pass = $auditPage.Contains("audit-summary-no-command-output-or-credentials") },
  [PSCustomObject]@{ Name = "connection-audit-export"; Pass = $auditPage.Contains("DocumentViewPicker") -and $auditPage.Contains("buildExportPayload") -and $auditPage.Contains("summary-only") -and $auditPage.Contains("opentabssh-audit-") -and $auditPage.Contains("verifySavedText") },
  [PSCustomObject]@{ Name = "connection-audit-filter"; Pass = $auditPage.Contains("AuditFilterOption") -and $auditPage.Contains("filteredLogs") -and $auditPage.Contains("selectedFilter") -and $auditPage.Contains("AUDIT_CONNECT_FAILURE") },
  [PSCustomObject]@{ Name = "connection-history-page-route"; Pass = (Test-Path -LiteralPath $historyPagePath) -and $mainPages.Contains('"pages/ConnectionHistoryPage"') -and $indexPage.Contains("pages/ConnectionHistoryPage") },
  [PSCustomObject]@{ Name = "connection-history-stats"; Pass = $historyPage.Contains("lastConnectedAt") -and $historyPage.Contains("connectionCount") -and $historyPage.Contains("lastErrorMessage") -and $historyPage.Contains("pages/TerminalPage") },
  [PSCustomObject]@{ Name = "saved-hosts-page-route"; Pass = (Test-Path -LiteralPath $savedHostsPagePath) -and $mainPages.Contains('"pages/SavedHostsPage"') -and $indexPage.Contains("pages/SavedHostsPage") },
  [PSCustomObject]@{ Name = "saved-hosts-management"; Pass = $savedHostsPage.Contains("struct SavedHostsPage") -and $savedHostsPage.Contains("ProfileRepository.listFiltered") -and $savedHostsPage.Contains("ConnectionEditPage") -and $savedHostsPage.Contains("TerminalPage") -and $savedHostsPage.Contains("AUDIT_BULK_ACTION") -and $savedHostsPage.Contains("profileRefreshToken") },
  [PSCustomObject]@{ Name = "connection-import-export-route"; Pass = (Test-Path -LiteralPath $importExportPagePath) -and $mainPages.Contains('"pages/ConnectionImportExportPage"') -and $indexPage.Contains("pages/ConnectionImportExportPage") },
  [PSCustomObject]@{ Name = "connection-import-export-service"; Pass = (Test-Path -LiteralPath $importExportServicePath) -and $importExportService.Contains("buildOpenSshConfig") -and $importExportService.Contains("parseOpenSshConfig") -and $importExportService.Contains("buildBackupJson") -and $importExportService.Contains("parseBackupJson") },
  [PSCustomObject]@{ Name = "connection-import-export-privacy"; Pass = $importExportService.Contains("no passwords") -and $importExportService.Contains("scrubProfile") -and $repository.Contains("importConnections") -and $repository.Contains("profileKeyExists") },
  [PSCustomObject]@{ Name = "connection-import-export-picker"; Pass = $importExportPage.Contains("DocumentViewPicker") -and $importExportPage.Contains("DocumentSaveOptions") -and $importExportPage.Contains("DocumentSelectOptions") -and $importExportPage.Contains("readSelectedText") -and $importExportPage.Contains("verifySavedText") },
  [PSCustomObject]@{ Name = "connection-group-page"; Pass = (Test-Path -LiteralPath $groupPagePath) -and $groupPage.Contains("struct ConnectionGroupPage") -and $groupPage.Contains("addGroup") -and $groupPage.Contains("removeGroup") },
  [PSCustomObject]@{ Name = "connection-group-route"; Pass = $mainPages.Contains('"pages/ConnectionGroupPage"') },
  [PSCustomObject]@{ Name = "connection-group-docs"; Pass = $allDocs.Contains("ConnectionGroupPage") -and $allDocs.Contains("CONNECTION_GROUP_TEST.md") -and $allDocs.Contains("BUILD_READY.md") },
  [PSCustomObject]@{ Name = "toolbox-page-route"; Pass = (Test-Path -LiteralPath $toolboxPagePath) -and $mainPages.Contains('"pages/ToolboxPage"') -and $indexPage.Contains("pages/ToolboxPage") },
  [PSCustomObject]@{ Name = "toolbox-unified-line-icons"; Pass = $toolboxPage.Contains("iconoir_qr_code.svg") -and $toolboxPage.Contains("iconoir_color_filter.svg") -and $toolboxPage.Contains("iconoir_code_brackets.svg") -and -not $toolboxPage.Contains("mc_topology.svg") -and -not $toolboxPage.Contains("<svg") },
  [PSCustomObject]@{ Name = "toolbox-pure-utilities"; Pass = $toolboxPage.Contains("formatJson") -and $toolboxPage.Contains("base64Encode") -and $toolboxPage.Contains("hashText") -and $toolboxPage.Contains("analyzeText") -and $toolboxPage.Contains("convertColor") -and $toolboxPage.Contains("convertUnit") -and $toolboxPage.Contains("showSystemInfo") },
  [PSCustomObject]@{ Name = "toolbox-network-utilities"; Pass = $toolboxPage.Contains("@ohos.net.socket") -and $toolboxPage.Contains("@ohos.net.connection") -and $toolboxPage.Contains("@ohos.net.http") -and $toolboxPage.Contains("runPortScan") -and $toolboxPage.Contains("runConnectivityTest") -and $toolboxPage.Contains("runSpeedTest") -and $toolboxPage.Contains("runUploadTest") -and $toolboxPage.Contains("analyzeNginxConfig") -and $toolboxPage.Contains("replace(/\{/g, '{\n')") -and $toolboxPage.Contains("proxy_pass") },
  [PSCustomObject]@{ Name = "toolbox-upload-speed"; Pass = $toolboxPage.Contains("http.RequestMethod.POST") -and $toolboxPage.Contains("buildUploadPayload") -and $toolboxPage.Contains("toolbox.startSpeedTest") -and $toolboxPage.Contains("speedUploadMbps") },
  [PSCustomObject]@{ Name = "toolbox-public-ip"; Pass = $toolboxPage.Contains("queryPublicIp") -and $toolboxPage.Contains("extractIpAddress") -and $toolboxPage.Contains("https://api.ipify.org") -and $toolboxPage.Contains("https://ifconfig.me/ip") -and $i18n.Contains("toolbox.publicIpButton") },
  [PSCustomObject]@{ Name = "toolbox-subnet-discovery"; Pass = $toolboxPage.Contains("discoverSubnet") -and $toolboxPage.Contains("subnetCandidates") -and $toolboxPage.Contains("defaultIpv4Link") -and $toolboxPage.Contains("22, 80, 443") -and $i18n.Contains("toolbox.discoveryLimit") },
  [PSCustomObject]@{ Name = "toolbox-qr-matrix"; Pass = $toolboxPage.Contains("buildQrMatrix") -and $toolboxPage.Contains("reedSolomonRemainder") -and $toolboxPage.Contains("drawQrFinder") -and $toolboxPage.Contains("normalizeQrPixelMap") -and $toolboxPage.Contains("detectQrGrid") -and $i18n.Contains("toolbox.qrLegend") },
  [PSCustomObject]@{ Name = "toolbox-qr-svg-export"; Pass = $toolboxPage.Contains("buildQrSvg") -and $toolboxPage.Contains("exportQrSvg") -and $toolboxPage.Contains("DocumentSaveOptions") -and $toolboxPage.Contains("verifySavedText") -and $toolboxPage.Contains("QrPreview") -and $i18n.Contains("toolbox.qrSaveSvg") },
  [PSCustomObject]@{ Name = "toolbox-qr-svg-writeback"; Pass = $toolboxPage.Contains("fs.writeSync(destination.fd, this.qrSvgText)") -and $toolboxPage.Contains("this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgSaved')") -and $toolboxPage.Contains("this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgVerifyFailed')") },
  [PSCustomObject]@{ Name = "toolbox-nginx-expanded"; Pass = $toolboxPage.Contains("expandNginxVariables") -and $toolboxPage.Contains("toolbox.nginxUpstreamServers") -and $toolboxPage.Contains("toolbox.nginxVariables") -and $toolboxPage.Contains("include: ") },
  [PSCustomObject]@{ Name = "toolbox-nginx-include-import"; Pass = $toolboxPage.Contains("importNginxIncludeFile") -and $toolboxPage.Contains("readSelectedText('nginx-include')") -and $toolboxPage.Contains("DocumentSelectOptions") -and $toolboxPage.Contains("nginxAnalysisInput") -and $i18n.Contains("toolbox.nginxImportInclude") },
  [PSCustomObject]@{ Name = "toolbox-network-details"; Pass = $toolboxPage.Contains("formatRoutes") -and $toolboxPage.Contains("formatAddressFamily") -and $toolboxPage.Contains("toolbox.routes") },
  [PSCustomObject]@{ Name = "toolbox-all-networks"; Pass = $toolboxPage.Contains("getAllNets") -and $toolboxPage.Contains("getNetCapabilities") -and $toolboxPage.Contains("formatBearerTypes") -and $toolboxPage.Contains("formatNetworkCaps") -and $i18n.Contains("toolbox.multiNetNote") },
  [PSCustomObject]@{ Name = "toolbox-icmp-equivalent"; Pass = $toolboxPage.Contains("runIcmpEquivalentTest") -and $toolboxPage.Contains("toolbox.icmpEquivalent") -and $toolboxPage.Contains("getConnectionProperties") -and $toolboxPage.Contains("probeTcp") -and $i18n.Contains("toolbox.icmpEquivalentPath") -and $i18n.Contains("ICMP raw socket") },
  [PSCustomObject]@{ Name = "workbench-toolbox-entry"; Pass = $indexPage.Contains("openToolboxPage") -and $indexPage.Contains("workbench.toolbox") -and -not $indexPage.Contains("type: 'hosts'") },
  [PSCustomObject]@{ Name = "workbench-host-options-only"; Pass = $indexPage.Contains("WorkbenchHostOptions") -and $indexPage.Contains("workbench.hostOptions") -and $indexPage.Contains("this.openSavedHostsPage()") -and $indexPage.Contains("pages/SavedHostsPage") -and -not $indexPage.Contains("workbench.addHostSub") -and -not $indexPage.Contains("workbench.recentHistoryCountSuffix") -and -not $indexPage.Contains("WorkbenchHostList") -and -not $indexPage.Contains("visibleWorkbenchHosts") },
  [PSCustomObject]@{ Name = "connections-recent-history"; Pass = $indexPage.Contains("recentProfiles") -and $indexPage.Contains(".slice(0, 10)") -and $indexPage.Contains("connections.recentHistory") -and -not $indexPage.Contains("this.ConnectionFilterCard()") -and -not $indexPage.Contains("this.ProfileRow(profile, index)") },
  [PSCustomObject]@{ Name = "local-shell-sandbox-fallback"; Pass = (Test-Path -LiteralPath $localShellPath) -and $cmake.Contains("local_shell.cpp") -and $napi.Contains("openLocalShell") -and $localShell.Contains("SpawnPty") -and $localShell.Contains("SpawnPipes") -and $localShell.Contains("OpenTabSSH sandbox shell") -and $terminalPage.Contains("localTerminal.sandboxReady") },
  [PSCustomObject]@{ Name = "local-shell-network-commands"; Pass = $localShell.Contains("PingHost") -and $localShell.Contains("IPPROTO_ICMP") -and $localShell.Contains("ResolveHost") -and $localShell.Contains("NetworkAddresses") -and $localShell.Contains("BeginSsh") -and $localShell.Contains("ConfirmHostKey") -and $localShell.Contains("OpenShell(process.sshSession)") -and $localShell.Contains("Ctrl+]") },
  [PSCustomObject]@{ Name = "local-shell-secret-input"; Pass = $localShell.Contains("sshStage != 1") -and $localShell.Contains("std::fill(process.sshPassword.begin()") -and $terminalPage.Contains("if (key === 'Enter') this.command = ''") },
  [PSCustomObject]@{ Name = "toolbox-remote-sandbox-lifecycle"; Pass = $toolboxPage.Contains("debugPort: number = 8022") -and $toolboxPage.Contains("debugToken") -and $toolboxPage.Contains("server.listen({ address: '0.0.0.0'") -and $toolboxPage.Contains("supplied !== this.debugToken") -and $toolboxPage.Contains("aboutToDisappear(): void") -and $toolboxPage.Contains("this.stopDebugServer()") },
  [PSCustomObject]@{ Name = "toolbox-remote-sandbox-boundary"; Pass = $toolboxPage.Contains("NativeSshCore.openLocalShell") -and $localShell.Contains('name == "appinfo"') -and $localShell.Contains("Capabilities: filesystem app-sandbox") -and -not $toolboxPage.Contains("console.info(this.debugToken") -and $allDocs.Contains("不是 SSH Server") },
  [PSCustomObject]@{ Name = "workbench-profile-refresh"; Pass = $repository.Contains("notifyProfilesChanged") -and $repository.Contains("profileRefreshToken") -and $entryAbility.Contains("profileRefreshToken") -and $indexPage.Contains("onProfileRefreshTokenChanged") -and $savedHostsPage.Contains("onProfileRefreshTokenChanged") },
  [PSCustomObject]@{ Name = "theme-language-settings"; Pass = $settingsPage.Contains("AppSettingsRepository.setThemeMode") -and $settingsPage.Contains("AppSettingsRepository.setLanguage") -and $settingsPage.Contains("THEME_DARK") -and $settingsPage.Contains("LANG_EN") },
  [PSCustomObject]@{ Name = "theme-language-storage"; Pass = (Test-Path -LiteralPath $appSettingsPath) -and $appSettings.Contains("@ohos.data.preferences") -and $appSettings.Contains("APP_THEME_KEY") -and $appSettings.Contains("APP_LANGUAGE_KEY") -and $entryAbility.Contains("AppSettingsRepository.initialize") },
  [PSCustomObject]@{ Name = "language-system-follow"; Pass = $appSettings.Contains("@ohos.i18n") -and $appSettings.Contains("LANG_SYSTEM") -and $appSettings.Contains("getFirstPreferredLanguage") -and $appSettings.Contains("getPreferredLanguageList") -and $appSettings.Contains("resolveEffectiveLanguage") -and $i18n.Contains("resolveEffectiveLanguage(language)") -and $i18n.Contains("settings.languageSystemSub") -and $indexPage.Contains("LANG_SYSTEM") -and $indexPage.Contains("languageSummaryText") -and $settingsPage.Contains("LANG_SYSTEM") },
  [PSCustomObject]@{ Name = "theme-palettes"; Pass = (Test-Path -LiteralPath $appThemePath) -and $appTheme.Contains("pageBg") -and $appTheme.Contains("cardBg") -and $appTheme.Contains("#171A1E") -and $appTheme.Contains("#F0F4FA") -and $indexPage.Contains("AppTheme") -and $settingsPage.Contains("AppTheme") },
  [PSCustomObject]@{ Name = "theme-readable-semantic-text"; Pass = $appTheme.Contains("dangerText") -and $appTheme.Contains("warningText") -and $appTheme.Contains("successText") -and $appTheme.Contains("infoText") -and $appTheme.Contains("purpleText") -and $appTheme.Contains("cyanText") -and $appTheme.Contains("roseText") -and -not $unsafeThemeTextColor },
  [PSCustomObject]@{ Name = "page-cards-top-aligned"; Pass = -not $verticallyCenteredPageRoot -and $indexPage.Contains("Blank().height(this.contentTopInset())") },
  [PSCustomObject]@{ Name = "theme-glass-chrome"; Pass = $appTheme.Contains("bottomNavBg") -and $appTheme.Contains("#20000000") -and $appTheme.Contains("#30FFFFFF") -and $indexPage.Contains("HeaderOverlay") -and $indexPage.Contains("BottomNavigation") -and $indexPage.Contains("linearGradient") -and $indexPage.Contains("#BB171A1E") -and $indexPage.Contains("#00F0F4FA") -and $indexPage.Contains("backgroundBlurStyle") -and $indexPage.Contains("bottomNavBottomInset") },
  [PSCustomObject]@{ Name = "header-compact-spacing"; Pass = $indexPage.Contains("headerStatusInset") -and $indexPage.Contains("return Math.max(24, this.avoidStatusBarHeight - 18)") -and $indexPage.Contains("return this.headerStatusInset() + 50") -and $indexPage.Contains("return Math.max(52, this.headerOverlayHeight() - 18)") -and $indexPage.Contains(".height(50)") },
  [PSCustomObject]@{ Name = "i18n-zh-en"; Pass = (Test-Path -LiteralPath $i18nPath) -and $i18n.Contains("const ZH_TEXT") -and $i18n.Contains("const EN_TEXT") -and $i18n.Contains("tab.workbench") -and $i18n.Contains("toolbox.title") },
  [PSCustomObject]@{ Name = "settings-tab-expanded"; Pass = $i18n.Contains("'tab.mine': '设置'") -and $indexPage.Contains("SettingsThemeRow") -and $indexPage.Contains("SettingsLanguageRow") -and -not $indexPage.Contains("mine.quote") -and -not $indexPage.Contains("pages/SettingsPage") },
  [PSCustomObject]@{ Name = "build-info-script"; Pass = (Test-Path -LiteralPath $buildInfoPath) -and $buildInfo.Contains("APP_VERSION_NAME") -and $buildInfo.Contains("BUILD_TIME") -and $aboutPage.Contains("APP_VERSION_NAME") -and $aboutPage.Contains("BUILD_TIME") -and (Get-Content -LiteralPath (Join-Path $projectRoot "scripts\build_mock_hap.ps1") -Raw).Contains("update_build_info.ps1") -and (Get-Content -LiteralPath (Join-Path $projectRoot "scripts\build_real_hap.ps1") -Raw).Contains("update_build_info.ps1") -and (Get-Content -LiteralPath (Join-Path $projectRoot "scripts\install_and_smoke.ps1") -Raw).Contains("build-info") },
  [PSCustomObject]@{ Name = "release-build-workflow"; Pass = $releaseBuildWorkflow.Contains("HARMONYOS_SDK_TOKEN") -and $releaseBuildWorkflow.Contains("linux_command_line_tool_6.1.1") -and $releaseBuildWorkflow.Contains("run_hvigor_with_sdk_patch.js") -and $releaseBuildWorkflow.Contains("BuildInfo") -and $releaseBuildWorkflow.Contains("version.env") -and $releaseBuildWorkflow.Contains("SHA256SUMS.txt") -and $releaseBuildWorkflow.Contains('unzip -t "$hap"') -and $releaseBuildWorkflow.Contains("arm64-v8a/.*libentry.so") -and $releaseBuildWorkflow.Contains("x86_64/.*libentry.so") -and $releaseBuildWorkflow.Contains("softprops/action-gh-release@v2") -and $releaseBuildWorkflow.Contains("actions/upload-artifact@v4") -and -not ($releaseBuildWorkflow.Contains("actions/checkout@v7") -or $releaseBuildWorkflow.Contains("actions/setup-java@v5") -or $releaseBuildWorkflow.Contains("actions/setup-node@v6") -or $releaseBuildWorkflow.Contains("actions/upload-artifact@v7")) },
  [PSCustomObject]@{ Name = "release-build-verify-toggle"; Pass = $releaseBuildVerifyToggleOk },
  [PSCustomObject]@{ Name = "sdk-token-workflow"; Pass = $sdkTokenWorkflow.Contains("HARMONYOS_SDK_TOKEN") -and $sdkTokenWorkflow.Contains("gh repo view") -and $sdkTokenWorkflow.Contains("gh release view") -and $sdkTokenWorkflow.Contains("linux-harmonyos-command-line-tool-full.7z") },
  [PSCustomObject]@{ Name = "cleanup-workflow-guard"; Pass = $cleanupWorkflow.Contains("DELETE_ALL_RELEASES") -and $cleanupWorkflow.Contains("permissions:") -and $cleanupWorkflow.Contains("actions: write") -and $cleanupWorkflow.Contains("gh release delete") -and $cleanupWorkflow.Contains("CURRENT_RUN_ID") },
  [PSCustomObject]@{ Name = "theme-i18n-primary-pages"; Pass = $themeI18nPrimaryPagesCovered -and $i18n.Contains("terminal.title") -and $i18n.Contains("sftp.title") -and $i18n.Contains("forward.title") -and $i18n.Contains("edit.titleNew") },
  [PSCustomObject]@{ Name = "theme-i18n-secondary-pages"; Pass = $themeI18nSecondaryPagesCovered -and $i18n.Contains("audit.title") -and $i18n.Contains("groups.title") -and $i18n.Contains("import.title") -and $i18n.Contains("history.title") -and $i18n.Contains("about.title") -and $i18n.Contains("terminalSettings.title") },
  [PSCustomObject]@{ Name = "icon-source-policy"; Pass = (Test-Path -LiteralPath (Join-Path $projectRoot "docs\PROICONS_ICONS.md")) -and (Get-Content -LiteralPath (Join-Path $projectRoot "docs\PROICONS_ICONS.md") -Raw).Contains("Iconoir") },
  [PSCustomObject]@{ Name = "iconoir-launcher"; Pass = ($app.Contains('"icon": "$media:app_icon_iconoir"') -or $app.Contains('"icon": "$media:app_icon_dynamic_')) -and (Test-Path -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\base\media\app_icon_iconoir.svg")) },
  [PSCustomObject]@{ Name = "iconoir-assets-valid"; Pass = $iconoirIconsValid -and -not (Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\rawfile") -Filter "mc_*.svg" -File -ErrorAction SilentlyContinue) },
  [PSCustomObject]@{ Name = "svg-repo-monitor-actions"; Pass = $svgRepoActionsValid -and $indexPage.Contains("iconoir_link.svg") -and $indexPage.Contains("iconoir_link_slash.svg") -and $indexPage.Contains("sr_add.svg") -and $indexPage.Contains("sr_switch.svg") -and -not $indexPage.Contains("sr_plug.svg") -and -not $indexPage.Contains("sr_plug_disconnected.svg") },
  [PSCustomObject]@{ Name = "icon-color-preference"; Pass = $appSettings.Contains("ICON_COLOR_MODE_KEY") -and $appSettings.Contains("setIconColorMode") -and $indexPage.Contains("SettingsIconColorRow") -and $settingsPage.Contains("IconColorRow") -and $i18n.Contains("settings.iconColorful") },
  [PSCustomObject]@{ Name = "icon-transparent-stroke-color"; Pass = $indexPage.Contains("this.iconFilter(color)") -and -not $indexPage.Contains("createIconColorFilter('#FFFFFF')") -and -not $indexPage.Contains(".backgroundColor(color)") -and $settingsPage.Contains("this.iconFilter(color)") -and -not $settingsPage.Contains(".backgroundColor(color)") -and $toolboxPage.Contains("createIconColorFilter(item.color)") -and -not $toolboxPage.Contains(".backgroundColor(item.bgColor)") -and -not $terminalSettingsPage.Contains(".backgroundColor(color)") -and -not $importExportPage.Contains(".backgroundColor(color)") },
  [PSCustomObject]@{ Name = "icon-color-live-refresh"; Pass = $indexPage.Contains("createIconColorFilter(color, this.iconColorMode)") -and $settingsPage.Contains("createIconColorFilter(color, this.iconColorMode)") -and $indexPage.Contains("this.tabIconFilter(index)") -and $indexPage.Contains("inverseColor") -and $indexPage.Contains("IconColorPickerPopup") -and $settingsPage.Contains("IconColorPickerPopup") },
  [PSCustomObject]@{ Name = "connections-varied-icon-colors"; Pass = $indexPage.Contains("connections.sshHostSub'), iconDefaultColor(0)") -and $indexPage.Contains("connections.savedHostsSub'), iconDefaultColor(1)") -and $indexPage.Contains("connections.groupsSub'), iconDefaultColor(2)") -and $indexPage.Contains("connections.lanSub'), iconDefaultColor(4)") -and $indexPage.Contains("iconDefaultColor(index + 1)") },
  [PSCustomObject]@{ Name = "monitor-dynamic-percent-scale"; Pass = $indexPage.Contains("monitorPercentScale(profileId)") -and $indexPage.Contains("observed * 0.12") -and $indexPage.Contains("Math.ceil(padded / 10) * 10") -and $indexPage.Contains("monitorPercentScaleLabel(profileId, 0.75)") -and -not $indexPage.Contains("Text('100%').fontSize(8)") },
  [PSCustomObject]@{ Name = "dynamic-app-icon-daily-color"; Pass = (Test-Path -LiteralPath (Join-Path $projectRoot "entry\src\main\ets\common\DynamicAppIconManager.ets")) -and $entryAbility.Contains("DynamicAppIconManager.apply") -and $appSettings.Contains("currentIconColorMode") -and $appSettings.Contains("DynamicAppIconManager.apply(next)") -and $allDocs.Contains("AppGalleryKit.appInfoManager.queryDynamicIcons") -and (Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\base\media") -Filter "app_icon_dynamic_*.svg" -File).Count -eq 7 },
  [PSCustomObject]@{ Name = "unified-line-bottom-tabs"; Pass = $indexPage.Contains("iconoir_dashboard_dots.svg") -and $indexPage.Contains("iconoir_log_in.svg") -and $indexPage.Contains("iconoir_activity.svg") -and $indexPage.Contains("iconoir_settings.svg") -and -not $indexPage.Contains("mc_topology.svg") },
  [PSCustomObject]@{ Name = "toolbox-dedicated-icons"; Pass = $toolboxPage.Contains("iconoir_dashboard_speed.svg") -and $toolboxPage.Contains("iconoir_qr_code.svg") -and $toolboxPage.Contains("iconoir_ruler.svg") -and $toolboxPage.Contains("createIconColorFilter(item.color)") },
  [PSCustomObject]@{ Name = "toolbox-compact-labeled-icon-grid"; Pass = $toolboxPage.Contains(".width('15%')") -and $toolboxPage.Contains(".height(48)") -and $toolboxPage.Contains("toolShortTitle") -and $toolboxPage.Contains(".fontSize(8)") -and $toolboxPage.Contains("this.activeToolKey === item.titleKey ? 1 : 0") },
  [PSCustomObject]@{ Name = "toolbox-semantic-visual-results"; Pass = $toolboxPage.Contains("TopologyDiagram") -and $toolboxPage.Contains("PortResultGrid") -and $toolboxPage.Contains("SpeedDashboard") -and $toolboxPage.Contains("StructuredOutput") -and $toolboxPage.Contains("colorPreviewValue") -and $allDocs.Contains("工具箱逻辑与呈现审计") },
  [PSCustomObject]@{ Name = "toolbox-visual-hierarchy"; Pass = $toolboxPage.Contains("activeToolSubtitle") -and $toolboxPage.Contains("PanelLabel") -and $toolboxPage.Contains("RawDetailsPanel") -and $toolboxPage.Contains("showToolDetails") -and $i18n.Contains("toolbox.visualResult") },
  [PSCustomObject]@{ Name = "standalone-page-varied-icons"; Pass = $savedHostsPage.Contains("iconDefaultColor(index)") -and $historyPage.Contains("iconDefaultColor(index)") -and $sftpPage.Contains("entry.type === 'dir'") -and $sftpPage.Contains("iconDefaultColor(1)") },
  [PSCustomObject]@{ Name = "unified-soft-blue-buttons"; Pass = $toolboxPage.Contains(".backgroundColor(this.buttonSoftBg())") -and $sftpPage.Contains("AppTheme.controlBg(this.themeMode)") -and $terminalPage.Contains("AppTheme.controlBg(this.themeMode)") },
  [PSCustomObject]@{ Name = "fullscreen-window-avoidance"; Pass = $entryAbility.Contains("setWindowLayoutFullScreen(true)") -and $entryAbility.Contains("getWindowAvoidArea") -and $entryAbility.Contains("avoidStatusBarHeight") -and ($indexPage.Contains("avoidNavigationBarHeight + 72") -or ($indexPage.Contains("contentBottomInset") -and $indexPage.Contains("bottomNavBottomInset") -and $indexPage.Contains("avoidNavigationBarHeight + 96"))) -and $fullscreenPagesHaveAvoidance },
  [PSCustomObject]@{ Name = "no-old-custom-tab-icons"; Pass = -not (Get-ChildItem -LiteralPath (Join-Path $projectRoot "entry\src\main\resources\rawfile") -Filter "tab_*.svg" -File -ErrorAction SilentlyContinue) },
  [PSCustomObject]@{ Name = "no-character-ui-icons"; Pass = -not $hasForbiddenCharacterIcon },
  [PSCustomObject]@{ Name = "no-demo-password"; Pass = -not $repository.Contains($forbiddenDemoPassword) },
  [PSCustomObject]@{ Name = "no-old-bundle-readme"; Pass = -not $readmes.Contains("io.github.opentabssh") },
  [PSCustomObject]@{ Name = "temp-rule"; Pass = $allDocs.Contains("99_Temp") },
  [PSCustomObject]@{ Name = "no-file-list"; Pass = -not (Test-Path -LiteralPath (Join-Path $projectRoot "FILE_LIST.txt")) },
  [PSCustomObject]@{ Name = "no-root-build"; Pass = -not (Test-Path -LiteralPath (Join-Path $projectRoot "build")) },
  [PSCustomObject]@{ Name = "no-entry-build"; Pass = -not (Test-Path -LiteralPath (Join-Path $projectRoot "entry\build")) },
  [PSCustomObject]@{ Name = "no-entry-cxx"; Pass = -not (Test-Path -LiteralPath (Join-Path $projectRoot "entry\.cxx")) },
  [PSCustomObject]@{ Name = "no-crash-dumps"; Pass = -not (Get-ChildItem -LiteralPath $projectRoot -Filter *.dmp -File -Force -ErrorAction SilentlyContinue) }
)

$failed = @($checks | Where-Object { -not $_.Pass })
$passPerRound = $checks.Count - $failed.Count
$lines = @(
  "# Project audit latest",
  "",
  "- Timestamp: $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz'))",
  "- Checks: $($checks.Count)",
  "- PASS: $passPerRound",
  "- FAIL: $($failed.Count)",
  "- Scope: repository structure, bundle/ABI consistency, native SSH/SFTP/forwarding wiring, IPv4/IPv6 selection, credential hygiene, user-visible action routing, connection grouping, RDB persistence, audit log summary, path policy, generated-file cleanup",
  ""
)
if ($failed.Count -gt 0) {
  $lines += "## Failures"
  $lines += ""
  $lines += $failed | ForEach-Object { "- $($_.Name)" }
} else {
  $lines += "All static logic and wiring checks passed. Real SSH, SFTP and forwarding are backed by the libssh2 native implementation; device interoperability still requires runtime verification."
}
New-Item -ItemType Directory -Path (Split-Path -Parent $reportPath) -Force | Out-Null
Set-Content -LiteralPath $reportPath -Value $lines -Encoding UTF8
Get-Content -LiteralPath $reportPath
if ($failed.Count -gt 0) { exit 1 }
