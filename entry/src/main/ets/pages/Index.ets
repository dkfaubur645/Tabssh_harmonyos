import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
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
import { createIconColorFilter } from '../common/IconUtils';
import { OptionLayout } from '../common/OptionLayout';
import { AUDIT_BULK_ACTION } from '../common/models/ConnectionAuditLog';
import { AppTheme } from '../common/AppTheme';
import {
  AppSettingsRepository,
  DEBUG_KEEP_SCREEN_ON_KEY,
  LANG_EN,
  LANG_SYSTEM,
  LANG_ZH,
  THEME_DARK,
  THEME_LIGHT
} from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { APP_VERSION_CODE, APP_VERSION_NAME, BUILD_TIME } from '../common/BuildInfo';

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
  @State autoSave: boolean = true;
  @State autoCompress: boolean = false;
  @State monitorStatuses: Record<string, string> = {};
  @State monitorDetails: Record<string, string> = {};
  @State monitoringProfileIds: string[] = [];
  @State monitoredProfileIds: string[] = [];
  @State monitorHistories: Record<string, string> = {};
  @State showMonitorPicker: boolean = false;
  @State currentMonitorProfileId: string = '';
  @State monitorRenderToken: number = 0;
  @State currentMonitorDetailText: string = '';
  @State currentMonitorHistoryText: string = '';
  @State currentMonitorStatusText: string = '';
  @State monitorLastUpdatedAt: number = 0;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  @StorageLink(DEBUG_KEEP_SCREEN_ON_KEY) debugKeepScreenOn: boolean = true;
  @StorageLink('profileRefreshToken')
  @Watch('onProfileRefreshTokenChanged')
  profileRefreshToken: number = 0;

  private readonly accentColor: string = '#0A84FF';
  private monitorRefreshTimer: number = -1;
  private monitorSessionIds: Record<string, string> = {};

  private onlineMonitorCount(): number {
    let count: number = 0;
    Object.keys(this.monitorStatuses).forEach((key: string) => {
      if (this.monitorStatuses[key] === this.t('monitor.sshOnline')) count++;
    });
    return count;
  }

  private setMonitorDetail(profileId: string, detail: string): void {
    const next: Record<string, string> = {};
    Object.keys(this.monitorDetails).forEach((key: string) => next[key] = this.monitorDetails[key]);
    next[profileId] = detail;
    this.monitorDetails = next;
    if (profileId === this.currentMonitorProfileId) {
      this.currentMonitorDetailText = detail;
      this.monitorLastUpdatedAt = Date.now();
    }
    this.monitorRenderToken++;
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
    this.showMonitorPicker = false;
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
    }, 1500);
  }

  private stopMonitorRefresh(): void {
    if (this.monitorRefreshTimer < 0) return;
    clearInterval(this.monitorRefreshTimer);
    this.monitorRefreshTimer = -1;
  }

  private isMonitorConnected(profileId: string): boolean {
    const sessionId: string | undefined = this.monitorSessionIds[profileId];
    return sessionId !== undefined && sessionId.length > 0;
  }

  private async disconnectMonitor(profileId: string): Promise<void> {
    const sessionId: string | undefined = this.monitorSessionIds[profileId];
    if (sessionId === undefined || sessionId.length === 0) return;
    this.monitorSessionIds[profileId] = '';
    try {
      await NativeSshCore.disconnect(sessionId);
    } catch (error) {
    }
    this.setMonitorStatus(profileId, this.t('monitor.notChecked'));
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
    }
    this.monitorRenderToken++;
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
    let maximum: number = percentScale ? 100 : 1;
    if (!percentScale) values.forEach((value: number) => maximum = Math.max(maximum, value));
    const step: number = values.length > 1 ? 286 / (values.length - 1) : 0;
    return values.map((value: number, sampleIndex: number) =>
      [sampleIndex * step, 112 - Math.min(108, value * 108 / maximum)]);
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
    return "c1=$(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8}' /proc/stat); " +
      "z1=$(awk '/^cpu /{print $5+$6}' /proc/stat); " +
      "r1=$(awk -F'[: ]+' '/:/{r+=$3;t+=$11}END{print r}' /proc/net/dev); " +
      "x1=$(awk -F'[: ]+' '/:/{r+=$3;t+=$11}END{print t}' /proc/net/dev); sleep 1; " +
      "c2=$(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8}' /proc/stat); " +
      "z2=$(awk '/^cpu /{print $5+$6}' /proc/stat); " +
      "cpu=$(awk -v c1=$c1 -v c2=$c2 -v z1=$z1 -v z2=$z2 'BEGIN{d=c2-c1;if(d>0)printf \"%.1f\",100*(d-(z2-z1))/d;else print 0}'); " +
      "mem=$(awk '/MemTotal:/{t=$2}/MemAvailable:/{a=$2}/MemFree:/{f=$2}/Buffers:/{b=$2}/^Cached:/{c=$2}END{if(a==0)a=f+b+c;if(t>0)printf \"%.1f\",100*(t-a)/t;else print 0}' /proc/meminfo); " +
      "disk=$(df -P / | awk 'NR==2{gsub(/%/,\"\",$5);print $5}'); " +
      "r2=$(awk -F'[: ]+' '/:/{r+=$3;t+=$11}END{print r}' /proc/net/dev); " +
      "x2=$(awk -F'[: ]+' '/:/{r+=$3;t+=$11}END{print t}' /proc/net/dev); " +
      "up=$(awk '{printf \"%.0f\",$1}' /proc/uptime); " +
      "echo CPU=$cpu; echo MEM=$mem; echo DISK=$disk; echo RX=$((r2-r1)); echo TX=$((x2-x1)); echo UPTIME=$up";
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
    if (profileId === this.currentMonitorProfileId) this.currentMonitorStatusText = status;
    this.monitorRenderToken++;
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
        keepSession = true;
      }
      this.setMonitorStatus(profileId, this.t('monitor.sshOnline'));
      const metrics: NativeJsonResult = await NativeSshCore.execCommand(sessionId, this.monitorCommand());
      const detail: string = metrics.ok ? this.formatMonitorMetrics(metrics.data) : this.t('monitor.metricsUnavailable');
      this.setMonitorDetail(profileId, detail);
      if (metrics.ok) this.appendMonitorHistory(profileId, detail);
    } catch (error) {
      this.setMonitorStatus(profileId, this.t('monitor.checkFailed'));
      this.setMonitorDetail(profileId, '');
      this.monitorSessionIds[profileId] = '';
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
    { titleKey: 'workbench.history', icon: $rawfile('settings_timer.svg'), type: 'history' },
    { titleKey: 'workbench.groups', icon: $rawfile('settings_folder.svg'), type: 'groups' },
    { titleKey: 'workbench.importExport', icon: $rawfile('settings_update.svg'), type: 'transfer' },
    { titleKey: 'workbench.keys', icon: $rawfile('settings_shield.svg'), type: 'keys' },
    { titleKey: 'workbench.redis', icon: $rawfile('settings_cpu.svg'), type: 'redis' },
    { titleKey: 'workbench.sftp', icon: $rawfile('ft_remote.svg'), type: 'sftp' },
    { titleKey: 'workbench.files', icon: $rawfile('settings_folder.svg'), type: 'files' },
    { titleKey: 'workbench.lan', icon: $rawfile('settings_network.svg'), type: 'lan' },
    { titleKey: 'workbench.audit', icon: $rawfile('settings_timer.svg'), type: 'logs' },
    { titleKey: 'workbench.notes', icon: $rawfile('settings_privacy.svg'), type: 'notes' }
  ];

  private tabs: BottomTabItem[] = [
    { titleKey: 'tab.workbench', icon: $rawfile('settings_tune.svg') },
    { titleKey: 'tab.connections', icon: $rawfile('settings_network.svg') },
    { titleKey: 'tab.monitor', icon: $rawfile('settings_monitor.svg') },
    { titleKey: 'tab.mine', icon: $rawfile('settings_display.svg') }
  ];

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
    return this.headerStatusInset() + 96;
  }

  private contentTopInset(): number {
    return Math.max(80, this.headerOverlayHeight() - 40);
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
    this.toast(this.t('settings.themeToast'));
  }

  private setLanguage(language: string): void {
    this.language = language;
    AppSettingsRepository.setLanguage(language);
    this.toast(I18n.t(language, 'settings.languageToast'));
  }

  private languageSummaryText(): string {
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
      this.toast(this.t('workbench.keysToast'));
      return;
    }
    if (item.type === 'redis') {
      this.toast(this.t('workbench.redisToast'));
      return;
    }
    if (item.type === 'files') {
      this.toast(this.t('workbench.filesToast'));
      return;
    }
    if (item.type === 'lan') {
      this.toast(this.t('workbench.lanToast'));
      return;
    }
    if (item.type === 'logs') {
      router.pushUrl({ url: 'pages/AuditLogPage' });
      return;
    }
    if (item.type === 'notes') {
      this.toast(this.t('workbench.notesToast'));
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
                  Text(this.t('connections.recentHistory')).fontSize(9).fontColor(this.accentColor)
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

  @Builder
  Header() {
    if (this.activeTab === 2) {
      Row() {
        Column({ space: 2 }) {
          Text(this.t('monitor.title'))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.textPrimary())
          Text(this.currentMonitorProfile() === undefined ? this.t('monitor.selectHint') :
            (this.currentMonitorProfile() as ConnectionProfile).name)
            .fontSize(13).fontColor(this.textSecond())
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Row({ space: 16 }) {
          Text('+').fontSize(28).fontWeight(FontWeight.Medium).fontColor(this.accentColor)
            .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
          Image($rawfile('settings_update.svg')).width(22).height(22)
            .colorFilter(createIconColorFilter(this.accentColor))
            .onClick(() => this.showMonitorPicker = !this.showMonitorPicker)
            .bindPopup(this.showMonitorPicker, {
              builder: this.MonitorDevicePopup.bind(this),
              placement: Placement.BottomRight,
              popupColor: Color.Transparent,
              enableArrow: true,
              autoCancel: true,
              onStateChange: (event) => this.showMonitorPicker = event.isVisible
            })
          Image($rawfile('settings_terminal.svg'))
            .width(21).height(21).colorFilter(createIconColorFilter(this.textPrimary()))
            .onClick(() => {
              const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
              if (profile !== undefined) router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } });
            })
          Circle().width(11).height(11)
            .fill(this.currentMonitorProfile() !== undefined &&
              this.monitorStatus(this.currentMonitorProfile() as ConnectionProfile) === this.t('monitor.sshOnline') ?
              '#22C55E' : '#94A3B8')
          Image(this.currentMonitorProfile() !== undefined &&
            this.isMonitorConnected((this.currentMonitorProfile() as ConnectionProfile).id) ?
            $rawfile('monitor_disconnect.svg') : $rawfile('monitor_connect.svg'))
            .width(21).height(21).colorFilter(createIconColorFilter(this.accentColor))
            .onClick(() => {
              const profile: ConnectionProfile | undefined = this.currentMonitorProfile();
              if (profile !== undefined) this.toggleMonitorConnection(profile.id);
            })
        }
      }
      .width('100%')
      .height(92)
      .padding({ left: 22, right: 22 })
    } else {
      Row() {
        Blank().layoutWeight(1)
        Row() {
          if (this.activeTab === 0) {
            Image($rawfile('settings_server.svg'))
              .width(21)
              .height(21)
              .colorFilter(createIconColorFilter(this.textPrimary()))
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
            Image($rawfile('settings_tune.svg'))
              .width(22)
              .height(22)
              .colorFilter(createIconColorFilter(this.textPrimary()))
              .onClick(() => this.openToolboxPage())
          } else if (this.activeTab === 1) {
            Image($rawfile('ft_new_folder.svg'))
              .width(26)
              .height(26)
              .colorFilter(createIconColorFilter(this.accentColor))
              .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
          }
        }
        .justifyContent(FlexAlign.End)
        .layoutWeight(1)
      }
      .width('100%')
      .height(80)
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
            .colorFilter(createIconColorFilter('#FFFFFF'))
        }
        .width(OptionLayout.ICON_BOX_SIZE)
        .height(OptionLayout.ICON_BOX_SIZE)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(color)
        .borderRadius(OptionLayout.ICON_RADIUS)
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
            .colorFilter(createIconColorFilter(this.textMuted()))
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
        .colorFilter(createIconColorFilter('#FFFFFF'))
    }
    .width(36)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(color)
    .borderRadius(10)
    .margin({ right: 12 })
  }

  @Builder
  SettingsSegmentButton(title: string, selected: boolean, width: number, action: () => void) {
    Text(title)
      .fontSize(12)
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(selected ? Color.White : this.textSecond())
      .width(width)
      .height(32)
      .textAlign(TextAlign.Center)
      .backgroundColor(selected ? this.accentColor : this.chipBg())
      .borderRadius(10)
      .onClick(action)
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
        Row({ space: 6 }) {
          this.SettingsSegmentButton(this.t('common.system'), this.language === LANG_SYSTEM, 60,
            () => this.setLanguage(LANG_SYSTEM))
          this.SettingsSegmentButton(this.t('common.zhShort'), this.language === LANG_ZH, 44,
            () => this.setLanguage(LANG_ZH))
          this.SettingsSegmentButton('EN', this.language === LANG_EN, 44, () => this.setLanguage(LANG_EN))
        }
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
          Text(this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light'))
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Row({ space: 8 }) {
          this.SettingsSegmentButton(this.t('common.light'), this.themeMode !== THEME_DARK, 64,
            () => this.setThemeMode(THEME_LIGHT))
          this.SettingsSegmentButton(this.t('common.dark'), this.themeMode === THEME_DARK, 64,
            () => this.setThemeMode(THEME_DARK))
        }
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
          .colorFilter(createIconColorFilter(this.textMuted()))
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
          .selectedColor(this.accentColor)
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
        Image(item.icon)
          .width(22)
          .height(22)
          .colorFilter(createIconColorFilter(this.accentColor))
          .margin({ left: 13, right: 13 })
        Text(this.t(item.titleKey))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.textPrimary())
          .layoutWeight(1)
        Image($rawfile('ft_up.svg'))
          .width(18)
          .height(18)
          .rotate({ angle: 90 })
          .colorFilter(createIconColorFilter(this.textMuted()))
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
      .fontColor(selected ? Color.White : this.textSecond())
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .padding({ left: 11, right: 11, top: 6, bottom: 6 })
      .backgroundColor(selected ? this.accentColor : this.chipBg())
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
          .fontColor(this.accentColor)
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
          .colorFilter(createIconColorFilter(this.textSecond()))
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
            .fontColor(this.isProfileSelected(profile.id) ? Color.White : this.textSecond())
            .fontWeight(FontWeight.Medium)
            .width(38)
            .height(28)
            .textAlign(TextAlign.Center)
            .backgroundColor(this.isProfileSelected(profile.id) ? this.accentColor : this.chipBg())
            .borderRadius(9)
            .margin({ right: 8 })
            .onClick(() => this.toggleProfileSelected(profile))
        }
        Row() {
          Image($rawfile('settings_server.svg'))
            .width(22)
            .height(22)
            .colorFilter(createIconColorFilter(this.accentColor))
        }
        .width(38)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.iconSoftBg())
        .borderRadius(12)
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
                .fontColor('#F59E0B')
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .backgroundColor(this.favoriteBg())
                .borderRadius(8)
                .margin({ left: 6 })
            }
            if (this.matchedField(profile).length > 0) {
              Text(this.matchedField(profile))
                .fontSize(10)
                .fontColor(this.accentColor)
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
              .fontColor(profile.favorite ? '#F59E0B' : this.textSecond())
              .padding({ left: 9, right: 9, top: 5, bottom: 5 })
              .backgroundColor(profile.favorite ? this.favoriteBg() : this.chipBg())
              .borderRadius(9)
              .onClick(() => this.toggleFavorite(profile))
            Text(this.t('common.connect'))
              .fontSize(13)
              .fontColor(this.accentColor)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(this.iconSoftBg())
              .borderRadius(10)
              .onClick(() => router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } }))
          } else {
            Text(this.isProfileSelected(profile.id) ? this.t('connections.cancelSelect') : this.t('connections.select'))
              .fontSize(12)
              .fontColor(this.accentColor)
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
            Image($rawfile('settings_server.svg'))
              .width(24)
              .height(24)
              .colorFilter(createIconColorFilter('#FFFFFF'))
          }
          .width(48)
          .height(48)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#2EA8E5')
          .borderRadius(14)

          Column({ space: 3 }) {
            Text(this.t('workbench.hostOptions'))
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.textPrimary())
            Text(this.profileCount.toString() + this.t('workbench.savedHostsCountSuffix'))
              .fontSize(12)
              .fontColor(this.textSecond())
            Text(this.t('workbench.hostOptions.subtitle'))
              .fontSize(11)
              .fontColor(this.textMuted())
          }
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .onClick(() => this.openSavedHostsPage())

        Text(this.t('common.add'))
          .fontSize(13)
          .fontColor(this.accentColor)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor(this.iconSoftBg())
          .borderRadius(10)
          .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 14, bottom: 14 })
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
  }

  @Builder
  RecentHistoryRow(profile: ConnectionProfile, index: number) {
    Column() {
      Row() {
        Row() {
          Image($rawfile('settings_timer.svg'))
            .width(21)
            .height(21)
            .colorFilter(createIconColorFilter(profile.connectionCount > 0 ? this.accentColor : '#DC2626'))
        }
        .width(38)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.iconSoftBg())
        .borderRadius(12)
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
            .fontColor(profile.lastErrorMessage.length > 0 ? '#DC2626' : this.textMuted())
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
          this.CompactOptionRow($rawfile('ft_new_folder.svg'), this.t('connections.sshHost'),
            this.t('connections.sshHostSub'), '#0A84FF',
            () => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
          this.CompactOptionRow($rawfile('settings_server.svg'), this.t('connections.savedHosts'),
            this.t('connections.savedHostsSub'), '#2EA8E5',
            () => this.openSavedHostsPage())
          this.CompactOptionRow($rawfile('settings_folder.svg'), this.t('workbench.groups'),
            this.t('connections.groupsSub'), '#2EA8E5',
            () => this.openGroupPage())
          this.CompactOptionRow($rawfile('settings_update.svg'), this.t('settings.importExport'),
            this.t('connections.importExportSub'), '#22C55E',
            () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
          this.CompactOptionRow($rawfile('ft_folder.svg'), this.t('workbench.sftp'), this.t('connections.sftpSub'), '#35C7D7',
            () => router.pushUrl({ url: 'pages/SftpPage' }))
          this.CompactOptionRow($rawfile('settings_network.svg'), this.t('connections.lan'),
            this.t('connections.lanSub'), '#38BDF8',
            () => this.toast(this.t('connections.lanPendingToast')))
          this.CompactOptionRow($rawfile('settings_terminal.svg'), this.t('connections.localTerminal'),
            this.t('connections.localTerminalSub'), '#22C55E',
            () => this.toast(this.t('connections.localTerminalToast')), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('connections.recentHistory'))
        Text(this.t('connections.recentHistorySub'))
          .fontSize(12)
          .fontColor(this.textSecond())
          .width('92%')
          .margin({ bottom: 8 })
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

        Button(this.t('connections.viewAllHistory'))
          .height(40)
          .fontSize(14)
          .fontColor(this.accentColor)
          .backgroundColor(this.iconSoftBg())
          .borderRadius(12)
          .margin({ top: 12 })
          .onClick(() => router.pushUrl({ url: 'pages/ConnectionHistoryPage' }))

        Button(this.t('connections.forward'))
          .height(40)
          .fontSize(14)
          .fontColor(this.accentColor)
          .backgroundColor(this.iconSoftBg())
          .borderRadius(12)
          .margin({ top: 12, bottom: 18 })
          .onClick(() => router.pushUrl({ url: 'pages/PortForwardPage' }))
        Blank().height(this.contentBottomInset())
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  MonitorMetricChip(icon: Resource, label: string, value: string, color: string) {
    Column({ space: 5 }) {
      Row() {
        Image(icon).width(14).height(14).colorFilter(createIconColorFilter(color)).margin({ right: 5 })
        Text(label).fontSize(10).fontColor(this.textSecond()).maxLines(1).layoutWeight(1)
        Circle().width(6).height(6).fill(color)
      }.width('100%')
      Text(value).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.textPrimary()).maxLines(1)
      Progress({ value: Number.parseFloat(value), total: 100, type: ProgressType.Linear })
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
          Text('CPU').fontSize(9).fontColor('#0A84FF')
          Text('RAM').fontSize(9).fontColor('#8B5CF6')
          Text('DISK').fontSize(9).fontColor('#F59E0B')
        }.width('100%')
        Stack() {
          Column() {
            Row() {
              Text('100%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('75%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('50%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.6).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('25%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.5).layoutWeight(1)
            }.width('100%')
            Blank().layoutWeight(1)
            Row() {
              Text('0%').fontSize(8).fontColor(this.textMuted()).width(28)
              Divider().color(this.textMuted()).opacity(0.7).layoutWeight(1)
            }.width('100%')
          }.width('100%').height('100%')
          Polyline({ width: 286, height: 116 }).points(this.monitorChartPoints(profileId, 0, true))
            .fillOpacity(0).stroke('#0A84FF').strokeWidth(2).translate({ x: 14 })
          Polyline({ width: 286, height: 116 }).points(this.monitorChartPoints(profileId, 1, true))
            .fillOpacity(0).stroke('#8B5CF6').strokeWidth(2).translate({ x: 14 })
          Polyline({ width: 286, height: 116 }).points(this.monitorChartPoints(profileId, 2, true))
            .fillOpacity(0).stroke('#F59E0B').strokeWidth(2).translate({ x: 14 })
          if (this.monitorSeries(profileId, 0).length === 0) {
            Text('WAITING FOR DATA').fontSize(11).fontColor(this.textMuted())
          }
        }.width('100%').layoutWeight(1)
        Text(this.t('monitor.samples') + ' ' + this.monitorSeries(profileId, 0).length.toString())
          .fontSize(9).fontColor(this.textMuted()).width('100%').textAlign(TextAlign.End)
      }
      .width('100%').layoutWeight(1).padding(12).backgroundColor(this.elevatedBg())
      .borderRadius(14).border({ width: 1, color: this.lineColor() })

      Column({ space: 6 }) {
        Row() {
          Text('NETWORK TRAFFIC').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.textPrimary()).layoutWeight(1)
          Text('RX ' + this.monitorMetric(profileId, 3)).fontSize(10).fontColor('#14B8A6').margin({ right: 10 })
          Text('TX ' + this.monitorMetric(profileId, 4)).fontSize(10).fontColor('#EC4899')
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
          Polyline({ width: 286, height: 116 }).points(this.monitorChartPoints(profileId, 3, false))
            .fillOpacity(0).stroke('#14B8A6').strokeWidth(2).translate({ x: 14 })
          Polyline({ width: 286, height: 116 }).points(this.monitorChartPoints(profileId, 4, false))
            .fillOpacity(0).stroke('#EC4899').strokeWidth(2).translate({ x: 14 })
          if (this.monitorSeries(profileId, 3).length === 0) {
            Text('WAITING FOR DATA').fontSize(11).fontColor(this.textMuted())
          }
        }.width('100%').layoutWeight(1)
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
            .colorFilter(createIconColorFilter(this.accentColor))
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
            .fontColor(this.monitorStatus(profile) === this.t('monitor.sshOnline') ? '#16A34A' : this.textSecond())
          Image($rawfile('refresh.svg')).width(17).height(17).margin({ left: 5 })
            .colorFilter(createIconColorFilter(this.accentColor))
            .rotate({ angle: this.isMonitoring(profile.id) ? 180 : 0 })
          Text('×').fontSize(20).fontColor(this.textSecond()).margin({ left: 5 })
            .onClick(() => this.removeMonitorProfile(profile.id))
        }
      }
      .width('100%').height(64).padding({ left: 14, right: 14, top: 8 })
      .onClick(() => this.checkSshMonitor(profile.id))

      if (this.monitorDetail(profile.id).indexOf('|') > 0) {
        Row({ space: 6 }) {
          this.MonitorMetricChip($rawfile('settings_cpu.svg'), 'CPU', this.monitorMetric(profile.id, 0), '#0A84FF')
          this.MonitorMetricChip($rawfile('settings_display.svg'), this.t('monitor.memory'),
            this.monitorMetric(profile.id, 1), '#8B5CF6')
          this.MonitorMetricChip($rawfile('settings_folder.svg'), this.t('monitor.disk'),
            this.monitorMetric(profile.id, 2), '#F59E0B')
        }.width('100%').padding({ left: 14, right: 14 })
          .onClick(() => this.checkSshMonitor(profile.id))
        Row({ space: 10 }) {
          Image($rawfile('settings_network.svg')).width(15).height(15)
            .colorFilter(createIconColorFilter('#14B8A6'))
          Text('RX ' + this.monitorMetric(profile.id, 3) + '   TX ' + this.monitorMetric(profile.id, 4))
            .fontSize(11).fontColor(this.textSecond()).layoutWeight(1)
          Image($rawfile('settings_timer.svg')).width(15).height(15)
            .colorFilter(createIconColorFilter('#64748B'))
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
      Text(this.monitorRenderToken.toString()).width(0).height(0).opacity(0)
      Text(this.currentMonitorDetailText).width(0).height(0).opacity(0)
      Text(this.currentMonitorHistoryText).width(0).height(0).opacity(0)
      Text(this.currentMonitorStatusText).width(0).height(0).opacity(0)
      Text(this.monitorLastUpdatedAt.toString()).width(0).height(0).opacity(0)
      Row({ space: 6 }) {
        this.MonitorMetricChip($rawfile('settings_cpu.svg'), 'CPU', this.monitorMetric(profile.id, 0), '#0A84FF')
        this.MonitorMetricChip($rawfile('settings_display.svg'), this.t('monitor.memory'),
          this.monitorMetric(profile.id, 1), '#8B5CF6')
        this.MonitorMetricChip($rawfile('settings_folder.svg'), this.t('monitor.disk'),
          this.monitorMetric(profile.id, 2), '#F59E0B')
      }.width('100%').padding({ left: 14, right: 14, top: 14 })
      Row({ space: 10 }) {
        Image($rawfile('settings_network.svg')).width(17).height(17)
          .colorFilter(createIconColorFilter('#14B8A6'))
        Text('RX ' + this.monitorMetric(profile.id, 3) + '   TX ' + this.monitorMetric(profile.id, 4))
          .fontSize(12).fontColor(this.textSecond()).layoutWeight(1)
        Image($rawfile('settings_timer.svg')).width(17).height(17)
          .colorFilter(createIconColorFilter('#64748B'))
        Text(this.monitorMetric(profile.id, 5)).fontSize(12).fontColor(this.textSecond())
      }.width('100%').height(42).padding({ left: 18, right: 18 })
      this.MonitorTrendChart(profile.id)
      Text(this.monitorStatus(profile)).fontSize(12)
        .fontColor(this.monitorStatus(profile) === this.t('monitor.sshOnline') ? '#16A34A' : this.textSecond())
        .width('100%').textAlign(TextAlign.Center).margin({ bottom: 10 })
    }
    .width('92%').layoutWeight(1).backgroundColor(this.cardBg()).borderRadius(18).clip(true)
    .margin({ top: 10, bottom: this.contentBottomInset() })
  }

  @Builder
  MonitorPage() {
    Column() {
      Blank().height(this.contentTopInset())
      if (this.profiles.length === 0) {
        Text(this.t('monitor.empty')).fontSize(18).fontColor(this.textPrimary()).margin({ top: 30 })
        Button(this.t('monitor.add')).margin({ top: 18 })
          .onClick(() => router.pushUrl({ url: 'pages/ConnectionEditPage' }))
        Blank().layoutWeight(1)
      } else if (this.currentMonitorProfile() !== undefined) {
        ForEach([this.monitorRenderToken], (_revision: number) => {
          this.CurrentMonitorDashboard(this.currentMonitorProfile() as ConnectionProfile)
        }, (revision: number) => revision.toString())
      }
    }
    .width('100%').layoutWeight(1).alignItems(HorizontalAlign.Center)
  }

  @Builder
  MinePage() {
    Scroll() {
      Column() {
        Blank().height(this.contentTopInset())
        this.SectionLabel(this.t('settings.appearance'))
        Column() {
          this.SettingsLanguageRow()
          this.SettingsThemeRow()
          this.SettingsValueRow($rawfile('settings_display.svg'), this.t('settings.fontSize'),
            this.t('settings.fontMedium'), '#7356E8', () => this.toast(this.t('settings.fontMedium')), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('settings.files'))
        Column() {
          this.SettingsToggleRow($rawfile('settings_folder.svg'), this.t('settings.autoSave'), this.autoSave, '#6554D9',
            (value: boolean) => this.autoSave = value)
          this.SettingsToggleRow($rawfile('settings_update.svg'), this.t('settings.autoCompress'), this.autoCompress, '#FF9F0A',
            (value: boolean) => this.autoCompress = value)
          this.SettingsValueRow($rawfile('ft_file.svg'), this.t('settings.maxFile'), '100 MB', '#0A84FF',
            () => this.toast('100 MB'), false)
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
          this.SettingsValueRow($rawfile('settings_update.svg'), this.t('settings.importExport'),
            this.t('settings.importExportSub'), '#22C55E',
            () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
          this.SettingsValueRow($rawfile('ft_delete.svg'), this.t('settings.clearCache'),
            this.t('settings.clearCacheSub'), '#FF2965',
            () => this.toast(this.t('settings.clearCacheSub')))
          this.SettingsValueRow($rawfile('settings_server.svg'), this.t('settings.storageSpace'),
            this.t('settings.storageSpaceSub'), '#32B4DE',
            () => this.toast(this.t('settings.storageSpaceSub')), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.terminal'))
        Column() {
          this.SettingsValueRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'), 'Monospace', '#0A84FF',
            () => this.toast(this.t('terminalSettings.fontPickerPending')))
          this.SettingsValueRow($rawfile('settings_palette.svg'), this.t('terminalSettings.theme'),
            this.t('terminalSettings.dark'), '#6554D9', () => this.toast(this.t('terminalSettings.currentTheme')))
          this.SettingsValueRow($rawfile('settings_tune.svg'), this.t('terminalSettings.fontSize'),
            this.t('settings.fontMedium'), '#20B8E6', () => this.toast(this.t('settings.fontMedium')))
          this.SettingsValueRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
            this.t('terminalSettings.keyboardValue'), '#FF9F0A',
            () => this.toast(this.t('terminalSettings.keyboardEnabled')), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.tools'))
        Column() {
          this.CompactOptionRow($rawfile('settings_tune.svg'), this.t('workbench.toolbox'), this.t('mine.toolboxSub'), '#20B8E6',
            () => this.openToolboxPage(), false)
        }
        .width('92%')
        .backgroundColor(this.cardBg())
        .borderRadius(18)
        .clip(true)

        this.SectionLabel(this.t('mine.aboutSection'))
        Column() {
          this.SettingsStaticValueRow($rawfile('settings_update.svg'), this.t('about.appVersion'),
            APP_VERSION_NAME + ' (' + APP_VERSION_CODE.toString() + ')', '#0A84FF')
          this.SettingsStaticValueRow($rawfile('settings_timer.svg'), this.t('about.buildTime'), BUILD_TIME, '#6554D9')
          this.SettingsToggleRow($rawfile('settings_display.svg'), this.t('about.keepScreenOn'),
            this.debugKeepScreenOn, '#FF9F0A', (enabled: boolean) => this.setDebugKeepScreenOn(enabled), false)
          this.CompactOptionRow($rawfile('settings_network.svg'), this.t('mine.share'), '', '#2FC665',
            () => this.toast(this.t('mine.shareToast')), true, false)
          this.CompactOptionRow($rawfile('settings_privacy.svg'), this.t('mine.recordInfo'), this.t('mine.recordInfoSub'), '#FF2965',
            () => this.toast(this.t('mine.recordInfoToast')), false, false)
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
          Image(tab.icon)
            .width(22)
            .height(22)
            .colorFilter(createIconColorFilter(this.activeTab === index ? this.accentColor : this.bottomNavInactive()))
          Text(this.t(tab.titleKey))
            .fontSize(11)
            .fontColor(this.activeTab === index ? this.accentColor : this.bottomNavInactive())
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
