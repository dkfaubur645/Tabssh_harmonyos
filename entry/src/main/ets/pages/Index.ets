import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import fs from '@ohos.file.fs';
import drawing from '@ohos.graphics.drawing';
import { ConnectionProfile } from '../common/models/ConnectionProfile';
import {
  ConnectionGroup,
  ProfileFilter,
  SORT_CONNECTION_COUNT_DESC,
  SORT_FAVORITE_FIRST,
  SORT_HOST_ASC,
  SORT_LAST_CONNECTED_DESC,
  SORT_MANUAL,
  SORT_NAME_ASC,
  createDefaultProfileFilter
} from '../common/models/ConnectionGroup';
import { ProfileRepository } from '../common/storage/ProfileRepository';
import { NativeJsonResult, NativeSshCore } from '../common/native/NativeSshCore';
import { createIconColorFilter, iconDefaultColor } from '../common/IconUtils';
import { OptionLayout } from '../common/OptionLayout';
import { AUDIT_BULK_ACTION } from '../common/models/ConnectionAuditLog';
import { AppTheme } from '../common/AppTheme';
import {
  AppSettingsRepository,
  APP_FONT_SIZE_KEY,
  EFFECTIVE_THEME_KEY,
  AUTO_COMPRESS_KEY,
  AUTO_SAVE_KEY,
  DEBUG_KEEP_SCREEN_ON_KEY,
  ICON_COLORFUL,
  ICON_COLOR_MODE_KEY,
  LANG_EN,
  LANG_SYSTEM,
  LANG_ZH,
  MAX_FILE_SIZE_KEY,
  TERMINAL_FONT_FAMILY_KEY,
  TERMINAL_FONT_COLOR_KEY,
  TERMINAL_FONT_SIZE_KEY,
  TERMINAL_THEME_KEY,
  TERMINAL_EXTRA_KEYS_KEY,
  THEME_DARK,
  THEME_APP,
  THEME_LIGHT,
  THEME_SYSTEM
} from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { APP_VERSION_NAME, BUILD_TIME } from '../common/BuildInfo';

interface WorkbenchAction {
  titleKey: string;
  icon: Resource;
  type: string;
}

interface BottomTabItem {
  titleKey: string;
  icon: Resource;
}

interface SortChipItem {
  titleKey: string;
  mode: string;
}

interface MonitorMenuButton {
  text: string;
  color: string;
}

@Entry
@Component
struct Index {
  @State profiles: ConnectionProfile[] = [];
  @State recentProfiles: ConnectionProfile[] = [];
  @State profileCount: number = 0;
  @State nativeVersion: string = '';
  @State activeTab: number = 0;
  @State searchKeyword: string = '';
  @State sortMode: string = SORT_MANUAL;
  @State favoriteOnly: boolean = false;
  @State groups: ConnectionGroup[] = [];
  @State selectedGroupId: string = '';
  @State bulkMode: boolean = false;
  @State selectedProfileIds: string[] = [];
  @State monitorStatuses: Record<string, string> = {};
  @State monitorDetails: Record<string, string> = {};
  @State monitoringProfileIds: string[] = [];
  @State monitoredProfileIds: string[] = [];
  @State monitorHistories: Record<string, string> = {};
  @State showMonitorPicker: boolean = false;
  @State showIconColorPicker: boolean = false;
  @State showSettingsChoicePicker: boolean = false;
  @State settingsChoicePickerId: string = '';
  @State settingsChoicePickerValue: string = '';
  @State currentMonitorProfileId: string = '';
  @State currentMonitorDetailText: string = '';
  @State currentMonitorHistoryText: string = '';
  @State currentMonitorStatusText: string = '';
  @State monitorLastUpdatedAt: number = 0;
  @State monitorViewRevision: number = 0;
  @State monitorConnectedProfileIds: string[] = [];
  @State currentMonitorWebUrl: string = '';
  @State storageSummary: string = '';
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink(EFFECTIVE_THEME_KEY) effectiveThemeMode: string = THEME_LIGHT;
  @State settingsRevision: number = 0;
  @StorageLink(ICON_COLOR_MODE_KEY) iconColorMode: string = ICON_COLORFUL;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  @StorageLink(DEBUG_KEEP_SCREEN_ON_KEY) debugKeepScreenOn: boolean = true;
  @StorageLink(AUTO_SAVE_KEY) autoSave: boolean = true;
  @StorageLink(AUTO_COMPRESS_KEY) autoCompress: boolean = false;
  @StorageLink(MAX_FILE_SIZE_KEY) maxFileSizeMb: number = 100;
  @StorageLink(APP_FONT_SIZE_KEY) appFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_SIZE_KEY) terminalFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_FAMILY_KEY) terminalFontFamily: string = 'monospace';
  @StorageLink(TERMINAL_FONT_COLOR_KEY) terminalFontColorMode: string = ICON_COLORFUL;
  @StorageLink(TERMINAL_THEME_KEY) terminalThemeMode: string = THEME_APP;
  @StorageLink(TERMINAL_EXTRA_KEYS_KEY) terminalExtraKeysEnabled: boolean = true;
  @StorageLink('profileRefreshToken')
  @Watch('onProfileRefreshTokenChanged')
  profileRefreshToken: number = 0;

  private readonly accentColor: string = '#0A84FF';
  private monitorRefreshTimer: number = -1;
  private monitorSessionIds: Record<string, string> = {};
  private monitorWebUrls: Record<string, string> = {};
  private monitorWebDetectionAttemptedIds: string[] = [];

  private onlineMonitorCount(): number {
    let count: number = 0;
    Object.keys(this.monitorStatuses).forEach((key: string) => {
      if (this.monitorStatuses[key] === this.t('monitor.sshOnline')) count++;
    });
    return count;
  }

  private terminalFontSizeLabel(): string {
    if (this.terminalFontSizeMode === 'extraSmall') return this.t('common.extraSmall');
    if (this.terminalFontSizeMode === 'small') return this.t('common.small');
    if (this.terminalFontSizeMode === 'large') return this.t('common.large');
    return this.t('common.medium');
  }

  private appFontSizeLabel(): string {
    if (this.appFontSizeMode === 'small') return this.t('common.small');
    if (this.appFontSizeMode === 'large') return this.t('common.large');
    return this.t('common.medium');
  }

  private setAppFontSize(mode: string): void {
    this.appFontSizeMode = mode;
    AppSettingsRepository.setAppFontSize(mode);
    this.refreshSettingsView();
  }

  private setTerminalFontSize(mode: string): void {
    this.terminalFontSizeMode = mode;
    AppSettingsRepository.setTerminalFontSize(mode);
    this.refreshSettingsView();
  }

  private settingsLanguageMenu(): MenuElement[] {
    return [
      { value: this.t('common.system'), action: () => this.setLanguage(LANG_SYSTEM) },
      { value: this.t('common.chinese'), action: () => this.setLanguage(LANG_ZH) },
      { value: this.t('common.english'), action: () => this.setLanguage(LANG_EN) }
    ];
  }

  private settingsThemeMenu(): MenuElement[] {
    return [
      { value: this.t('common.system'), action: () => this.setThemeMode(THEME_SYSTEM) },
      { value: this.t('common.light'), action: () => this.setThemeMode(THEME_LIGHT) },
      { value: this.t('common.dark'), action: () => this.setThemeMode(THEME_DARK) }
    ];
  }

  private settingsTerminalThemeMenu(): MenuElement[] {
    return [
      { value: this.t('common.followApp'), action: () => this.setTerminalTheme(THEME_APP) },
      { value: this.t('common.light'), action: () => this.setTerminalTheme(THEME_LIGHT) },
      { value: this.t('common.dark'), action: () => this.setTerminalTheme(THEME_DARK) }
    ];
  }

  private terminalThemeLabel(): string {
    if (this.terminalThemeMode === THEME_APP) return this.t('common.followApp');
    return this.terminalThemeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light');
  }

  private setTerminalTheme(mode: string): void {
    this.terminalThemeMode = mode;
    AppSettingsRepository.setTerminalTheme(mode);
    this.refreshSettingsView();
  }

  private terminalFontColorLabel(): string {
    if (this.terminalFontColorMode === ICON_COLORFUL) return this.t('settings.iconColorful');
    if (this.terminalFontColorMode === '#38BDF8') return this.t('settings.iconCyan');
    if (this.terminalFontColorMode === '#34D399') return this.t('settings.iconGreen');
    if (this.terminalFontColorMode === '#A78BFA') return this.t('settings.iconPurple');
    if (this.terminalFontColorMode === '#FB923C') return this.t('settings.iconOrange');
    if (this.terminalFontColorMode === '#F472B6') return this.t('settings.iconRose');
    return this.t('settings.iconGray');
  }

  private settingsTerminalFontColorMenu(): MenuElement[] {
    const modes: string[] = [ICON_COLORFUL, '#38BDF8', '#34D399', '#A78BFA', '#FB923C', '#F472B6', '#E5E7EB'];
    const items: MenuElement[] = [];
    modes.forEach((mode: string) => {
      const item: MenuElement = { value: mode === ICON_COLORFUL ? this.t('settings.iconColorful') :
        (mode === '#38BDF8' ? this.t('settings.iconCyan') : (mode === '#34D399' ? this.t('settings.iconGreen') :
          (mode === '#A78BFA' ? this.t('settings.iconPurple') : (mode === '#FB923C' ? this.t('settings.iconOrange') :
            (mode === '#F472B6' ? this.t('settings.iconRose') : this.t('settings.iconGray')))))), action: () => {
              this.terminalFontColorMode = mode; AppSettingsRepository.setTerminalFontColor(mode); this.refreshSettingsView();
            } };
      items.push(item);
    });
    return items;
  }

  private themeModeLabel(): string {
    if (this.themeMode === THEME_SYSTEM) return this.t('common.system');
    return this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light');
  }

  private settingsSizeMenu(terminal: boolean): MenuElement[] {
    const modes: string[] = terminal ? ['extraSmall', 'small', 'medium', 'large'] : ['small', 'medium', 'large'];
    const items: MenuElement[] = [];
    modes.forEach((mode: string) => {
      const item: MenuElement = { value: mode === 'extraSmall' ? this.t('common.extraSmall') : (mode === 'small' ? this.t('common.small') :
        (mode === 'large' ? this.t('common.large') : this.t('common.medium'))),
        action: () => terminal ? this.setTerminalFontSize(mode) : this.setAppFontSize(mode) };
      items.push(item);
    });
    return items;
  }

  private settingsTerminalFamilyMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    ['monospace', 'sans-serif', 'serif'].forEach((family: string) => {
      const item: MenuElement = { value: family, action: () => {
        this.terminalFontFamily = family; AppSettingsRepository.setTerminalFontFamily(family); this.refreshSettingsView(); } };
      items.push(item);
    });
    return items;
  }

  private settingsMaxFileMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    [50, 100, 200, 500].forEach((size: number) => {
      const item: MenuElement = { value: size.toString() + ' MB', action: () => {
        this.maxFileSizeMb = size; AppSettingsRepository.setMaxFileSize(size); this.refreshSettingsView(); } };
      items.push(item);
    });
    return items;
  }

  private cycleTerminalFontSize(): void {
    const next: string = this.terminalFontSizeMode === 'small' ? 'medium' :
      (this.terminalFontSizeMode === 'medium' ? 'large' : 'small');
    this.terminalFontSizeMode = next;
    AppSettingsRepository.setTerminalFontSize(next);
  }

  private cycleTerminalFontFamily(): void {
    const next: string = this.terminalFontFamily === 'monospace' ? 'sans-serif' :
      (this.terminalFontFamily === 'sans-serif' ? 'serif' : 'monospace');
    this.terminalFontFamily = next;
    AppSettingsRepository.setTerminalFontFamily(next);
  }

  private toggleTerminalExtraKeys(): void {
    this.terminalExtraKeysEnabled = !this.terminalExtraKeysEnabled;
    AppSettingsRepository.setTerminalExtraKeys(this.terminalExtraKeysEnabled);
  }

  private cycleMaxFileSize(): void {
    let next: number = 50;
    if (this.maxFileSizeMb === 50) next = 100;
    else if (this.maxFileSizeMb === 100) next = 200;
    else if (this.maxFileSizeMb === 200) next = 500;
    this.maxFileSizeMb = next;
    AppSettingsRepository.setMaxFileSize(next);
  }

  private directorySize(path: string): number {
    let total: number = 0;
    try {
      fs.listFileSync(path).forEach((name: string) => {
        const child: string = path + '/' + name;
        try {
          const stat: fs.Stat = fs.statSync(child);
          total += stat.isDirectory() ? this.directorySize(child) : stat.size;
        } catch (error) {
        }
      });
    } catch (error) {
    }
    return total;
  }

  private formatBytes(bytes: number): string {
    if (bytes >= 1073741824) return (bytes / 1073741824).toFixed(2) + ' GB';
    if (bytes >= 1048576) return (bytes / 1048576).toFixed(2) + ' MB';
    if (bytes >= 1024) return (bytes / 1024).toFixed(1) + ' KB';
    return bytes.toString() + ' B';
  }

  private refreshStorageSummary(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const cacheBytes: number = this.directorySize(context.cacheDir);
    const filesBytes: number = this.directorySize(context.filesDir);
    this.storageSummary = this.t('settings.cacheUsed') + this.formatBytes(cacheBytes) + ' · ' +
      this.t('settings.filesUsed') + this.formatBytes(filesBytes);
  }

  private clearDirectoryContents(path: string): void {
    try {
      fs.listFileSync(path).forEach((name: string) => {
        const child: string = path + '/' + name;
        try {
          const stat: fs.Stat = fs.statSync(child);
          if (stat.isDirectory()) {
            this.clearDirectoryContents(child);
            fs.rmdirSync(child);
          } else {
            fs.unlinkSync(child);
          }
        } catch (error) {
        }
      });
    } catch (error) {
    }
  }

  private clearAppCache(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.clearDirectoryContents(context.cacheDir);
    this.refreshStorageSummary();
    this.toast(this.t('settings.cacheCleared'));
  }

  private async shareApp(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await context.startAbility({
        action: 'ohos.want.action.sendData',
        type: 'text/plain',
        parameters: {
          'ohos.extra.param.key.content': 'OpenTabSsh HarmonyOS\nhttps://github.com/liyan-lucky/Tabssh_harmonyos'
        }
      });
    } catch (error) {
      this.toast(this.t('mine.shareUnavailable'));
    }
  }

  private showRegistrationInfo(): void {
    promptAction.showDialog({
      title: this.t('mine.recordInfo'),
      message: this.t('mine.recordInfoBody'),
      buttons: [{ text: this.t('common.close'), color: this.accentColor }]
    }).catch(() => {});
  }

  private setMonitorDetail(profileId: string, detail: string): void {
    const next: Record<string, string> = {};
    Object.keys(this.monitorDetails).forEach((key: string) => next[key] = this.monitorDetails[key]);
    next[profileId] = detail;
    this.monitorDetails = next;
    if (profileId === this.currentMonitorProfileId) {
      this.currentMonitorDetailText = detail;
      this.monitorLastUpdatedAt = Date.now();
      this.monitorViewRevision = this.monitorViewRevision + 1;
    }
  }

  private monitorDetail(profileId: string): string {
    if (profileId === this.currentMonitorProfileId) return this.currentMonitorDetailText;
    const detail: string | undefined = this.monitorDetails[profileId];
    return detail === undefined ? '' : detail;
  }

  private monitorMetric(profileId: string, index: number): string {
    const detail: string = this.monitorDetail(profileId);
    const values: string[] = detail.split('|');
    return values.length === 6 && index >= 0 && index < values.length ? values[index] : '--';
  }

  private monitoredProfiles(): ConnectionProfile[] {
    return this.profiles.filter((profile: ConnectionProfile) => this.monitoredProfileIds.indexOf(profile.id) >= 0);
  }

  private currentMonitorProfile(): ConnectionProfile | undefined {
    return this.profiles.find((profile: ConnectionProfile) => profile.id === this.currentMonitorProfileId);
  }

  private monitorProfilesByRecent(): ConnectionProfile[] {
    return this.profiles.slice().sort((left: ConnectionProfile, right: ConnectionProfile) => {
      return this.recentActivityAt(right) - this.recentActivityAt(left) ||
        right.connectionCount - left.connectionCount || left.name.localeCompare(right.name);
    });
  }

  private selectMonitorProfile(profileId: string): void {
    this.currentMonitorProfileId = profileId;
    const detail: string | undefined = this.monitorDetails[profileId];
    const history: string | undefined = this.monitorHistories[profileId];
    const status: string | undefined = this.monitorStatuses[profileId];
    this.currentMonitorDetailText = detail === undefined ? '' : detail;
    this.currentMonitorHistoryText = history === undefined ? '' : history;
    this.currentMonitorStatusText = status === undefined ? '' : status;
    this.currentMonitorWebUrl = this.monitorWebUrls[profileId] === undefined ? '' : this.monitorWebUrls[profileId];
    this.monitorViewRevision = this.monitorViewRevision + 1;
    this.showMonitorPicker = false;
    if (this.isMonitorConnected(profileId)) {
      setTimeout((): void => { this.checkSshMonitor(profileId); }, 0);
    }
  }

  private restoreCurrentMonitorView(): void {
    if (this.currentMonitorProfileId.length === 0) return;
    const profileId: string = this.currentMonitorProfileId;
    this.currentMonitorDetailText = this.monitorDetails[profileId] === undefined ? '' : this.monitorDetails[profileId];
    this.currentMonitorHistoryText = this.monitorHistories[profileId] === undefined ? '' : this.monitorHistories[profileId];
    this.currentMonitorStatusText = this.monitorStatuses[profileId] === undefined ? '' : this.monitorStatuses[profileId];
    this.currentMonitorWebUrl = this.monitorWebUrls[profileId] === undefined ? '' : this.monitorWebUrls[profileId];
    this.monitorViewRevision = this.monitorViewRevision + 1;
    if (this.isMonitorConnected(profileId)) {
      setTimeout((): void => { this.checkSshMonitor(profileId); }, 0);
    }
  }

  private monitorMenuButton(profile: ConnectionProfile): MonitorMenuButton {
    return {
      text: (profile.id === this.currentMonitorProfileId ? '[Current] ' : '') + profile.name +
        '  ' + profile.username + '@' + profile.host,
      color: profile.id === this.currentMonitorProfileId ? this.accentColor : this.textPrimary()
    };
  }

  private async showMonitorDeviceMenu(): Promise<void> {
    if (this.profiles.length === 0) {
      this.toast(this.t('monitor.empty'));
      return;
    }
    try {
      const buttons: [MonitorMenuButton, MonitorMenuButton?, MonitorMenuButton?, MonitorMenuButton?,
        MonitorMenuButton?, MonitorMenuButton?] = [this.monitorMenuButton(this.profiles[0])];
      if (this.profiles.length > 1) buttons[1] = this.monitorMenuButton(this.profiles[1]);
      if (this.profiles.length > 2) buttons[2] = this.monitorMenuButton(this.profiles[2]);
      if (this.profiles.length > 3) buttons[3] = this.monitorMenuButton(this.profiles[3]);
      if (this.profiles.length > 4) buttons[4] = this.monitorMenuButton(this.profiles[4]);
      if (this.profiles.length > 5) buttons[5] = this.monitorMenuButton(this.profiles[5]);
      const result = await this.getUIContext().getPromptAction().showActionMenu({
        title: this.t('monitor.savedDevices'),
        buttons: buttons
      });
      if (result.index >= 0 && result.index < this.profiles.length) {
        this.selectMonitorProfile(this.profiles[result.index].id);
      }
    } catch (error) {
    }
  }

  private startMonitorRefresh(): void {
    if (this.monitorRefreshTimer >= 0) return;
    this.monitorRefreshTimer = setInterval((): void => {
      if (this.activeTab !== 2) return;
      const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
      if (profile !== undefined && this.monitorSessionIds[profile.id] !== undefined &&
        this.monitorSessionIds[profile.id].length > 0) {
        this.checkSshMonitor(profile.id);
      }
    }, 1100);
  }

  private stopMonitorRefresh(): void {
    if (this.monitorRefreshTimer < 0) return;
    clearInterval(this.monitorRefreshTimer);
    this.monitorRefreshTimer = -1;
  }

  private isMonitorConnected(profileId: string): boolean {
    return this.monitorConnectedProfileIds.indexOf(profileId) >= 0;
  }

  private setMonitorConnected(profileId: string, connected: boolean): void {
    const exists: boolean = this.monitorConnectedProfileIds.indexOf(profileId) >= 0;
    if (connected && !exists) {
      this.monitorConnectedProfileIds = this.monitorConnectedProfileIds.concat([profileId]);
    } else if (!connected && exists) {
      this.monitorConnectedProfileIds = this.monitorConnectedProfileIds.filter((id: string) => id !== profileId);
    }
    if (profileId === this.currentMonitorProfileId) this.monitorViewRevision = this.monitorViewRevision + 1;
  }

  private async disconnectMonitor(profileId: string): Promise<void> {
    const sessionId: string | undefined = this.monitorSessionIds[profileId];
    if (sessionId === undefined || sessionId.length === 0) return;
    this.monitorSessionIds[profileId] = '';
    this.setMonitorConnected(profileId, false);
    this.setMonitorWebUrl(profileId, '');
    this.monitorWebDetectionAttemptedIds = this.monitorWebDetectionAttemptedIds.filter((id: string) => id !== profileId);
    this.setMonitorStatus(profileId, this.t('monitor.notChecked'));
    try {
      await NativeSshCore.disconnect(sessionId);
    } catch (error) {
    }
  }

  private setMonitorWebUrl(profileId: string, url: string): void {
    this.monitorWebUrls[profileId] = url;
    if (profileId === this.currentMonitorProfileId) this.currentMonitorWebUrl = url;
  }

  private monitorWebDetectionCommand(): string {
    return "webhost=$(ip -4 -o addr show br-lan 2>/dev/null | awk 'NR==1{split($4,a,\"/\");print a[1]}'); " +
      "if [ -z \"$webhost\" ]; then webhost=$(ip -4 route get 1.1.1.1 2>/dev/null | " +
      "awk 'NR==1{for(i=1;i<=NF;i++)if($i==\"src\"){print $(i+1);exit}}'); fi; echo WEBHOST=$webhost; " +
      "(ss -lntp 2>/dev/null || netstat -lntp 2>/dev/null || ss -lnt 2>/dev/null || netstat -lnt 2>/dev/null) " +
      "| awk 'NR>1{a=$4; n=split(a,v,\":\"); p=v[n]; if(p ~ /^[0-9]+$/) print p \" \" $0}'";
  }

  private buildMonitorWebUrl(profile: ConnectionProfile, raw: string): string {
    const lines: string[] = raw.split('\n').filter((line: string) => line.trim().length > 0);
    const preferred: number[] = [80, 443, 8080, 8443, 8000, 8888];
    let detectedPort: number = 0;
    for (let preferredIndex: number = 0; preferredIndex < preferred.length; preferredIndex++) {
      if (lines.some((line: string) => Number.parseInt(line.trim().split(/\s+/)[0]) === preferred[preferredIndex])) {
        detectedPort = preferred[preferredIndex];
        break;
      }
    }
    if (detectedPort === 0) {
      const webLine: string | undefined = lines.find((line: string) =>
        /uhttpd|nginx|lighttpd|apache|httpd|caddy|luci|web/i.test(line));
      if (webLine !== undefined) detectedPort = Number.parseInt(webLine.trim().split(/\s+/)[0]);
    }
    if (!Number.isFinite(detectedPort) || detectedPort < 1 || detectedPort > 65535) return '';
    const hostLine: string | undefined = lines.find((line: string) => line.startsWith('WEBHOST='));
    const detectedHost: string = hostLine === undefined ? '' : hostLine.substring(8).trim();
    const targetHost: string = /^([0-9]{1,3}\.){3}[0-9]{1,3}$/.test(detectedHost) ? detectedHost : profile.host;
    const host: string = targetHost.indexOf(':') >= 0 && !targetHost.startsWith('[') ? '[' + targetHost + ']' : targetHost;
    const secure: boolean = detectedPort === 443 || detectedPort === 8443;
    const defaultPort: boolean = detectedPort === 80 || detectedPort === 443;
    return (secure ? 'https://' : 'http://') + host + (defaultPort ? '' : ':' + detectedPort.toString()) + '/';
  }

  private async detectMonitorWebUrl(profile: ConnectionProfile, sessionId: string): Promise<void> {
    if (this.monitorWebDetectionAttemptedIds.indexOf(profile.id) >= 0) return;
    this.monitorWebDetectionAttemptedIds = this.monitorWebDetectionAttemptedIds.concat([profile.id]);
    try {
      const result: NativeJsonResult = await NativeSshCore.execCommand(sessionId, this.monitorWebDetectionCommand());
      this.setMonitorWebUrl(profile.id, result.ok ? this.buildMonitorWebUrl(profile, result.data) : '');
    } catch (error) {
      this.setMonitorWebUrl(profile.id, '');
    }
  }

  private openMonitorWebPage(): void {
    const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
    if (profile === undefined || this.currentMonitorWebUrl.length === 0) return;
    router.pushUrl({ url: 'pages/MonitorWebPage',
      params: { url: this.currentMonitorWebUrl, title: profile.name } });
  }

  private toggleMonitorConnection(profileId: string): void {
    if (this.isMonitorConnected(profileId)) {
      this.disconnectMonitor(profileId);
    } else {
      this.checkSshMonitor(profileId);
    }
  }

  private addMonitorProfile(profileId: string): void {
    if (this.monitoredProfileIds.indexOf(profileId) < 0) {
      this.monitoredProfileIds = this.monitoredProfileIds.concat([profileId]);
    }
    this.selectMonitorProfile(profileId);
  }

  private removeMonitorProfile(profileId: string): void {
    this.monitoredProfileIds = this.monitoredProfileIds.filter((id: string) => id !== profileId);
  }

  private appendMonitorHistory(profileId: string, detail: string): void {
    if (detail.split('|').length !== 6) return;
    const existing: string | undefined = this.monitorHistories[profileId];
    let samples: string[] = existing === undefined || existing.length === 0 ? [] : existing.split(';');
    samples.push(detail);
    if (samples.length > 20) samples = samples.slice(samples.length - 20);
    const next: Record<string, string> = {};
    Object.keys(this.monitorHistories).forEach((key: string) => next[key] = this.monitorHistories[key]);
    next[profileId] = samples.join(';');
    this.monitorHistories = next;
    if (profileId === this.currentMonitorProfileId) {
      this.currentMonitorHistoryText = next[profileId];
      this.monitorLastUpdatedAt = Date.now();
      this.monitorViewRevision = this.monitorViewRevision + 1;
    }
  }

  private monitorSeries(profileId: string, index: number): number[] {
    const raw: string | undefined = profileId === this.currentMonitorProfileId ?
      this.currentMonitorHistoryText : this.monitorHistories[profileId];
    if (raw === undefined || raw.length === 0) return [];
    return raw.split(';').map((sample: string) => {
      const values: string[] = sample.split('|');
      return values.length > index ? Number.parseFloat(values[index]) : 0;
    });
  }

  private monitorChartPoints(profileId: string, index: number, percentScale: boolean): number[][] {
    const values: number[] = this.monitorSeries(profileId, index);
    if (values.length === 0) return [];
    let maximum: number = percentScale ? this.monitorPercentScale(profileId) : 1;
    if (!percentScale) values.forEach((value: number) => maximum = Math.max(maximum, value));
    const plotWidth: number = percentScale ? 254 : 234;
    const pointInset: number = 6;
    const step: number = values.length > 1 ? (plotWidth - pointInset * 2) / (values.length - 1) : 0;
    return values.map((value: number, sampleIndex: number) =>
      [pointInset + sampleIndex * step, 112 - Math.min(108, value * 108 / maximum)]);
  }

  private monitorPercentScale(profileId: string): number {
    const values: number[] = this.monitorSeries(profileId, 0)
      .concat(this.monitorSeries(profileId, 1)).concat(this.monitorSeries(profileId, 2));
    let observed: number = 0;
    values.forEach((value: number) => {
      if (Number.isFinite(value)) observed = Math.max(observed, Math.min(100, Math.max(0, value)));
    });
    const padded: number = observed + Math.max(2, observed * 0.12);
    return Math.min(100, Math.max(10, Math.ceil(padded / 10) * 10));
  }

  private monitorPercentScaleLabel(profileId: string, ratio: number): string {
    return Math.round(this.monitorPercentScale(profileId) * ratio).toString() + '%';
  }

  private monitorNetworkScale(profileId: string, ratio: number): string {
    const values: number[] = this.monitorSeries(profileId, 3).concat(this.monitorSeries(profileId, 4));
    let maximum: number = 0;
    values.forEach((value: number) => maximum = Math.max(maximum, value));
    if (maximum <= 0) return ratio <= 0 ? '0' : '--';
    const current: string = this.monitorMetric(profileId, 3);
    const unit: string = current.replace(/[0-9.\-\s]/g, '');
    const scaled: number = maximum * ratio;
    return (scaled < 10 ? scaled.toFixed(1) : scaled.toFixed(0)) + (unit.length > 0 ? ' ' + unit : '');
  }

  private monitorCommand(): string {
    return "iface=$(ip route show default 2>/dev/null | awk 'NR==1{for(i=1;i<=NF;i++)if($i==\"dev\"){print $(i+1);exit}}'); " +
      "if [ -z \"$iface\" ] || [ ! -r \"/sys/class/net/$iface/statistics/rx_bytes\" ]; then " +
      "iface=$(ls /sys/class/net 2>/dev/null | awk '$1!=\"lo\"{print;exit}'); fi; " +
      "c1=$(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8}' /proc/stat); " +
      "z1=$(awk '/^cpu /{print $5+$6}' /proc/stat); " +
      "r1=$(cat \"/sys/class/net/$iface/statistics/rx_bytes\" 2>/dev/null); " +
      "x1=$(cat \"/sys/class/net/$iface/statistics/tx_bytes\" 2>/dev/null); sleep 1; " +
      "c2=$(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8}' /proc/stat); " +
      "z2=$(awk '/^cpu /{print $5+$6}' /proc/stat); " +
      "cpu=$(awk -v c1=$c1 -v c2=$c2 -v z1=$z1 -v z2=$z2 'BEGIN{d=c2-c1;if(d>0)printf \"%.1f\",100*(d-(z2-z1))/d;else print 0}'); " +
      "mem=$(awk '/MemTotal:/{t=$2}/MemAvailable:/{a=$2}/MemFree:/{f=$2}/Buffers:/{b=$2}/^Cached:/{c=$2}END{if(a==0)a=f+b+c;if(t>0)printf \"%.1f\",100*(t-a)/t;else print 0}' /proc/meminfo); " +
      "disk=$(df -P / | awk 'NR==2{gsub(/%/,\"\",$5);print $5}'); " +
      "r2=$(cat \"/sys/class/net/$iface/statistics/rx_bytes\" 2>/dev/null); " +
      "x2=$(cat \"/sys/class/net/$iface/statistics/tx_bytes\" 2>/dev/null); " +
      "up=$(awk '{printf \"%.0f\",$1}' /proc/uptime); " +
      "echo CPU=$cpu; echo MEM=$mem; echo DISK=$disk; " +
      "echo RX=$((${r2:-0}-${r1:-0})); echo TX=$((${x2:-0}-${x1:-0})); echo UPTIME=$up";
  }

  private formatMonitorMetrics(raw: string): string {
    const values: Record<string, string> = {};
    raw.split('\n').forEach((line: string) => {
      const separator: number = line.indexOf('=');
      if (separator > 0) values[line.substring(0, separator).trim()] = line.substring(separator + 1).trim();
    });
    if (values['CPU'] === undefined) return this.t('monitor.metricsUnavailable');
    const rx: number = Number(values['RX']);
    const tx: number = Number(values['TX']);
    const uptime: number = Number(values['UPTIME']);
    return values['CPU'] + '%|' + values['MEM'] + '%|' + values['DISK'] + '%|' +
      this.formatNetworkRate(rx) + '|' + this.formatNetworkRate(tx) + '|' + this.formatUptime(uptime);
  }

  private formatNetworkRate(bytes: number): string {
    if (!Number.isFinite(bytes) || bytes < 0) return '--';
    if (bytes >= 1048576) return (bytes / 1048576).toFixed(1) + ' MB/s';
    return (bytes / 1024).toFixed(1) + ' KB/s';
  }

  private formatUptime(seconds: number): string {
    if (!Number.isFinite(seconds) || seconds < 0) return '--';
    const days: number = Math.floor(seconds / 86400);
    const hours: number = Math.floor((seconds % 86400) / 3600);
    return days > 0 ? days.toString() + this.t('monitor.days') + hours.toString() + this.t('monitor.hours') :
      hours.toString() + this.t('monitor.hours');
  }

  private monitorStatus(profile: ConnectionProfile): string {
    if (profile.id === this.currentMonitorProfileId && this.currentMonitorStatusText.length > 0) {
      return this.currentMonitorStatusText;
    }
    const status: string | undefined = this.monitorStatuses[profile.id];
    if (status !== undefined && status.length > 0) return status;
    return this.t('monitor.notChecked');
  }

  private isMonitoring(profileId: string): boolean {
    return this.monitoringProfileIds.indexOf(profileId) >= 0;
  }

  private setMonitorStatus(profileId: string, status: string): void {
    const next: Record<string, string> = {};
    Object.keys(this.monitorStatuses).forEach((key: string) => next[key] = this.monitorStatuses[key]);
    next[profileId] = status;
    this.monitorStatuses = next;
    if (profileId === this.currentMonitorProfileId) {
      this.currentMonitorStatusText = status;
      this.monitorViewRevision = this.monitorViewRevision + 1;
    }
  }

  private async checkSshMonitor(profileId: string): Promise<void> {
    if (this.isMonitoring(profileId)) return;
    const profile: ConnectionProfile | undefined = ProfileRepository.getWithCredentials(profileId);
    if (profile === undefined) return;
    this.monitoringProfileIds = this.monitoringProfileIds.concat([profileId]);
    const existingSessionId: string | undefined = this.monitorSessionIds[profileId];
    const hasExistingSession: boolean = existingSessionId !== undefined && existingSessionId.length > 0;
    const sessionId: string = hasExistingSession ? existingSessionId as string : NativeSshCore.createSession(profile);
    let keepSession: boolean = hasExistingSession;
    if (!hasExistingSession) this.setMonitorStatus(profileId, this.t('monitor.checking'));
    try {
      if (!hasExistingSession) {
        const result: NativeJsonResult = await NativeSshCore.connect(sessionId);
        if (!result.ok) {
          if (result.code === 1001 || result.code === 1002) {
            this.setMonitorStatus(profileId, this.t('monitor.hostKeyRequired'));
          } else if (result.code === 1003) {
            this.setMonitorStatus(profileId, this.t('monitor.authFailed'));
          } else {
            this.setMonitorStatus(profileId, result.message);
          }
          return;
        }
        this.monitorSessionIds[profileId] = sessionId;
        this.setMonitorConnected(profileId, true);
        keepSession = true;
      }
      this.setMonitorStatus(profileId, this.t('monitor.sshOnline'));
      await this.detectMonitorWebUrl(profile, sessionId);
      const metrics: NativeJsonResult = await NativeSshCore.execCommand(sessionId, this.monitorCommand());
      const detail: string = metrics.ok ? this.formatMonitorMetrics(metrics.data) : this.t('monitor.metricsUnavailable');
      this.setMonitorDetail(profileId, detail);
      if (metrics.ok) this.appendMonitorHistory(profileId, detail);
    } catch (error) {
      this.setMonitorStatus(profileId, this.t('monitor.checkFailed'));
      this.setMonitorDetail(profileId, '');
      this.monitorSessionIds[profileId] = '';
      this.setMonitorConnected(profileId, false);
      this.setMonitorWebUrl(profileId, '');
      keepSession = false;
    } finally {
      if (!keepSession) {
        try {
          await NativeSshCore.disconnect(sessionId);
        } catch (error) {
        }
      }
      this.monitoringProfileIds = this.monitoringProfileIds.filter((id: string) => id !== profileId);
    }
  }

  private setDebugKeepScreenOn(enabled: boolean): void {
    this.debugKeepScreenOn = enabled;
    AppSettingsRepository.setDebugKeepScreenOn(enabled);
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    window.getLastWindow(context).then((mainWindow: window.Window) => {
      mainWindow.setWindowKeepScreenOn(enabled).catch(() => {});
    }).catch(() => {});
  }

  private actions: WorkbenchAction[] = [
    { titleKey: 'workbench.history', icon: $rawfile('iconoir_clock.svg'), type: 'history' },
    { titleKey: 'workbench.groups', icon: $rawfile('iconoir_group.svg'), type: 'groups' },
    { titleKey: 'workbench.importExport', icon: $rawfile('iconoir_data_transfer_both.svg'), type: 'transfer' },
    { titleKey: 'workbench.keys', icon: $rawfile('iconoir_key.svg'), type: 'keys' },
    { titleKey: 'workbench.redis', icon: $rawfile('iconoir_database.svg'), type: 'redis' },
    { titleKey: 'workbench.sftp', icon: $rawfile('settings_router.svg'), type: 'sftp' },
    { titleKey: 'workbench.files', icon: $rawfile('settings_folder.svg'), type: 'files' },
    { titleKey: 'workbench.lan', icon: $rawfile('settings_network.svg'), type: 'lan' },
    { titleKey: 'workbench.audit', icon: $rawfile('iconoir_clipboard_check.svg'), type: 'logs' },
    { titleKey: 'workbench.notes', icon: $rawfile('iconoir_edit_pencil.svg'), type: 'notes' }
  ];

  private tabs: BottomTabItem[] = [
    { titleKey: 'tab.workbench', icon: $rawfile('iconoir_dashboard_dots.svg') },
    { titleKey: 'tab.connections', icon: $rawfile('iconoir_log_in.svg') },
    { titleKey: 'tab.monitor', icon: $rawfile('iconoir_activity.svg') },
    { titleKey: 'tab.mine', icon: $rawfile('iconoir_settings.svg') }
  ];

  private readonly iconColorOptions: string[] = [ICON_COLORFUL, '#1976C9', '#0F9D8A', '#7C5CE5', '#2E9B58', '#E18428', '#D84E78', '#667085'];
  private settingsChoicePickerItems: MenuElement[] = [];

  private sortChips: SortChipItem[] = [
    { titleKey: 'connections.defaultSort', mode: SORT_MANUAL },
    { titleKey: 'connections.nameSort', mode: SORT_NAME_ASC },
    { titleKey: 'connections.hostSort', mode: SORT_HOST_ASC },
    { titleKey: 'connections.recentSort', mode: SORT_LAST_CONNECTED_DESC },
    { titleKey: 'connections.countSort', mode: SORT_CONNECTION_COUNT_DESC },
    { titleKey: 'connections.favoriteSort', mode: SORT_FAVORITE_FIRST }
  ];

  aboutToAppear(): void {
    this.reload();
    this.nativeVersion = NativeSshCore.version();
    this.refreshStorageSummary();
    this.startMonitorRefresh();
  }

  onPageShow(): void {
    this.reload();
    this.startMonitorRefresh();
  }

  aboutToDisappear(): void {
    this.stopMonitorRefresh();
  }

  onProfileRefreshTokenChanged(): void {
    this.reload();
  }

  reload(): void {
    const groups: ConnectionGroup[] = ProfileRepository.listGroups();
    const allProfiles: ConnectionProfile[] = ProfileRepository.list();
    this.groups = groups;
    this.profileCount = allProfiles.length;
    this.recentProfiles = allProfiles
      .filter((profile: ConnectionProfile) => this.recentActivityAt(profile) > 0)
      .sort((left: ConnectionProfile, right: ConnectionProfile) => {
        return this.recentActivityAt(right) - this.recentActivityAt(left) ||
          right.connectionCount - left.connectionCount ||
          left.name.localeCompare(right.name);
      })
      .slice(0, 10);
    if (this.selectedGroupId.length > 0 &&
      groups.findIndex((item: ConnectionGroup) => item.id === this.selectedGroupId) < 0) {
      this.selectedGroupId = '';
    }
    const filter: ProfileFilter = createDefaultProfileFilter();
    filter.keyword = this.searchKeyword;
    filter.groupId = this.selectedGroupId;
    filter.favoriteOnly = this.favoriteOnly;
    filter.sortMode = this.sortMode;
    this.profiles = ProfileRepository.listFiltered(filter);
    if (this.profiles.length === 0) {
      this.currentMonitorProfileId = '';
      this.currentMonitorDetailText = '';
      this.currentMonitorHistoryText = '';
      this.currentMonitorStatusText = '';
    } else if (this.profiles.findIndex((profile: ConnectionProfile) =>
      profile.id === this.currentMonitorProfileId) < 0) {
      const recentProfiles: ConnectionProfile[] = this.monitorProfilesByRecent();
      this.selectMonitorProfile(recentProfiles[0].id);
    }
    this.pruneBulkSelection();
  }

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private refreshSettingsView(): void {
    setTimeout((): void => { this.settingsRevision = this.settingsRevision + 1; }, 0);
  }

  private textPrimary(): string {
    return AppTheme.textPrimary(this.themeMode);
  }

  private textSecond(): string {
    return AppTheme.textSecond(this.themeMode);
  }

  private textMuted(): string {
    return AppTheme.textMuted(this.themeMode);
  }

  private pageBg(): string {
    return AppTheme.pageBg(this.themeMode);
  }

  private cardBg(): string {
    return AppTheme.cardBg(this.themeMode);
  }

  private elevatedBg(): string {
    return AppTheme.elevatedBg(this.themeMode);
  }

  private lineColor(): string {
    return AppTheme.line(this.themeMode);
  }

  private chipBg(): string {
    return AppTheme.chipBg(this.themeMode);
  }

  private iconSoftBg(): string {
    return AppTheme.iconSoftBg(this.themeMode);
  }

  private controlBg(): string {
    return AppTheme.controlBg(this.themeMode);
  }

  private controlText(): string {
    return AppTheme.controlText(this.themeMode);
  }

  private highlightBg(): string {
    return AppTheme.isDark(this.themeMode) ? '#1D3B5F' : '#EAF3FF';
  }

  private favoriteBg(): string {
    return AppTheme.isDark(this.themeMode) ? '#3A2A14' : '#FFF7ED';
  }

  private bottomNavBg(): string {
    return AppTheme.bottomNavBg(this.themeMode);
  }

  private bottomNavBorder(): string {
    return AppTheme.bottomNavBorder(this.themeMode);
  }

  private bottomNavInactive(): string {
    return AppTheme.bottomNavInactive(this.themeMode);
  }

  private bottomNavShadow(): string {
    return AppTheme.bottomNavShadow(this.themeMode);
  }

  private bottomNavBottomInset(): number {
    return this.avoidNavigationBarHeight + 16;
  }

  private contentBottomInset(): number {
    return this.avoidNavigationBarHeight + 96;
  }

  private headerOverlayHeight(): number {
    return this.headerStatusInset() + 50;
  }

  private contentTopInset(): number {
    // 内容紧跟在 50vp Logo 区域下方；各页面首项自身还有 10-16vp 的上边距。
    // 旧的固定 80vp 会在常规手机上额外留下约 24vp 空白，看起来像垂直居中。
    return Math.max(52, this.headerOverlayHeight() - 18);
  }

  private headerStatusInset(): number {
    return Math.max(24, this.avoidStatusBarHeight - 18);
  }

  private openToolboxPage(): void {
    router.pushUrl({ url: 'pages/ToolboxPage' });
  }

  private openSavedHostsPage(): void {
    router.pushUrl({ url: 'pages/SavedHostsPage' });
  }

  private toast(message: string): void {
    promptAction.showToast({ message: message, duration: 1800 });
  }

  private setThemeMode(mode: string): void {
    this.themeMode = mode;
    AppSettingsRepository.setThemeMode(mode);
    this.refreshSettingsView();
    this.toast(this.t('settings.themeToast'));
  }

  private setLanguage(language: string): void {
    this.language = language;
    AppSettingsRepository.setLanguage(language);
    this.refreshSettingsView();
    this.toast(I18n.t(language, 'settings.languageToast'));
  }

  private languageSummaryText(): string {
    if (this.language === LANG_SYSTEM) return this.t('common.system');
    const effectiveLanguage: string = AppSettingsRepository.effectiveLanguage(this.language);
    const effectiveName: string = I18n.t(effectiveLanguage,
      effectiveLanguage === LANG_EN ? 'common.english' : 'common.chinese');
    if (this.language === LANG_SYSTEM) {
      return this.t('settings.languageSystemSub') + effectiveName;
    }
    return effectiveName;
  }

  private toggleFavorite(profile: ConnectionProfile): void {
    const updated: ConnectionProfile = JSON.parse(JSON.stringify(profile)) as ConnectionProfile;
    updated.favorite = !updated.favorite;
    ProfileRepository.save(updated);
    this.reload();
  }

  private pruneBulkSelection(): void {
    const nextSelected: string[] = [];
    this.selectedProfileIds.forEach((id: string) => {
      if (this.profiles.findIndex((item: ConnectionProfile) => item.id === id) >= 0) {
        nextSelected.push(id);
      }
    });
    this.selectedProfileIds = nextSelected;
  }

  private selectedCount(): number {
    return this.selectedProfileIds.length;
  }

  private isProfileSelected(profileId: string): boolean {
    return this.selectedProfileIds.indexOf(profileId) >= 0;
  }

  private toggleBulkMode(): void {
    this.bulkMode = !this.bulkMode;
    this.selectedProfileIds = [];
  }

  private toggleProfileSelected(profile: ConnectionProfile): void {
    const nextSelected: string[] = [];
    let found: boolean = false;
    this.selectedProfileIds.forEach((id: string) => {
      if (id === profile.id) {
        found = true;
      } else {
        nextSelected.push(id);
      }
    });
    if (!found) {
      nextSelected.push(profile.id);
    }
    this.selectedProfileIds = nextSelected;
  }

  private selectAllVisible(): void {
    this.selectedProfileIds = this.profiles.map((item: ConnectionProfile) => item.id);
  }

  private clearBulkSelection(): void {
    this.selectedProfileIds = [];
  }

  private applyBulkFavorite(favorite: boolean): void {
    if (this.selectedProfileIds.length === 0) {
      this.toast(this.t('connections.selectHostFirst'));
      return;
    }
    const count: number = this.selectedProfileIds.length;
    this.profiles.forEach((item: ConnectionProfile) => {
      if (this.isProfileSelected(item.id)) {
        const updated: ConnectionProfile = JSON.parse(JSON.stringify(item)) as ConnectionProfile;
        updated.favorite = favorite;
        ProfileRepository.save(updated);
      }
    });
    ProfileRepository.recordAuditLog(AUDIT_BULK_ACTION, 'success', '', this.t('connections.bulkActionLabel'),
      (favorite ? this.t('connections.bulkFavoriteLog') : this.t('connections.bulkUnfavoriteLog')) +
      count.toString() + this.t('connections.hostCountSuffix'));
    this.toast(favorite ? this.t('connections.bulkFavoriteDone') : this.t('connections.bulkUnfavoriteDone'));
    this.reload();
  }

  private applyBulkGroup(groupId: string): void {
    if (this.selectedProfileIds.length === 0) {
      this.toast(this.t('connections.selectHostFirst'));
      return;
    }
    const count: number = this.selectedProfileIds.length;
    this.profiles.forEach((item: ConnectionProfile) => {
      if (this.isProfileSelected(item.id)) {
        const updated: ConnectionProfile = JSON.parse(JSON.stringify(item)) as ConnectionProfile;
        updated.groupId = groupId;
        ProfileRepository.save(updated);
      }
    });
    ProfileRepository.recordAuditLog(AUDIT_BULK_ACTION, 'success', '', this.t('connections.bulkActionLabel'),
      this.t('connections.bulkMoveLog') + count.toString() + this.t('connections.hostCountSuffix'));
    this.toast(this.t('connections.bulkMoveDone'));
    this.reload();
  }

  private removeSelectedProfiles(): void {
    if (this.selectedProfileIds.length === 0) {
      this.toast(this.t('connections.selectHostFirst'));
      return;
    }
    const count: number = this.selectedProfileIds.length;
    this.selectedProfileIds.forEach((id: string) => ProfileRepository.remove(id));
    ProfileRepository.recordAuditLog(AUDIT_BULK_ACTION, 'success', '', this.t('connections.bulkActionLabel'),
      this.t('connections.bulkDeleteLog') + count.toString() + this.t('connections.hostCountSuffix'));
    this.toast(this.t('connections.bulkDeleteDone'));
    this.selectedProfileIds = [];
    this.bulkMode = false;
    this.reload();
  }

  private matchStart(value: string): number {
    const keyword: string = this.searchKeyword.trim().toLowerCase();
    if (keyword.length === 0) {
      return -1;
    }
    return value.toLowerCase().indexOf(keyword);
  }

  private matchBefore(value: string): string {
    const start: number = this.matchStart(value);
    return start >= 0 ? value.substring(0, start) : value;
  }

  private matchText(value: string): string {
    const start: number = this.matchStart(value);
    const keyword: string = this.searchKeyword.trim();
    return start >= 0 ? value.substring(start, start + keyword.length) : '';
  }

  private matchAfter(value: string): string {
    const start: number = this.matchStart(value);
    const keyword: string = this.searchKeyword.trim();
    return start >= 0 ? value.substring(start + keyword.length) : '';
  }

  private matchedField(profile: ConnectionProfile): string {
    if (this.searchKeyword.trim().length === 0) {
      return '';
    }
    if (this.matchStart(profile.name) >= 0) {
      return this.t('connections.matchedName');
    }
    if (this.matchStart(profile.host) >= 0) {
      return this.t('connections.matchedHost');
    }
    if (this.matchStart(profile.username) >= 0) {
      return this.t('connections.matchedUser');
    }
    if (this.matchStart(profile.remarks) >= 0) {
      return this.t('connections.matchedRemark');
    }
    return '';
  }

  private openGroupPage(): void {
    router.pushUrl({ url: 'pages/ConnectionGroupPage' });
  }

  private formatConnectionMeta(profile: ConnectionProfile): string {
    if (profile.connectionCount > 0 && profile.lastConnectedAt > 0) {
      return this.t('workbench.connectedCount') + profile.connectionCount.toString() +
        this.t('workbench.connectedTimes');
    }
    if (profile.lastErrorMessage.length > 0) {
      return this.t('workbench.lastFailure') + profile.lastErrorMessage;
    }
    return this.t('workbench.neverConnected');
  }

  private recentActivityAt(profile: ConnectionProfile): number {
    if (profile.lastConnectedAt > 0) {
      return profile.lastConnectedAt;
    }
    if (profile.lastErrorMessage.length > 0) {
      return profile.modifiedAt;
    }
    return 0;
  }

  private formatHistoryTime(profile: ConnectionProfile): string {
    const timestamp: number = this.recentActivityAt(profile);
    if (timestamp <= 0) {
      return this.t('history.noSuccess');
    }
    const date: Date = new Date(timestamp);
    return date.getFullYear().toString() + '-' + this.pad(date.getMonth() + 1) + '-' + this.pad(date.getDate()) +
      ' ' + this.pad(date.getHours()) + ':' + this.pad(date.getMinutes());
  }

  private pad(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  private handleAction(item: WorkbenchAction): void {
    if (item.type === 'sftp') {
      router.pushUrl({ url: 'pages/SftpPage' });
      return;
    }
    if (item.type === 'savedHosts') {
      this.openSavedHostsPage();
      return;
    }
    if (item.type === 'groups') {
      this.openGroupPage();
      return;
    }
    if (item.type === 'history') {
      router.pushUrl({ url: 'pages/ConnectionHistoryPage' });
      return;
    }
    if (item.type === 'transfer') {
      router.pushUrl({ url: 'pages/ConnectionImportExportPage' });
      return;
    }
    if (item.type === 'keys') {
      router.pushUrl({ url: 'pages/CredentialManagerPage' });
      return;
    }
    if (item.type === 'redis') {
      router.pushUrl({ url: 'pages/RedisClientPage' });
      return;
    }
    if (item.type === 'files') {
      router.pushUrl({ url: 'pages/SftpPage' });
      return;
    }
    if (item.type === 'lan') {
      router.pushUrl({ url: 'pages/LanTransferPage' });
      return;
    }
    if (item.type === 'logs') {
      router.pushUrl({ url: 'pages/AuditLogPage' });
      return;
    }
    if (item.type === 'notes') {
      router.pushUrl({ url: 'pages/OpsNotesPage' });
      return;
    }
  }

  @Builder
  MonitorDevicePopup() {
    Column() {
      Row() {
        Text(this.t('monitor.savedDevices')).fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor(this.textPrimary()).layoutWeight(1)
        Text(this.profiles.length.toString()).fontSize(11).fontColor(this.textSecond())
      }.width('100%').height(40).padding({ left: 12, right: 12 })
      Divider().color(this.lineColor())
      Scroll() {
        Column() {
          ForEach(this.monitorProfilesByRecent(), (profile: ConnectionProfile, index: number) => {
            Column() {
              Row() {
                Circle().width(7).height(7)
                  .fill(profile.id === this.currentMonitorProfileId ? this.accentColor : this.textMuted())
                  .margin({ right: 9 })
                Column({ space: 2 }) {
                  Text(profile.name).fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(profile.username + '@' + profile.host + ':' + profile.port.toString())
                    .fontSize(10).fontColor(this.textSecond()).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                if (index === 0 && this.recentActivityAt(profile) > 0) {
                  Text(this.t('connections.recentHistory')).fontSize(9).fontColor(AppTheme.controlText(this.themeMode))
                }
              }
              .width('100%').height(52).padding({ left: 12, right: 12 })
              .onClick(() => this.selectMonitorProfile(profile.id))
              if (index < this.profiles.length - 1) {
                Divider().color(this.lineColor()).margin({ left: 28 })
              }
            }
          }, (profile: ConnectionProfile) => profile.id)
        }.width('100%')
      }
      .width('100%').height(Math.min(260, Math.max(52, this.profiles.length * 53)))
      .scrollBar(BarState.Auto)
    }
    .width(280)
    .backgroundColor(this.elevatedBg())
    .border({ width: 1, color: this.lineColor() })
    .borderRadius(14)
    .clip(true)
    .shadow({ radius: 12, color: AppTheme.shadow(this.themeMode), offsetY: 4 })
  }

  private iconColorLabel(mode: string): string {
    if (mode === ICON_COLORFUL) return this.t('settings.iconColorful');
    if (mode === '#1976C9') return this.t('settings.iconBlue');
    if (mode === '#0F9D8A') return this.t('settings.iconCyan');
    if (mode === '#7C5CE5') return this.t('settings.iconPurple');
    if (mode === '#2E9B58') return this.t('settings.iconGreen');
    if (mode === '#E18428') return this.t('settings.iconOrange');
    if (mode === '#D84E78') return this.t('settings.iconRose');
    return this.t('settings.iconGray');
  }

  private iconColorSelectedIndex(): number {
    const index: number = this.iconColorOptions.indexOf(this.iconColorMode);
    return index < 0 ? 0 : index;
  }

  private setIconColorMode(mode: string): void {
    this.iconColorMode = mode;
    AppSettingsRepository.setIconColorMode(mode);
    this.refreshSettingsView();
  }

  private iconFilter(color: string): drawing.ColorFilter {
    return createIconColorFilter(color, this.iconColorMode);
  }

  private inverseColor(color: string): string {
    const normalized: string = color.startsWith('#') ? color.substring(1) : color;
    const value: number = parseInt(normalized, 16);
    return '#' + (0xFFFFFF ^ value).toString(16).padStart(6, '0').toUpperCase();
  }

  private tabIconFilter(index: number): drawing.ColorFilter {
    const defaultColor: string = iconDefaultColor(index + 2);
    if (this.activeTab !== index) return this.iconFilter(defaultColor);
    const currentColor: string = this.iconColorMode === ICON_COLORFUL ? defaultColor : this.iconColorMode;
    const selectedColor: string = currentColor.toUpperCase() === this.accentColor.toUpperCase() ?
      this.inverseColor(this.accentColor) : this.accentColor;
    return createIconColorFilter(selectedColor, ICON_COLORFUL);
  }

  @Builder
  IconColorLegend(mode: string) {
    Row({ space: 2 }) {
      if (mode === ICON_COLORFUL) {
        ForEach(['#1976C9', '#0F9D8A', '#7C5CE5', '#D84E78'], (color: string) => {
          Circle().width(5).height(5).fill(color)
        })
      } else {
        Circle().width(12).height(12).fill(mode)
      }
    }.width(24).justifyContent(FlexAlign.Center)
  }

  @Builder
  IconColorPickerPopup() {
    Column() {
      ForEach(this.iconColorOptions, (mode: string) => {
        Row({ space: 8 }) {
          this.IconColorLegend(mode)
          Text(this.iconColorLabel(mode)).fontSize(14).fontColor(this.textPrimary()).layoutWeight(1)
          if (mode === this.iconColorMode) {
            Circle().width(6).height(6).fill(this.accentColor)
          }
        }
        .width('100%').height(40).padding({ left: 10, right: 10 })
        .backgroundColor(mode === this.iconColorMode ? this.iconSoftBg() : Color.Transparent)
        .borderRadius(9)
        .onClick(() => {
          this.setIconColorMode(mode);
          this.showIconColorPicker = false;
        })
      })
    }.width(178).padding(6).backgroundColor(this.elevatedBg()).borderRadius(12)
      .border({ width: 1, color: this.lineColor() })
  }

  @Builder
  Header() {
    if (this.activeTab === 2) {
      Row() {
        Column({ space: 0 }) {
          Text(this.t('monitor.title'))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.textPrimary())
          Text(this.currentMonitorProfile() === undefined ? this.t('monitor.selectHint') :
            (this.currentMonitorProfile() as ConnectionProfile).name)
            .fontSize(11).fontColor(this.textSecond())
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Row({ space: 7 }) {
          Row() {
            Image($rawfile('sr_add.svg')).width(19).height(19)
              .colorFilter(this.iconFilter(iconDefaultColor(0)))
          }.width(34).height(34).justifyContent(FlexAlign.Center)
            .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
          Row() {
            Image($rawfile('sr_switch.svg')).width(19).height(19)
              .colorFilter(this.iconFilter(iconDefaultColor(1)))
          }.width(34).height(34).justifyContent(FlexAlign.Center)
            .onClick(() => this.showMonitorPicker = !this.showMonitorPicker).bindPopup(this.showMonitorPicker, {
              builder: this.MonitorDevicePopup.bind(this),
              placement: Placement.BottomRight,
              popupColor: Color.Transparent,
              enableArrow: true,
              autoCancel: true,
              onStateChange: (event) => this.showMonitorPicker = event.isVisible
            })
          Row() {
            Image($rawfile('settings_terminal.svg'))
              .width(19).height(19).colorFilter(this.iconFilter(iconDefaultColor(2)))
          }.width(34).height(34).justifyContent(FlexAlign.Center)
            .onClick(() => {
              const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
              if (profile !== undefined) router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } });
            })
          Row() {
            Image($rawfile('iconoir_open_in_browser.svg'))
              .width(19).height(19)
              .colorFilter(this.iconFilter(this.currentMonitorWebUrl.length > 0 ? iconDefaultColor(5) : this.textMuted()))
          }.width(34).height(34).justifyContent(FlexAlign.Center)
            .opacity(this.currentMonitorWebUrl.length > 0 ? 1 : 0.42)
            .enabled(this.currentMonitorWebUrl.length > 0)
            .onClick(() => this.openMonitorWebPage())
          Row() {
            Circle().width(11).height(11)
              .fill(this.currentMonitorProfile() !== undefined &&
                this.monitorStatus(this.currentMonitorProfile() as ConnectionProfile) === this.t('monitor.sshOnline') ?
                '#22C55E' : '#94A3B8')
          }.width(34).height(34).justifyContent(FlexAlign.Center)
          Row() {
            Image(this.currentMonitorProfile() !== undefined &&
              this.isMonitorConnected((this.currentMonitorProfile() as ConnectionProfile).id) ?
              $rawfile('iconoir_link_slash.svg') : $rawfile('iconoir_link.svg'))
              .width(19).height(19).colorFilter(this.iconFilter(iconDefaultColor(3)))
              .rotate({ angle: -45 })
          }.width(34).height(34).justifyContent(FlexAlign.Center)
            .onClick(() => {
              const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
              if (profile !== undefined) this.toggleMonitorConnection(profile.id);
            })
        }
      }
      .width('100%')
      .height(50)
      .padding({ left: 16, right: 16 })
    } else {
      Row() {
        Blank().layoutWeight(1)
        Row() {
          if (this.activeTab === 0) {
            Image($rawfile('settings_server.svg'))
              .width(21)
              .height(21)
              .colorFilter(this.iconFilter(this.textPrimary()))
              .margin({ right: 8 })
          }
          Text(this.t(this.tabs[this.activeTab].titleKey))
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.textPrimary())
        }
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .layoutWeight(2)

        Row() {
          if (this.activeTab === 0) {
            Image($rawfile('iconoir_toolbox.svg'))
              .width(22)
              .height(22)
              .colorFilter(this.iconFilter(this.textPrimary()))
              .onClick(() => this.openToolboxPage())
          } else if (this.activeTab === 1) {
            Image($rawfile('ft_new_folder.svg'))
              .width(26)
              .height(26)
              .colorFilter(this.iconFilter(iconDefaultColor(3)))
              .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
          }
        }
        .justifyContent(FlexAlign.End)
        .layoutWeight(1)
      }
      .width('100%')
      .height(50)
      .padding({ left: 22, right: 22, top: 0 })
    }
  }

  @Builder
  SectionLabel(title: string) {
    Text(title)
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.textSecond())
      .width('92%')
      .margin({ top: 14, bottom: 8 })
  }

  @Builder
  CompactOptionRow(icon: Resource, title: string, subtitle: string, color: string, action: () => void,
    showDivider: boolean = true, showArrow: boolean = true) {
    Column() {
      Row() {
        Row() {
          Image(icon)
            .width(21)
            .height(21)
            .colorFilter(this.iconFilter(color))
        }
        .width(OptionLayout.ICON_BOX_SIZE)
        .height(OptionLayout.ICON_BOX_SIZE)
        .justifyContent(FlexAlign.Center)
        .margin({ right: OptionLayout.ICON_GAP })

        Column({ space: 2 }) {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
            .maxLines(1)
          if (subtitle.length > 0) {
            Text(subtitle)
              .fontSize(12)
              .fontColor(this.textSecond())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (showArrow) {
          Image($rawfile('ft_up.svg'))
            .width(18)
            .height(18)
            .rotate({ angle: 90 })
            .colorFilter(this.iconFilter(this.textMuted()))
        }
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      .onClick(action)

      if (showDivider) {
        Divider().color(this.lineColor()).strokeWidth(1).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
    .width('100%')
  }

  @Builder
  SettingsIconBox(icon: Resource, color: string) {
    Row() {
      Image(icon)
        .width(21)
        .height(21)
        .colorFilter(this.iconFilter(color))
    }
    .width(36)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .margin({ right: 12 })
  }

  @Builder
  SettingsSegmentButton(title: string, selected: boolean, width: number, action: () => void) {
    Text(title)
      .fontSize(12)
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(selected ? this.controlText() : this.textSecond())
      .width(width)
      .height(32)
      .textAlign(TextAlign.Center)
      .backgroundColor(selected ? this.controlBg() : this.chipBg())
      .borderRadius(10)
      .onClick(action)
  }

  @Builder
  SettingsChoicePickerPopup() {
    Column() {
      ForEach(this.settingsChoicePickerItems, (item: MenuElement) => {
        Row() {
          Text(item.value).fontSize(14).fontColor(this.textPrimary()).layoutWeight(1)
          if (item.value === this.settingsChoicePickerValue) {
            Circle().width(6).height(6).fill(this.accentColor)
          }
        }
        .width('100%').height(40).padding({ left: 12, right: 12 })
        .backgroundColor(item.value === this.settingsChoicePickerValue ? this.iconSoftBg() : Color.Transparent)
        .borderRadius(9)
        .onClick(() => {
          item.action();
          this.showSettingsChoicePicker = false;
        })
      })
    }.width(178).padding(6).backgroundColor(this.elevatedBg()).borderRadius(12)
      .border({ width: 1, color: this.lineColor() })
  }

  private openSettingsChoicePicker(id: string, value: string, items: MenuElement[]): void {
    this.settingsChoicePickerId = id;
    this.settingsChoicePickerValue = value;
    this.settingsChoicePickerItems = items;
    this.showSettingsChoicePicker = true;
  }

  @Builder
  SettingsChoiceControl(id: string, value: string, items: MenuElement[]) {
    Row({ space: 5 }) {
      Text(value).fontSize(13).fontColor(this.textPrimary()).maxLines(1)
      Image($rawfile('ft_up.svg')).width(14).height(14).rotate({ angle: 180 })
        .colorFilter(this.iconFilter(this.textMuted()))
    }
    .height(34).padding({ left: 10, right: 8 }).backgroundColor(this.chipBg()).borderRadius(10)
    .onClick(() => this.openSettingsChoicePicker(id, value, items))
    .bindPopup(this.showSettingsChoicePicker && this.settingsChoicePickerId === id, {
      builder: this.SettingsChoicePickerPopup.bind(this), placement: Placement.BottomRight,
      popupColor: Color.Transparent, enableArrow: false,
      onStateChange: (event) => {
        if (!event.isVisible && this.settingsChoicePickerId === id) this.showSettingsChoicePicker = false;
      }
    })
  }

  @Builder
  SettingsLanguageRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox($rawfile('settings_language.svg'), '#1598E8')
        Column({ space: 1 }) {
          Text(this.t('settings.language'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(this.languageSummaryText())
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        this.SettingsChoiceControl('language', this.languageSummaryText(), this.settingsLanguageMenu())
      }
      .width('100%')
      .height(OptionLayout.SEGMENT_ROW_HEIGHT)
      .padding({ left: 14, right: 12 })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: 62 })
      }
    }
  }

  @Builder
  SettingsThemeRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox($rawfile('settings_palette.svg'), '#20B8E6')
        Column({ space: 1 }) {
          Text(this.t('settings.theme'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(this.themeModeLabel())
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        this.SettingsChoiceControl('app-theme', this.themeModeLabel(),
          this.settingsThemeMenu())
      }
      .width('100%')
      .height(OptionLayout.SEGMENT_ROW_HEIGHT)
      .padding({ left: 14, right: 12 })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: 62 })
      }
    }
  }

  @Builder
  AboutInfoRow(title: string, value: string) {
    Row() {
      Text(title).fontSize(13).fontColor(this.textSecond()).layoutWeight(1)
      Text(value).fontSize(13).fontColor(this.textPrimary()).maxLines(2).textAlign(TextAlign.End)
    }.width('100%')
  }

  @Builder
  SettingsIconColorRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox($rawfile('settings_palette.svg'), iconDefaultColor(4))
        Column({ space: 1 }) {
          Text(this.t('settings.iconColor'))
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(this.t('settings.iconColorSub'))
            .fontSize(12).fontColor(this.textSecond()).maxLines(1)
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)
        Row({ space: 5 }) {
          this.IconColorLegend(this.iconColorMode)
          Text(this.iconColorLabel(this.iconColorMode)).fontSize(13).fontColor(this.textPrimary())
          Image($rawfile('ft_up.svg')).width(14).height(14).rotate({ angle: 180 })
            .colorFilter(this.iconFilter(this.textMuted()))
        }.height(34).padding({ left: 8, right: 8 }).backgroundColor(this.chipBg()).borderRadius(10)
          .onClick(() => this.showIconColorPicker = !this.showIconColorPicker)
          .bindPopup(this.showIconColorPicker, {
            builder: this.IconColorPickerPopup.bind(this), placement: Placement.BottomRight,
            popupColor: Color.Transparent, enableArrow: false,
            onStateChange: (event) => this.showIconColorPicker = event.isVisible
          })
      }
      .width('100%').height(OptionLayout.SEGMENT_ROW_HEIGHT).padding({ left: 14, right: 12 })
      if (showDivider) Divider().color(this.lineColor()).margin({ left: 62 })
    }
  }

  @Builder
  SettingsStaticValueRow(icon: Resource, title: string, value: string, color: string,
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox(icon, color)
        Text(title)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.textPrimary())
          .layoutWeight(1)
        Text(value)
          .fontSize(13)
          .fontColor(this.textSecond())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  SettingsValueRow(icon: Resource, title: string, value: string, color: string, action: () => void,
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox(icon, color)
        Column({ space: 1 }) {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          if (value.length > 0) {
            Text(value)
              .fontSize(12)
              .fontColor(this.textSecond())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Image($rawfile('ft_up.svg'))
          .width(18)
          .height(18)
          .rotate({ angle: 90 })
          .colorFilter(this.iconFilter(this.textMuted()))
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      .onClick(action)
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  SettingsChoiceValueRow(icon: Resource, title: string, value: string, color: string, items: MenuElement[],
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox(icon, color)
        Column({ space: 1 }) {
          Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(value).fontSize(12).fontColor(this.textSecond())
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        this.SettingsChoiceControl(title, value, items)
      }.width('100%').height(OptionLayout.ROW_HEIGHT)
        .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      if (showDivider) Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
    }
  }

  @Builder
  SettingsToggleRow(icon: Resource, title: string, enabled: boolean, color: string,
    action: (value: boolean) => void, showDivider: boolean = true) {
    Column() {
      Row() {
        this.SettingsIconBox(icon, color)
        Column({ space: 1 }) {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(enabled ? this.t('common.enabled') : this.t('common.disabled'))
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: enabled })
          .selectedColor(AppTheme.switchOn(this.themeMode))
          .switchPointColor(Color.White)
          .onChange(action)
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.TOGGLE_RIGHT_PADDING })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  ActionRow(item: WorkbenchAction, index: number) {
    Column() {
      Row() {
        Row() {
          Image(item.icon)
            .width(22)
            .height(22)
            .colorFilter(this.iconFilter(iconDefaultColor(index)))
        }
        .width(40)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .margin({ left: 8, right: 10 })
        Text(this.t(item.titleKey))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.textPrimary())
          .layoutWeight(1)
        Image($rawfile('ft_up.svg'))
          .width(18)
          .height(18)
          .rotate({ angle: 90 })
          .colorFilter(this.iconFilter(this.textMuted()))
          .margin({ right: 2 })
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      .onClick(() => this.handleAction(item))

      if (index < this.actions.length - 1) {
        Divider().color(this.lineColor()).strokeWidth(1)
      }
    }
    .width('100%')
  }

  @Builder
  FilterChip(title: string, selected: boolean, action: () => void) {
    Text(title)
      .fontSize(12)
      .fontColor(selected ? this.controlText() : this.textSecond())
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .padding({ left: 11, right: 11, top: 6, bottom: 6 })
      .backgroundColor(selected ? this.controlBg() : this.chipBg())
      .borderRadius(12)
      .margin({ right: 8 })
      .onClick(action)
  }

  @Builder
  HighlightedText(value: string, fontSize: number, fontColor: string, weight: FontWeight = FontWeight.Regular,
    maxLines: number = 1) {
    Text() {
      if (this.matchStart(value) >= 0) {
        Span(this.matchBefore(value))
          .fontColor(fontColor)
        Span(this.matchText(value))
          .fontColor(AppTheme.controlText(this.themeMode))
          .fontWeight(FontWeight.Medium)
          .textBackgroundStyle({ color: this.highlightBg() })
        Span(this.matchAfter(value))
          .fontColor(fontColor)
      } else {
        Span(value)
          .fontColor(fontColor)
      }
    }
    .fontSize(fontSize)
    .fontWeight(weight)
    .maxLines(maxLines)
    .textOverflow({ overflow: TextOverflow.Ellipsis })
  }

  @Builder
  ConnectionFilterCard() {
    Column({ space: 10 }) {
      Row() {
        Image($rawfile('settings_tune.svg'))
          .width(18)
          .height(18)
          .colorFilter(this.iconFilter(this.textSecond()))
          .margin({ right: 8 })
        TextInput({ placeholder: this.t('connections.searchPlaceholder'), text: this.searchKeyword })
          .fontSize(14)
          .fontColor(this.textPrimary())
          .placeholderColor(this.textMuted())
          .backgroundColor(Color.Transparent)
          .layoutWeight(1)
          .height(38)
          .onChange((value: string) => {
            this.searchKeyword = value;
            this.reload();
          })
      }
      .width('100%')
      .height(42)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.elevatedBg())
      .borderRadius(14)

      Row() {
        this.FilterChip(this.t('common.all'), !this.favoriteOnly, () => {
          this.favoriteOnly = false;
          this.reload();
        })
        this.FilterChip(this.t('connections.onlyFavorites'), this.favoriteOnly, () => {
          this.favoriteOnly = true;
          this.reload();
        })
      }
      .width('100%')

      Flex({ wrap: FlexWrap.Wrap }) {
        this.FilterChip(this.t('connections.allGroups'), this.selectedGroupId.length === 0, () => {
          this.selectedGroupId = '';
          this.reload();
        })
        ForEach(this.groups, (group: ConnectionGroup) => {
          this.FilterChip(group.name, this.selectedGroupId === group.id, () => {
            this.selectedGroupId = group.id;
            this.reload();
          })
        }, (group: ConnectionGroup) => group.id)
        this.FilterChip(this.t('connections.manageGroups'), false, () => this.openGroupPage())
      }
      .width('100%')

      Row() {
        ForEach(this.sortChips, (item: SortChipItem) => {
          this.FilterChip(this.t(item.titleKey), this.sortMode === item.mode, () => {
            this.sortMode = item.mode;
            this.reload();
          })
        }, (item: SortChipItem) => item.mode)
      }
      .width('100%')
    }
    .width('92%')
    .padding(12)
    .backgroundColor(this.cardBg())
    .borderRadius(18)
    .shadow({ radius: 8, color: AppTheme.shadow(this.themeMode), offsetY: 2 })
  }

  @Builder
  BulkActionBar() {
    Column({ space: 10 }) {
      Row() {
        Column({ space: 2 }) {
          Text(this.bulkMode ? (this.t('connections.bulkSelected') + this.selectedCount().toString() + ' / ' +
            this.profiles.length.toString()) : this.t('connections.bulkManage'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(this.bulkMode ? this.t('connections.bulkHintActive') : this.t('connections.bulkHint'))
            .fontSize(11)
            .fontColor(this.textSecond())
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        this.FilterChip(this.bulkMode ? this.t('connections.exitBulk') : this.t('connections.bulk'), this.bulkMode,
          () => this.toggleBulkMode())
      }
      .width('100%')

      if (this.bulkMode) {
        Flex({ wrap: FlexWrap.Wrap }) {
          this.FilterChip(this.t('connections.selectAll'), this.selectedCount() === this.profiles.length && this.profiles.length > 0,
            () => this.selectAllVisible())
          this.FilterChip(this.t('connections.clearSelection'), this.selectedCount() === 0, () => this.clearBulkSelection())
          this.FilterChip(this.t('connections.markFavorite'), false, () => this.applyBulkFavorite(true))
          this.FilterChip(this.t('connections.cancelFavorite'), false, () => this.applyBulkFavorite(false))
          ForEach(this.groups, (group: ConnectionGroup) => {
            this.FilterChip(this.t('connections.moveToGroupPrefix') + group.name, false, () => this.applyBulkGroup(group.id))
          }, (group: ConnectionGroup) => group.id)
          this.FilterChip(this.t('connections.deleteSelected'), false, () => this.removeSelectedProfiles())
        }
        .width('100%')
      }
    }
    .width('92%')
    .padding(12)
    .backgroundColor(this.cardBg())
    .borderRadius(16)
    .shadow({ radius: 8, color: AppTheme.shadow(this.themeMode), offsetY: 2 })
    .margin({ top: 10 })
  }

  @Builder
  ProfileRow(profile: ConnectionProfile, index: number) {
    Column() {
      Row() {
        if (this.bulkMode) {
          Text(this.isProfileSelected(profile.id) ? this.t('connections.selected') : this.t('connections.unselected'))
            .fontSize(11)
            .fontColor(this.isProfileSelected(profile.id) ? AppTheme.controlText(this.themeMode) : this.textSecond())
            .fontWeight(FontWeight.Medium)
            .width(38)
            .height(28)
            .textAlign(TextAlign.Center)
            .backgroundColor(this.isProfileSelected(profile.id) ? AppTheme.controlBg(this.themeMode) : this.chipBg())
            .borderRadius(9)
            .margin({ right: 8 })
            .onClick(() => this.toggleProfileSelected(profile))
        }
        Row() {
          Image($rawfile('settings_server.svg'))
            .width(22)
            .height(22)
            .colorFilter(this.iconFilter(this.accentColor))
        }
        .width(38)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .margin({ right: 10 })

        Column({ space: 3 }) {
          Row() {
            Row() {
              this.HighlightedText(profile.name, 16, this.textPrimary(), FontWeight.Medium)
            }
            .layoutWeight(1)
            if (profile.favorite) {
              Text(this.t('common.favorite'))
                .fontSize(10)
                .fontColor(AppTheme.warningText(this.themeMode))
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .backgroundColor(this.favoriteBg())
                .borderRadius(8)
                .margin({ left: 6 })
            }
            if (this.matchedField(profile).length > 0) {
              Text(this.matchedField(profile))
                .fontSize(10)
                .fontColor(AppTheme.controlText(this.themeMode))
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .backgroundColor(this.iconSoftBg())
                .borderRadius(8)
                .margin({ left: 6 })
            }
          }
          .width('100%')
          this.HighlightedText(profile.username + '@' + profile.host + ':' + profile.port.toString(), 12, this.textSecond())
          Text(this.formatConnectionMeta(profile))
            .fontSize(11)
            .fontColor(this.textMuted())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 6 }) {
          if (!this.bulkMode) {
            Text(profile.favorite ? this.t('common.unfavorite') : this.t('common.favorite'))
              .fontSize(12)
              .fontColor(profile.favorite ? AppTheme.warningText(this.themeMode) : this.textSecond())
              .padding({ left: 9, right: 9, top: 5, bottom: 5 })
              .backgroundColor(profile.favorite ? this.favoriteBg() : this.chipBg())
              .borderRadius(9)
              .onClick(() => this.toggleFavorite(profile))
            Text(this.t('common.connect'))
              .fontSize(13)
              .fontColor(AppTheme.controlText(this.themeMode))
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(this.iconSoftBg())
              .borderRadius(10)
              .onClick(() => router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } }))
          } else {
            Text(this.isProfileSelected(profile.id) ? this.t('connections.cancelSelect') : this.t('connections.select'))
              .fontSize(12)
              .fontColor(AppTheme.controlText(this.themeMode))
              .padding({ left: 8, right: 8, top: 6, bottom: 6 })
              .backgroundColor(this.iconSoftBg())
              .borderRadius(10)
              .onClick(() => this.toggleProfileSelected(profile))
          }
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .height(76)
      .padding({ left: 12, right: 12 })

      if (index < this.profiles.length - 1) {
        Divider().color(this.lineColor()).margin({ left: this.bulkMode ? 108 : 62 })
      }
    }
    .width('100%')
  }

  @Builder
  WorkbenchHostOptions() {
    Column() {
      Row() {
        Row({ space: 12 }) {
          Row() {
            Image($rawfile('iconoir_cloud.svg'))
              .width(21)
              .height(21)
              .colorFilter(this.iconFilter(this.accentColor))
          }
          .width(36)
          .height(36)
          .justifyContent(FlexAlign.Center)

          Column({ space: 1 }) {
            Text(this.t('workbench.hostOptions'))
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.textPrimary())
            Text(this.profileCount.toString() + this.t('workbench.savedHostsCountSuffix'))
              .fontSize(12)
              .fontColor(this.textSecond())
          }
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .onClick(() => this.openSavedHostsPage())

        Text(this.t('common.add'))
          .fontSize(13)
          .fontColor(AppTheme.controlText(this.themeMode))
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor(this.iconSoftBg())
          .borderRadius(10)
          .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
    }
    .width('92%')
    .backgroundColor(this.cardBg())
    .borderRadius(18)
    .clip(true)
    .shadow({ radius: 8, color: AppTheme.shadow(this.themeMode), offsetY: 2 })
    .margin({ top: 14 })
  }

  @Builder
  WorkbenchPage() {
    Scroll() {
      Column() {
        Blank().height(this.contentTopInset())
        this.WorkbenchHostOptions()
        this.SectionLabel(this.t('workbench.actions'))
        Column() {
          ForEach(this.actions, (item: WorkbenchAction, index: number) => {
            this.ActionRow(item, index)
          }, (item: WorkbenchAction) => item.type)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)
        .margin({ bottom: 20 })
        Blank().height(this.contentBottomInset())
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  RecentHistoryRow(profile: ConnectionProfile, index: number) {
    Column() {
      Row() {
        Row() {
          Image($rawfile('settings_timer.svg'))
            .width(21)
            .height(21)
            .colorFilter(this.iconFilter(profile.lastErrorMessage.length > 0 ? '#DC2626' : iconDefaultColor(index + 1)))
        }
        .width(38)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .margin({ right: 10 })

        Column({ space: 3 }) {
          Text(profile.name)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(profile.username + '@' + profile.host + ':' + profile.port.toString())
            .fontSize(12)
            .fontColor(this.textSecond())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(profile.lastErrorMessage.length > 0 ? this.t('history.lastFailure') + profile.lastErrorMessage :
            this.formatHistoryTime(profile))
            .fontSize(11)
            .fontColor(profile.lastErrorMessage.length > 0 ? AppTheme.dangerText(this.themeMode) : this.textMuted())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(profile.connectionCount.toString() + this.t('common.times'))
          .fontSize(12)
          .fontColor(this.textSecond())
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .backgroundColor(this.chipBg())
          .borderRadius(9)
      }
      .width('100%')
      .height(76)
      .padding({ left: 12, right: 12 })
      .onClick(() => router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } }))

      if (index < this.recentProfiles.length - 1) {
        Divider().color(this.lineColor()).margin({ left: 60 })
      }
    }
    .width('100%')
  }

  @Builder
  ConnectionPage() {
    Scroll() {
      Column() {
        Blank().height(this.contentTopInset())

        Text(this.t('connections.methods'))
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.textPrimary())
          .width('92%')
          .margin({ top: 16 })
        Text(this.t('connections.methodsSubtitle'))
          .fontSize(13)
          .fontColor(this.textSecond())
          .width('92%')
          .margin({ top: 5, bottom: 10 })

        Column() {
          this.CompactOptionRow($rawfile('iconoir_link.svg'), this.t('connections.sshHost'),
            this.t('connections.sshHostSub'), iconDefaultColor(0),
            () => router.pushUrl({ url: 'pages/SshConnectPage' }))
          this.CompactOptionRow($rawfile('iconoir_server_connection.svg'), this.t('connections.savedHosts'),
            this.t('connections.savedHostsSub'), iconDefaultColor(1),
            () => this.openSavedHostsPage())
          this.CompactOptionRow($rawfile('iconoir_group.svg'), this.t('workbench.groups'),
            this.t('connections.groupsSub'), iconDefaultColor(2),
            () => this.openGroupPage())
          this.CompactOptionRow($rawfile('iconoir_download_data_window.svg'), this.t('settings.importExport'),
            this.t('connections.importExportSub'), iconDefaultColor(5),
            () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
          this.CompactOptionRow($rawfile('ft_folder.svg'), this.t('workbench.sftp'), this.t('connections.sftpSub'), iconDefaultColor(3),
            () => router.pushUrl({ url: 'pages/SftpPage' }))
          this.CompactOptionRow($rawfile('iconoir_network_reverse.svg'), this.t('connections.lan'),
            this.t('connections.lanSub'), iconDefaultColor(4),
            () => router.pushUrl({ url: 'pages/LanDiscoveryPage' }))
          this.CompactOptionRow($rawfile('iconoir_terminal_tag.svg'), this.t('connections.localTerminal'),
            this.t('connections.localTerminalSub'), iconDefaultColor(6),
            () => router.pushUrl({ url: 'pages/TerminalPage', params: { mode: 'local' } }))
          this.CompactOptionRow($rawfile('iconoir_network_right.svg'), this.t('connections.forward'),
            '', iconDefaultColor(7), () => router.pushUrl({ url: 'pages/PortForwardPage' }), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        Row() {
          Text(this.t('connections.recentHistory')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.textSecond()).layoutWeight(1)
          Text(this.t('connections.viewAllHistory')).fontSize(12).fontColor(AppTheme.infoText(this.themeMode))
            .onClick(() => router.pushUrl({ url: 'pages/ConnectionHistoryPage' }))
        }.width('92%').margin({ top: 14, bottom: 8 })
        if (this.recentProfiles.length === 0) {
          Row() {
            Text(this.t('connections.recentEmpty'))
              .fontSize(14)
              .fontColor(this.textSecond())
          }
          .width('92%')
          .height(62)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.cardBg())
          .borderRadius(16)
          .margin({ top: 10 })
        } else {
          Column() {
            ForEach(this.recentProfiles, (profile: ConnectionProfile, index: number) => {
              this.RecentHistoryRow(profile, index)
            }, (profile: ConnectionProfile) => profile.id)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(16)
          .clip(true)
          .margin({ top: 10 })
        }

        Blank().height(this.contentBottomInset())
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  MonitorMetricChip(icon: Resource, label: string, profileId: string, metricIndex: number, color: string) {
    Column({ space: 5 }) {
      Row() {
        Image(icon).width(14).height(14).colorFilter(this.iconFilter(color)).margin({ right: 5 })
        Text(label).fontSize(10).fontColor(this.textSecond()).maxLines(1).layoutWeight(1)
        Circle().width(6).height(6).fill(color)
      }.width('100%')
      Text(this.monitorMetric(profileId, metricIndex)).fontSize(18).fontWeight(FontWeight.Bold)
        .fontColor(this.textPrimary()).maxLines(1)
      Progress({ value: Number.parseFloat(this.monitorMetric(profileId, metricIndex)), total: 100,
        type: ProgressType.Linear })
        .width('100%').height(3).color(color).backgroundColor(this.lineColor())
        .style({ strokeWidth: 3, enableSmoothEffect: false })
    }
    .layoutWeight(1)
    .height(76)
    .padding({ left: 10, right: 10, top: 9, bottom: 8 })
    .backgroundColor(this.elevatedBg())
    .borderRadius(12)
    .border({ width: 1, color: this.lineColor() })
  }

  @Builder
  MonitorTrendChart(profileId: string) {
    Column({ space: 8 }) {
      Column({ space: 6 }) {
        Row({ space: 10 }) {
          Text('SYSTEM UTILIZATION').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.textPrimary()).layoutWeight(1)
          Text('CPU').fontSize(9).fontColor(AppTheme.infoText(this.themeMode))
          Text('RAM').fontSize(9).fontColor(AppTheme.purpleText(this.themeMode))
          Text('DISK').fontSize(9).fontColor(AppTheme.warningText(this.themeMode))
        }.width('100%')
        Stack() {
          Column() {
            Row() {
              Text(this.monitorPercentScaleLabel(profileId, 1)).fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorPercentScaleLabel(profileId, 0.75)).fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorPercentScaleLabel(profileId, 0.5)).fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.6).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorPercentScaleLabel(profileId, 0.25)).fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('0%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
          }.width('100%').height('100%')
          Polyline({ width: 254, height: 116 }).points(this.monitorChartPoints(profileId, 0, true))
            .fillOpacity(0).stroke('#0A84FF').strokeWidth(2).translate({ x: 32 })
          Polyline({ width: 254, height: 116 }).points(this.monitorChartPoints(profileId, 1, true))
            .fillOpacity(0).stroke('#8B5CF6').strokeWidth(2).translate({ x: 32 })
          Polyline({ width: 254, height: 116 }).points(this.monitorChartPoints(profileId, 2, true))
            .fillOpacity(0).stroke('#F59E0B').strokeWidth(2).translate({ x: 32 })
          if (this.monitorSeries(profileId, 0).length === 0) {
            Text('WAITING FOR DATA').fontSize(11).fontColor(this.textMuted())
          }
        }.width('100%').height(116).align(Alignment.TopStart)
        Text(this.t('monitor.samples') + ' ' + this.monitorSeries(profileId, 0).length.toString())
          .fontSize(9).fontColor(this.textMuted()).width('100%').textAlign(TextAlign.End)
      }
      .width('100%').layoutWeight(1).padding(12).backgroundColor(this.elevatedBg())
      .borderRadius(14).border({ width: 1, color: this.lineColor() })

      Column({ space: 6 }) {
        Row() {
          Text('NETWORK TRAFFIC').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.textPrimary()).layoutWeight(1)
          Text('RX ' + this.monitorMetric(profileId, 3)).fontSize(10)
            .fontColor(AppTheme.cyanText(this.themeMode)).margin({ right: 10 })
          Text('TX ' + this.monitorMetric(profileId, 4)).fontSize(10).fontColor(AppTheme.roseText(this.themeMode))
        }.width('100%')
        Stack() {
          Column() {
            Row() {
              Text(this.monitorNetworkScale(profileId, 1)).fontSize(8).fontColor(this.textMuted()).width(48)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorNetworkScale(profileId, 0.75)).fontSize(8).fontColor(this.textMuted()).width(48)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorNetworkScale(profileId, 0.5)).fontSize(8).fontColor(this.textMuted()).width(48)
              Divider().color(this.textMuted()).opacity(0.55).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text(this.monitorNetworkScale(profileId, 0.25)).fontSize(8).fontColor(this.textMuted()).width(48)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('0').fontSize(8).fontColor(this.textMuted()).width(48)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
          }.width('100%').height('100%')
          Polyline({ width: 234, height: 116 }).points(this.monitorChartPoints(profileId, 3, false))
            .fillOpacity(0).stroke('#14B8A6').strokeWidth(2).translate({ x: 52 })
          Polyline({ width: 234, height: 116 }).points(this.monitorChartPoints(profileId, 4, false))
            .fillOpacity(0).stroke('#EC4899').strokeWidth(2).translate({ x: 52 })
          if (this.monitorSeries(profileId, 3).length === 0) {
            Text('WAITING FOR DATA').fontSize(11).fontColor(this.textMuted())
          }
        }.width('100%').height(116).align(Alignment.TopStart)
      }
      .width('100%').layoutWeight(1).padding(12).backgroundColor(this.elevatedBg())
      .borderRadius(14).border({ width: 1, color: this.lineColor() })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
  }

  @Builder
  MonitorDeviceRow(profile: ConnectionProfile, showDivider: boolean) {
    Column() {
      Row() {
        Row() {
          Image($rawfile('settings_server.svg')).width(22).height(22)
            .colorFilter(this.iconFilter(this.accentColor))
        }
        .width(44).height(44).justifyContent(FlexAlign.Center)
        .border({ width: 1, color: this.lineColor() }).borderRadius(12)
        Column({ space: 3 }) {
          Text(profile.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(profile.username + '@' + profile.host + ':' + profile.port.toString())
            .fontSize(12).fontColor(this.textSecond()).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
        Row({ space: 5 }) {
          Circle().width(8).height(8)
            .fill(this.monitorStatus(profile) === this.t('monitor.sshOnline') ? '#22C55E' : '#94A3B8')
          Text(this.monitorStatus(profile)).fontSize(11)
            .fontColor(this.monitorStatus(profile) === this.t('monitor.sshOnline') ? AppTheme.successText(this.themeMode) : this.textSecond())
          Image($rawfile('refresh.svg')).width(17).height(17).margin({ left: 5 })
            .colorFilter(this.iconFilter(this.accentColor))
            .rotate({ angle: this.isMonitoring(profile.id) ? 180 : 0 })
          Image($rawfile('ft_delete.svg')).width(17).height(17).margin({ left: 5 })
            .colorFilter(this.iconFilter(this.textSecond()))
            .onClick(() => this.removeMonitorProfile(profile.id))
        }
      }
      .width('100%').height(64).padding({ left: 14, right: 14, top: 8 })
      .onClick(() => this.checkSshMonitor(profile.id))

      if (this.monitorDetail(profile.id).indexOf('|') > 0) {
        Row({ space: 6 }) {
          this.MonitorMetricChip($rawfile('settings_cpu.svg'), 'CPU', profile.id, 0, '#0A84FF')
          this.MonitorMetricChip($rawfile('settings_display.svg'), this.t('monitor.memory'),
            profile.id, 1, '#8B5CF6')
          this.MonitorMetricChip($rawfile('settings_folder.svg'), this.t('monitor.disk'),
            profile.id, 2, '#F59E0B')
        }.width('100%').padding({ left: 14, right: 14 })
          .onClick(() => this.checkSshMonitor(profile.id))
        Row({ space: 10 }) {
          Image($rawfile('settings_network.svg')).width(15).height(15)
            .colorFilter(this.iconFilter('#14B8A6'))
          Text('RX ' + this.monitorMetric(profile.id, 3) + '   TX ' + this.monitorMetric(profile.id, 4))
            .fontSize(11).fontColor(this.textSecond()).layoutWeight(1)
          Image($rawfile('settings_timer.svg')).width(15).height(15)
            .colorFilter(this.iconFilter('#64748B'))
          Text(this.monitorMetric(profile.id, 5)).fontSize(11).fontColor(this.textSecond())
        }.width('100%').height(34).padding({ left: 18, right: 18 })
          .onClick(() => this.checkSshMonitor(profile.id))
        this.MonitorTrendChart(profile.id)
      } else if (this.monitorDetail(profile.id).length > 0) {
        Text(this.monitorDetail(profile.id)).fontSize(11).fontColor(this.textSecond())
          .width('100%').padding({ left: 70, right: 14, bottom: 10 })
      }
      if (showDivider) Divider().color(this.lineColor()).margin({ left: 70 })
    }
    .width('100%')
    .onClick(() => this.checkSshMonitor(profile.id))
  }

  @Builder
  CurrentMonitorDashboard(profile: ConnectionProfile) {
    Column() {
      Text(this.monitorViewRevision.toString()).width(0).height(0).opacity(0)
      Text(this.currentMonitorDetailText).width(0).height(0).opacity(0)
      Text(this.currentMonitorHistoryText).width(0).height(0).opacity(0)
      Text(this.currentMonitorStatusText).width(0).height(0).opacity(0)
      Text(this.monitorLastUpdatedAt.toString()).width(0).height(0).opacity(0)
      Row({ space: 6 }) {
        this.MonitorMetricChip($rawfile('settings_cpu.svg'), 'CPU', profile.id, 0, '#0A84FF')
        this.MonitorMetricChip($rawfile('settings_display.svg'), this.t('monitor.memory'),
          profile.id, 1, '#8B5CF6')
        this.MonitorMetricChip($rawfile('settings_folder.svg'), this.t('monitor.disk'),
          profile.id, 2, '#F59E0B')
      }.width('100%').padding({ left: 14, right: 14, top: 14 })
      Row({ space: 10 }) {
        Image($rawfile('settings_network.svg')).width(17).height(17)
          .colorFilter(this.iconFilter('#14B8A6'))
        Text('RX ' + this.monitorMetric(profile.id, 3) + '   TX ' + this.monitorMetric(profile.id, 4))
          .fontSize(12).fontColor(this.textSecond()).layoutWeight(1)
        Image($rawfile('settings_timer.svg')).width(17).height(17)
          .colorFilter(this.iconFilter('#64748B'))
        Text(this.monitorMetric(profile.id, 5)).fontSize(12).fontColor(this.textSecond())
      }.width('100%').height(42).padding({ left: 18, right: 18 })
      this.MonitorTrendChart(profile.id)
      Text(this.monitorStatus(profile)).fontSize(12)
        .fontColor(this.monitorStatus(profile) === this.t('monitor.sshOnline') ? AppTheme.successText(this.themeMode) : this.textSecond())
        .width('100%').textAlign(TextAlign.Center).margin({ bottom: 10 })
    }
    .width('92%').layoutWeight(1).backgroundColor(this.cardBg()).borderRadius(18).clip(true)
    .margin({ top: 10, bottom: this.contentBottomInset() })
  }

  @Builder
  MonitorPage() {
    Scroll() { Column() {
      Blank().height(this.contentTopInset())
      if (this.profiles.length === 0) {
        Text(this.t('monitor.empty')).fontSize(18).fontColor(this.textPrimary()).margin({ top: 30 })
        Button(this.t('monitor.add')).margin({ top: 18 }).fontColor(AppTheme.controlText(this.themeMode))
          .backgroundColor(this.highlightBg())
          .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
        Blank().layoutWeight(1)
      } else if (this.currentMonitorProfile() !== undefined) {
        if (this.isMonitorConnected((this.currentMonitorProfile() as ConnectionProfile).id)) {
          this.CurrentMonitorDashboard(this.currentMonitorProfile() as ConnectionProfile)
        } else {
          Column({ space: 12 }) {
            Image($rawfile('iconoir_link.svg')).width(34).height(34)
              .colorFilter(this.iconFilter(this.textMuted())).rotate({ angle: -45 })
            Text(this.t('monitor.connectHint')).fontSize(14).fontColor(this.textSecond())
              .textAlign(TextAlign.Center)
          }
          .width('92%').layoutWeight(1).justifyContent(FlexAlign.Center)
        }
      }
    }
    .width('100%').alignItems(HorizontalAlign.Center)
    .constraintSize({ minHeight: '100%' })
    }
    .width('100%').layoutWeight(1)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  MinePage() {
    Scroll() {
      Column() {
        ForEach([this.settingsRevision], (_revision: number) => {
          Column() {
        Blank().height(this.contentTopInset())
        this.SectionLabel(this.t('settings.appearance'))
        Column() {
          this.SettingsLanguageRow()
          this.SettingsThemeRow()
          this.SettingsIconColorRow()
          this.SettingsChoiceValueRow($rawfile('iconoir_text_size.svg'), this.t('settings.fontSize'),
            this.appFontSizeLabel(), '#7356E8', this.settingsSizeMenu(false), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('settings.files'))
        Column() {
          this.SettingsToggleRow($rawfile('iconoir_floppy_disk.svg'), this.t('settings.autoSave'), this.autoSave, '#6554D9',
            (value: boolean) => {
              this.autoSave = value;
              AppSettingsRepository.setAutoSave(value);
            })
          this.SettingsToggleRow($rawfile('iconoir_compress.svg'), this.t('settings.autoCompress'), this.autoCompress, '#FF9F0A',
            (value: boolean) => {
              this.autoCompress = value;
              AppSettingsRepository.setAutoCompress(value);
            })
          this.SettingsChoiceValueRow($rawfile('ft_file.svg'), this.t('settings.maxFile'),
            this.maxFileSizeMb.toString() + ' MB', '#0A84FF', this.settingsMaxFileMenu(), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        Text(this.t('settings.filesHint'))
          .fontSize(12)
          .fontColor(this.textSecond())
          .width('88%')
          .margin({ top: 8 })

        this.SectionLabel(this.t('settings.storage'))
        Column() {
          this.SettingsValueRow($rawfile('iconoir_upload_data_window.svg'), this.t('settings.importExport'),
            this.t('settings.importExportSub'), '#22C55E',
            () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
          this.SettingsValueRow($rawfile('iconoir_trash.svg'), this.t('settings.clearCache'),
            this.t('settings.clearCacheSub'), '#FF2965', () => this.clearAppCache())
          this.SettingsValueRow($rawfile('iconoir_hard_drive.svg'), this.t('settings.storageSpace'),
            this.storageSummary.length > 0 ? this.storageSummary : this.t('settings.storageSpaceSub'), '#32B4DE',
            () => this.refreshStorageSummary(), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.terminal'))
        Column() {
          this.SettingsChoiceValueRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'),
            this.terminalFontFamily, '#0A84FF', this.settingsTerminalFamilyMenu())
          this.SettingsChoiceValueRow($rawfile('iconoir_half_moon.svg'), this.t('terminalSettings.theme'),
            this.terminalThemeLabel(), '#6554D9',
            this.settingsTerminalThemeMenu())
          this.SettingsChoiceValueRow($rawfile('iconoir_text_arrows_up_down.svg'), this.t('terminalSettings.fontSize'),
            this.terminalFontSizeLabel(), '#20B8E6', this.settingsSizeMenu(true))
          this.SettingsChoiceValueRow($rawfile('iconoir_color_filter.svg'), this.t('terminalSettings.fontColor'),
            this.terminalFontColorLabel(), '#F472B6', this.settingsTerminalFontColorMenu())
          this.SettingsToggleRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
            this.terminalExtraKeysEnabled, '#FF9F0A', (value: boolean) => {
              this.terminalExtraKeysEnabled = value; AppSettingsRepository.setTerminalExtraKeys(value);
            }, false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.tools'))
        Column() {
          this.CompactOptionRow($rawfile('iconoir_toolbox.svg'), this.t('workbench.toolbox'), this.t('mine.toolboxSub'), '#20B8E6',
            () => this.openToolboxPage(), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.aboutSection'))
        Column() {
          this.SettingsStaticValueRow($rawfile('settings_info.svg'), this.t('about.appVersion'),
            APP_VERSION_NAME, '#0A84FF')
          this.SettingsStaticValueRow($rawfile('iconoir_calendar.svg'), this.t('about.buildTime'), BUILD_TIME, '#6554D9')
          this.SettingsToggleRow($rawfile('iconoir_eye.svg'), this.t('about.keepScreenOn'),
            this.debugKeepScreenOn, '#FF9F0A', (enabled: boolean) => this.setDebugKeepScreenOn(enabled), false)
          this.CompactOptionRow($rawfile('iconoir_share_android.svg'), this.t('mine.share'), '', '#2FC665',
            () => this.shareApp(), true, false)
          this.CompactOptionRow($rawfile('iconoir_clipboard_check.svg'), this.t('mine.recordInfo'),
            'com.open.tabssh', '#FF2965', () => this.showRegistrationInfo(), false, false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)
        .margin({ bottom: 20 })
        Blank().height(this.contentBottomInset())
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
        }, (revision: number) => revision.toString() + '-' + this.effectiveThemeMode)
      }
      .width('100%')
    }
    .width('100%')
    .layoutWeight(1)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  ContentPage() {
    if (this.activeTab === 0) {
      this.WorkbenchPage()
    } else if (this.activeTab === 1) {
      this.ConnectionPage()
    } else if (this.activeTab === 2) {
      this.MonitorPage()
    } else {
      this.MinePage()
    }
  }

  @Builder
  BottomNavigation() {
    Row() {
      ForEach(this.tabs, (tab: BottomTabItem, index: number) => {
        Column({ space: 3 }) {
          Row() {
            Image(tab.icon)
              .width(21)
              .height(21)
              .colorFilter(this.tabIconFilter(index))
          }
          .width(38)
          .height(30)
          .justifyContent(FlexAlign.Center)
          Text(this.t(tab.titleKey))
            .fontSize(11)
            .fontColor(this.activeTab === index ? this.textPrimary() : this.bottomNavInactive())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 5, bottom: 5 })
        .onClick(() => {
          this.activeTab = index;
          this.reload();
          if (index === 2) this.restoreCurrentMonitorView();
        })
      }, (tab: BottomTabItem) => tab.titleKey)
    }
    .width('100%')
    .height(60)
    .borderRadius(30)
    .backgroundColor(this.bottomNavBg())
    .backgroundBlurStyle(BlurStyle.Thin, {
      colorMode: AppTheme.isDark(this.themeMode) ? ThemeColorMode.DARK : ThemeColorMode.LIGHT,
      adaptiveColor: AdaptiveColor.AVERAGE
    })
    .border({ width: 1, color: this.bottomNavBorder() })
    .shadow({ radius: 10, color: this.bottomNavShadow(), offsetY: 4 })
  }

  @Builder
  HeaderOverlay() {
    Column() {
      Blank().height(this.headerStatusInset())
      this.Header()
    }
    .width('100%')
    .height(this.headerOverlayHeight())
    .linearGradient({
      angle: 180,
      colors: AppTheme.isDark(this.themeMode)
        ? [['#BB171A1E', 0.0], ['#AA171A1E', 0.05], ['#99171A1E', 0.12], ['#88171A1E', 0.22],
          ['#77171A1E', 0.35], ['#66171A1E', 0.52], ['#55171A1E', 0.72], ['#33171A1E', 0.88],
          ['#00171A1E', 1.0]]
        : [['#C0F0F4FA', 0.0], ['#B0F0F4FA', 0.05], ['#A0F0F4FA', 0.12], ['#90F0F4FA', 0.22],
          ['#80F0F4FA', 0.35], ['#70F0F4FA', 0.52], ['#50F0F4FA', 0.72], ['#30F0F4FA', 0.88],
          ['#00F0F4FA', 1.0]]
    })
  }

  build() {
    Stack() {
      Column() {
        this.ContentPage()
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 0, bottom: 0 })

      Column() {
        this.HeaderOverlay()
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .hitTestBehavior(HitTestMode.Transparent)

      Column() {
        this.BottomNavigation()
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      .padding({ left: 16, right: 16, bottom: this.bottomNavBottomInset() })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
  }
}
