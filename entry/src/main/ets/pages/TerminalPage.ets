import router from '@ohos.router';
import { ConnectionProfile } from '../common/models/ConnectionProfile';
import { ProfileRepository } from '../common/storage/ProfileRepository';
import { TerminalTab } from '../common/models/TerminalModels';
import { TerminalSessionManager } from '../common/services/TerminalSessionManager';
import { createIconColorFilter } from '../common/IconUtils';
import { NativeJsonResult, NativeSshCore } from '../common/native/NativeSshCore';
import { TerminalEmulator, TerminalRenderLine, TerminalRenderRun } from '../common/terminal/TerminalEmulator';
import connection from '@ohos.net.connection';
import inputMethod from '@ohos.inputMethod';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { BusinessError } from '@ohos.base';
import { AppSettingsRepository, ICON_COLORFUL, LANG_EN, LANG_ZH, TERMINAL_EXTRA_KEYS_KEY, TERMINAL_FONT_COLOR_KEY,
  TERMINAL_FONT_FAMILY_KEY, TERMINAL_FONT_SIZE_KEY, TERMINAL_THEME_KEY,
  THEME_APP, THEME_DARK, THEME_LIGHT } from '../common/AppSettings';
import { AppTheme } from '../common/AppTheme';
import { I18n } from '../common/I18n';
import common from '@ohos.app.ability.common';

@Entry
@Component
struct TerminalPage {
  @State tabId: string = '';
  @State title: string = '';
  @State terminalText: string = '';
  @State terminalLines: TerminalRenderLine[] = [];
  @State command: string = '';
  @State status: string = '';
  @State manualScrollBrowsing: boolean = false;
  @State ctrlPending: boolean = false;
  @State altPending: boolean = false;
  @State shiftPending: boolean = false;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('avoidKeyboardHeight') avoidKeyboardHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  @StorageLink(TERMINAL_FONT_SIZE_KEY)
  @Watch('onTerminalFontSizeChanged')
  terminalFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_FAMILY_KEY)
  @Watch('onTerminalFontFamilyChanged')
  terminalFontFamily: string = 'monospace';
  @StorageLink(TERMINAL_THEME_KEY) terminalThemeMode: string = THEME_APP;
  @StorageLink(TERMINAL_FONT_COLOR_KEY)
  @Watch('onTerminalFontColorChanged')
  terminalFontColorMode: string = ICON_COLORFUL;
  @State sessionTerminalFontColor: string = '#38BDF8';
  @StorageLink(TERMINAL_EXTRA_KEYS_KEY) terminalExtraKeysEnabled: boolean = true;
  private activeProfile: ConnectionProfile | undefined = undefined;
  private emulator: TerminalEmulator = new TerminalEmulator(80, 24);
  private consumedLength: number = 0;
  private pollTimer: number = -1;
  private pollInFlight: boolean = false;
  private pendingInput: string = '';
  private inputInFlight: boolean = false;
  private responseInFlight: boolean = false;
  private pendingResponses: string = '';
  private resizeInFlight: boolean = false;
  private pendingColumns: number = 80;
  private pendingRows: number = 24;
  private preserveSessionOnNavigation: boolean = false;
  private reconnectTimer: number = -1;
  private reconnectInFlight: boolean = false;
  private intentionalClose: boolean = false;
  private networkAvailable: boolean = true;
  private networkObserver: connection.NetConnection | undefined = undefined;
  private networkPollTimer: number = -1;
  private terminalScroller: Scroller = new Scroller();
  private terminalTouching: boolean = false;
  private imeWakeGeneration: number = 0;
  private terminalTouchStartX: number = 0;
  private terminalTouchStartY: number = 0;
  private terminalTouchMoved: boolean = false;
  private terminalStableHeight: number = 0;
  private terminalStableWidth: number = 0;
  private localMode: boolean = false;
  private localChannelId: string = '';
  private reflowOnNextResize: boolean = false;

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private textPrimary(): string {
    return AppTheme.textPrimary(this.themeMode);
  }

  private headerBg(): string {
    return '#00000000';
  }

  private shellBg(): string {
    return this.terminalIsDark() ? '#000000' : '#FFFFFF';
  }

  private terminalIsDark(): boolean {
    if (this.terminalThemeMode === THEME_APP) return AppTheme.isDark(this.themeMode);
    return this.terminalThemeMode === THEME_DARK;
  }

  private terminalFontSize(): number {
    const scale: number = AppSettingsRepository.appFontScale();
    if (this.terminalFontSizeMode === 'extraSmall') return 9.2 / scale;
    if (this.terminalFontSizeMode === 'small') return 10.5 / scale;
    if (this.terminalFontSizeMode === 'large') return 13 / scale;
    return 11.5 / scale;
  }

  private terminalLineHeight(): number {
    const scale: number = AppSettingsRepository.appFontScale();
    if (this.terminalFontSizeMode === 'extraSmall') return 11 / scale;
    if (this.terminalFontSizeMode === 'small') return 12.5 / scale;
    if (this.terminalFontSizeMode === 'large') return 15 / scale;
    return 13.5 / scale;
  }

  private terminalCellWidth(): number {
    const scale: number = AppSettingsRepository.appFontScale();
    if (this.terminalFontSizeMode === 'extraSmall') return 4.75 / scale;
    if (this.terminalFontSizeMode === 'small') return 5.45 / scale;
    if (this.terminalFontSizeMode === 'large') return 6.8 / scale;
    return 6.0 / scale;
  }

  private measuredTerminalCellWidth(): number {
    const sample: string = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
    try {
      const measuredPx: number = this.getUIContext().getMeasureUtils().measureText({
        textContent: sample,
        fontSize: this.terminalFontSize(),
        fontFamily: this.terminalFontFamily,
        letterSpacing: -0.62
      });
      const measuredVp: number = px2vp(measuredPx);
      // MeasureUtils measures a plain Text node. Terminal output is composed from styled Span runs;
      // on current HarmonyOS builds their actual glyph advance is about 82% of the plain-text metric.
      // Calibrated against the device viewport so PTY columns use the full terminal width.
      if (Number.isFinite(measuredVp) && measuredVp > 0) return measuredVp * 0.82 / sample.length;
    } catch (error) {
    }
    return this.terminalCellWidth();
  }

  private controlBg(): string {
    return AppTheme.isDark(this.themeMode) ? '#111827' : '#F8FAFC';
  }

  private terminalForeground(color: string): string {
    if (this.terminalIsDark()) return color;
    if (color === '#D1FAE5' || color === '#FFFFFF' || color === '#E5E5E5' || color === '#F5F543') {
      return '#111827';
    }
    return color;
  }

  private configuredTerminalForeground(fallback: string): string {
    if (this.terminalFontColorMode === ICON_COLORFUL) return this.sessionTerminalFontColor;
    if (!this.terminalIsDark() && this.terminalFontColorMode === '#E5E7EB') return '#374151';
    return this.terminalFontColorMode.length > 0 ? this.terminalFontColorMode : this.terminalForeground(fallback);
  }

  private chooseSessionTerminalFontColor(): void {
    const darkColors: string[] = ['#38BDF8', '#34D399', '#A78BFA', '#FB923C', '#F472B6', '#E5E7EB'];
    const lightColors: string[] = ['#0369A1', '#047857', '#6D28D9', '#C2410C', '#BE185D', '#1F2937'];
    const colors: string[] = this.terminalIsDark() ? darkColors : lightColors;
    const candidates: string[] = colors.filter((color: string) => color !== this.sessionTerminalFontColor);
    const available: string[] = candidates.length > 0 ? candidates : colors;
    this.sessionTerminalFontColor = available[Math.floor(Math.random() * available.length)];
  }

  private onTerminalFontColorChanged(): void {
    if (this.terminalFontColorMode === ICON_COLORFUL) this.chooseSessionTerminalFontColor();
  }

  private onTerminalFontSizeChanged(): void {
    if (this.terminalStableWidth <= 0 || this.terminalStableHeight <= 0) return;
    // 字号变化不会触发终端容器的 onAreaChange，必须主动重算 PTY 的行列数，
    // 否则较小字号仍沿用旧列数，右侧会留下明显空白。
    this.pendingColumns = -1;
    this.pendingRows = -1;
    this.reflowOnNextResize = true;
    this.updateTerminalSize(this.terminalStableWidth,
      Math.max(1, this.terminalStableHeight - this.avoidKeyboardHeight));
  }

  private onTerminalFontFamilyChanged(): void {
    this.onTerminalFontSizeChanged();
  }

  private scrollToLatest(force: boolean = false): void {
    if (this.terminalTouching && !force) return;
    setTimeout((): void => {
      // The emulator pads renderLines() to the negotiated PTY row count. Those
      // trailing empty rows are layout cells, not real output; counting them
      // makes a three-line prompt look like a full screen and scrolls away the
      // header spacer. Base the decision on meaningful rendered text instead.
      const meaningfulText: string = this.terminalText.replace(/\s+$/, '');
      const lineCount: number = Math.max(1, meaningfulText.split('\n').length);
      const headerInset: number = this.avoidStatusBarHeight + 54;
      const bottomInset: number = this.terminalExtraKeysEnabled ? 66 : 12;
      const visibleHeight: number = Math.max(1,
        this.terminalStableHeight - this.avoidKeyboardHeight - headerInset - bottomInset);
      const outputHeight: number = lineCount * this.terminalLineHeight();
      // scrollEdge(Bottom) also consumes the header spacer when only a few
      // lines are present (especially after the IME shrinks the viewport).
      // Keep short output at the top boundary below the logo; only follow the
      // bottom once the terminal output genuinely exceeds the visible area.
      this.terminalScroller.scrollEdge(outputHeight > visibleHeight ? Edge.Bottom : Edge.Top);
    }, 0);
  }

  private displayTitle(): string {
    return this.title.length > 0 ? this.title : this.t('terminal.title');
  }

  private reconnectMessage(delayMilliseconds: number, attempt: number): string {
    const seconds: string = (delayMilliseconds / 1000).toString();
    if (this.language === LANG_EN) {
      return this.t('terminal.reconnectInPrefix') + attempt.toString() +
        this.t('terminal.reconnectInMiddle') + seconds + this.t('terminal.reconnectInSuffix');
    }
    return this.t('terminal.reconnectInPrefix') + seconds + this.t('terminal.reconnectInMiddle') +
      attempt.toString() + this.t('terminal.reconnectInSuffix');
  }

  aboutToAppear(): void {
    this.chooseSessionTerminalFontColor();
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    if (this.status.length === 0) {
      this.status = this.t('terminal.notConnected');
    }
    const params = router.getParams() as Record<string, string>;
    this.localMode = params !== undefined && params['mode'] === 'local';
    if (this.localMode) {
      this.title = this.t('localTerminal.title');
      this.status = this.t('localTerminal.starting');
      this.tabId = 'local';
      this.startPolling();
      this.startLocalShell();
      return;
    }
    this.startNetworkMonitoring();
    if (this.tabId.length > 0) {
      const existing: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
      if (existing !== undefined) {
        this.updateFromTab(existing);
        this.startPolling();
        return;
      }
    }
    let profile: ConnectionProfile | undefined = undefined;
    if (params !== undefined && params['profileId'] !== undefined) {
      profile = ProfileRepository.getWithCredentials(params['profileId']);
    }
    if (profile === undefined) {
      const list: ConnectionProfile[] = ProfileRepository.list();
      if (list.length > 0) {
        profile = list[0];
      }
    }
    if (profile !== undefined) {
      this.activeProfile = profile;
      const tab: TerminalTab = TerminalSessionManager.createTab(profile);
      this.tabId = tab.id;
      this.title = tab.title;
      this.terminalText = tab.buffer;
      this.updateFromTab(tab);
      this.startPolling();
      this.finishInitialConnection(tab.id);
    } else {
      this.terminalText = this.t('terminal.noProfile');
    }
  }

  async finishInitialConnection(tabId: string): Promise<void> {
    try {
      const updated: TerminalTab | undefined = await TerminalSessionManager.connectTab(tabId);
      if (updated === undefined) {
        return;
      }
      this.updateFromTab(updated);
      if (!updated.connected && (updated.statusCode === 1001 || updated.statusCode === 1002) &&
        updated.pendingHostKey.length > 0) {
        this.showHostKeyConfirmation(updated);
      }
    } catch (error) {
      this.status = this.t('terminal.connectTaskError');
    }
  }

  startPolling(): void {
    if (this.pollTimer < 0) {
      this.pollTimer = setInterval(() => this.pollOutput(), 120);
    }
  }

  updateFromTab(tab: TerminalTab): void {
    if (tab.buffer.length > this.consumedLength) {
      this.manualScrollBrowsing = false;
      this.emulator.consume(tab.buffer.substring(this.consumedLength));
      this.consumedLength = tab.buffer.length;
      this.terminalText = this.emulator.render();
      this.terminalLines = this.emulator.renderLines();
      this.scrollToLatest();
      const terminalTitle: string = this.emulator.getTitle();
      this.title = terminalTitle.length > 0 ? terminalTitle : tab.title;
      const responses: string = this.emulator.drainResponses();
      if (responses.length > 0) {
        this.pendingResponses += responses;
        this.flushEmulatorResponses();
      }
    }
    if (tab.connected) {
      this.cancelReconnectTimer();
      tab.reconnectAttempt = 0;
      this.status = NativeSshCore.version().indexOf('mock') >= 0 ? this.t('terminal.mockConnected') : this.t('terminal.sshReady');
      this.flushTerminalResize();
    } else {
      this.status = this.t('terminal.disconnectedPrefix') + ' [' + tab.statusCode.toString() + '] ' + tab.statusMessage;
      this.scheduleReconnect(tab);
    }
  }

  private retryable(tab: TerminalTab): boolean {
    if (!tab.everConnected || this.intentionalClose || tab.connected || tab.reconnecting) return false;
    return tab.statusCode !== 1001 && tab.statusCode !== 1002 && tab.statusCode !== 1003 &&
      tab.statusCode !== 1005 && tab.statusCode !== 1008;
  }

  private scheduleReconnect(tab: TerminalTab): void {
    if (!this.retryable(tab) || this.reconnectTimer >= 0 || this.reconnectInFlight) return;
    if (!this.networkAvailable) {
      this.status = this.t('terminal.networkPaused');
      return;
    }
    const attempt: number = tab.reconnectAttempt + 1;
    tab.reconnectAttempt = attempt;
    const exponent: number = Math.min(attempt - 1, 6);
    const delayMilliseconds: number = Math.min(5000 * Math.pow(2, exponent), 300000);
    this.status = this.reconnectMessage(delayMilliseconds, attempt);
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = -1;
      this.performReconnect();
    }, delayMilliseconds);
  }

  private cancelReconnectTimer(): void {
    if (this.reconnectTimer >= 0) {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = -1;
    }
  }

  private async performReconnect(): Promise<void> {
    if (this.intentionalClose || this.reconnectInFlight || this.tabId.length === 0) return;
    if (!this.networkAvailable) {
      this.status = this.t('terminal.networkWait');
      return;
    }
    const requestedTabId: string = this.tabId;
    const tab: TerminalTab | undefined = TerminalSessionManager.getTab(requestedTabId);
    if (tab === undefined || !this.retryable(tab)) return;
    this.reconnectInFlight = true;
    this.status = this.t('terminal.reconnectChecking');
    try {
      const updated: TerminalTab | undefined = await TerminalSessionManager.reconnectTab(requestedTabId);
      if (updated === undefined || this.tabId !== requestedTabId || this.intentionalClose) return;
      this.updateFromTab(updated);
      if (!updated.connected && (updated.statusCode === 1001 || updated.statusCode === 1002) &&
        updated.pendingHostKey.length > 0) {
        this.showHostKeyConfirmation(updated);
      }
    } catch (error) {
      const current: TerminalTab | undefined = TerminalSessionManager.getTab(requestedTabId);
      if (current !== undefined) {
        current.reconnecting = false;
        current.statusCode = 1007;
        current.statusMessage = this.t('terminal.reconnectTaskError');
        this.updateFromTab(current);
      }
    } finally {
      this.reconnectInFlight = false;
      const current: TerminalTab | undefined = TerminalSessionManager.getTab(requestedTabId);
      if (current !== undefined && !current.connected) this.scheduleReconnect(current);
    }
  }

  private reconnectNow(): void {
    const tab: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
    if (tab === undefined || !tab.everConnected || tab.statusCode === 1008) return;
    this.cancelReconnectTimer();
    tab.reconnectAttempt = 0;
    tab.reconnecting = false;
    this.performReconnect();
  }

  private canReconnectNow(): boolean {
    const tab: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
    return tab !== undefined && this.retryable(tab);
  }

  private startNetworkMonitoring(): void {
    if (this.networkObserver === undefined) {
      const observer: connection.NetConnection = connection.createNetConnection();
      observer.on('netAvailable', (_handle: connection.NetHandle) => {
        this.setNetworkAvailability(true);
      });
      observer.on('netLost', (_handle: connection.NetHandle) => {
        this.refreshNetworkAvailability();
      });
      observer.on('netUnavailable', () => {
        this.setNetworkAvailability(false);
      });
      observer.register((_error: BusinessError) => {
        this.refreshNetworkAvailability();
      });
      this.networkObserver = observer;
    }
    this.refreshNetworkAvailability();
    if (this.networkPollTimer < 0) {
      this.networkPollTimer = setInterval(() => this.refreshNetworkAvailability(), 300000);
    }
  }

  private stopNetworkMonitoring(): void {
    if (this.networkPollTimer >= 0) {
      clearInterval(this.networkPollTimer);
      this.networkPollTimer = -1;
    }
    const observer: connection.NetConnection | undefined = this.networkObserver;
    this.networkObserver = undefined;
    if (observer !== undefined) {
      observer.unregister((_error: BusinessError) => {
      });
    }
  }

  private async refreshNetworkAvailability(): Promise<void> {
    try {
      this.setNetworkAvailability(await connection.hasDefaultNet());
    } catch (error) {
      this.networkAvailable = true;
    }
  }

  private setNetworkAvailability(available: boolean): void {
    const restored: boolean = !this.networkAvailable && available;
    this.networkAvailable = available;
    const tab: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
    if (!available) {
      this.cancelReconnectTimer();
      if (tab !== undefined && this.retryable(tab)) {
        this.status = this.t('terminal.networkPaused');
      }
      return;
    }
    if (restored && tab !== undefined && this.retryable(tab)) {
      this.cancelReconnectTimer();
      tab.reconnectAttempt = 0;
      this.performReconnect();
    }
  }

  async pollOutput(): Promise<void> {
    if (this.tabId.length === 0 || this.pollInFlight) {
      return;
    }
    const requestedTabId: string = this.tabId;
    this.pollInFlight = true;
    try {
      if (this.localMode) {
        if (this.localChannelId.length > 0) {
          const result: NativeJsonResult = await NativeSshCore.readLocalShell(this.localChannelId);
          this.consumeLocalOutput(result.data);
          if (result.message === 'eof' || !result.ok) this.status = this.t('localTerminal.closed');
        }
        return;
      }
      const updated: TerminalTab | undefined = await TerminalSessionManager.poll(requestedTabId);
      if (updated !== undefined && this.tabId === requestedTabId) {
        this.updateFromTab(updated);
      }
    } catch (error) {
      if (this.tabId === requestedTabId) {
        this.status = this.t('terminal.readError');
      }
    } finally {
      this.pollInFlight = false;
    }
  }

  aboutToDisappear(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
    this.cancelReconnectTimer();
    this.stopNetworkMonitoring();
    if (this.preserveSessionOnNavigation) {
      this.preserveSessionOnNavigation = false;
      return;
    }
    if (this.tabId.length > 0) {
      this.intentionalClose = true;
      if (this.localMode && this.localChannelId.length > 0) {
        NativeSshCore.closeLocalShell(this.localChannelId);
        this.localChannelId = '';
      } else {
        TerminalSessionManager.close(this.tabId);
      }
      this.tabId = '';
    }
  }

  openSftp(): void {
    if (this.tabId.length === 0) {
      return;
    }
    this.preserveSessionOnNavigation = true;
    router.pushUrl({ url: 'pages/SftpPage', params: { tabId: this.tabId } });
  }

  showHostKeyConfirmation(tab: TerminalTab): void {
    const changed: boolean = tab.statusCode === 1002;
    AlertDialog.show({
      title: changed ? this.t('terminal.hostKeyChangedTitle') : this.t('terminal.hostKeyFirstTitle'),
      message: (changed ? this.t('terminal.hostKeyChangedMessage') + '\n\n' :
        this.t('terminal.hostKeyFirstMessage') + '\n\n') + tab.hostKeyAlgorithm + '\n' + tab.pendingHostKey,
      primaryButton: {
        value: this.t('terminal.cancelConnection'),
        action: () => {
          this.intentionalClose = true;
          this.cancelReconnectTimer();
          TerminalSessionManager.close(tab.id);
          this.status = this.t('terminal.canceledHostKey');
        }
      },
      secondaryButton: {
        value: changed ? this.t('terminal.trustReplace') : this.t('terminal.trust'),
        fontColor: changed ? '#EF4444' : '#38BDF8',
        action: () => {
          this.acceptHostKey(tab);
        }
      }
    });
  }

  async acceptHostKey(tab: TerminalTab): Promise<void> {
    const acceptedFingerprint: string = tab.pendingHostKey;
    try {
      const updated: TerminalTab | undefined = await TerminalSessionManager.confirmHostKey(tab.id,
        acceptedFingerprint);
      if (updated !== undefined) {
        this.updateFromTab(updated);
        if (updated.connected) {
          const profile: ConnectionProfile | undefined = ProfileRepository.getWithCredentials(updated.profileId);
          if (profile !== undefined) {
            profile.hostKeyFingerprint = acceptedFingerprint;
            profile.hostKeyAlgorithm = tab.hostKeyAlgorithm;
            profile.hostKeyTrustedAt = Date.now();
            ProfileRepository.save(profile);
          }
        }
      }
    } catch (error) {
      this.status = this.t('terminal.hostKeyConfirmError');
    }
  }

  async sendCommand(): Promise<void> {
    this.queueTerminalInput('\r');
    this.command = '';
  }

  private async startLocalShell(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.localChannelId = await NativeSshCore.openLocalShell(
        context.filesDir, this.pendingColumns, this.pendingRows);
      this.status = this.localChannelId.startsWith('sandbox-') ? this.t('localTerminal.sandboxReady') :
        (this.localChannelId.length > 0 ? this.t('localTerminal.ready') : this.t('localTerminal.unavailable'));
    } catch (error) {
      this.status = this.t('localTerminal.unavailable');
    }
  }

  private consumeLocalOutput(output: string): void {
    if (output.length === 0) return;
    this.manualScrollBrowsing = false;
    this.emulator.consume(output);
    this.terminalText = this.emulator.render();
    this.terminalLines = this.emulator.renderLines();
    this.scrollToLatest();
  }

  private onTerminalInputChanged(value: string): void {
    if (value.length > this.command.length) {
      this.queueTerminalInput(this.applyPendingCtrl(value.substring(this.command.length)));
    } else if (value.length < this.command.length) {
      let deletes: string = '';
      for (let index: number = value.length; index < this.command.length; index++) deletes += '\u007f';
      this.queueTerminalInput(deletes);
    }
    this.command = value;
  }

  private applyPendingCtrl(sequence: string): string {
    if ((!this.ctrlPending && !this.altPending && !this.shiftPending) || sequence.length === 0) return sequence;
    const useCtrl: boolean = this.ctrlPending;
    const useAlt: boolean = this.altPending;
    const useShift: boolean = this.shiftPending;
    this.ctrlPending = false;
    this.altPending = false;
    this.shiftPending = false;
    const first: string = sequence.substring(0, 1);
    const modifiedFirst: string = useShift ? first.toUpperCase() : first;
    const upperCode: number = modifiedFirst.toUpperCase().charCodeAt(0);
    let result: string = modifiedFirst + sequence.substring(1);
    if (useCtrl && upperCode >= 65 && upperCode <= 90) {
      result = String.fromCharCode(upperCode - 64) + sequence.substring(1);
    }
    return useAlt ? '\u001b' + result : result;
  }

  private toggleCtrl(): void {
    this.ctrlPending = !this.ctrlPending;
    this.focusTerminalInput();
  }

  private toggleAlt(): void {
    this.altPending = !this.altPending;
    this.focusTerminalInput();
  }

  private toggleShift(): void {
    this.shiftPending = !this.shiftPending;
    this.focusTerminalInput();
  }

  private queueTerminalInput(sequence: string): void {
    if (sequence.length === 0 || this.tabId.length === 0) return;
    this.pendingInput += sequence;
    this.drainTerminalInput();
  }

  private async drainTerminalInput(): Promise<void> {
    if (this.inputInFlight || this.pendingInput.length === 0) return;
    const requestedTabId: string = this.tabId;
    const sequence: string = this.pendingInput;
    this.pendingInput = '';
    this.inputInFlight = true;
    try {
      if (this.localMode) {
        if (this.localChannelId.length > 0) await NativeSshCore.writeLocalShell(this.localChannelId, sequence);
        return;
      }
      const updated: TerminalTab | undefined = await TerminalSessionManager.writeRaw(requestedTabId, sequence);
      if (updated !== undefined && this.tabId === requestedTabId) {
        this.updateFromTab(updated);
      }
    } catch (error) {
      this.status = this.t('terminal.controlError');
    } finally {
      this.inputInFlight = false;
      if (this.pendingInput.length > 0) this.drainTerminalInput();
    }
  }

  async sendControl(sequence: string): Promise<void> {
    this.queueTerminalInput(sequence);
  }

  private async flushEmulatorResponses(): Promise<void> {
    if (this.responseInFlight || this.pendingResponses.length === 0 || this.tabId.length === 0) return;
    const requestedTabId: string = this.tabId;
    const responses: string = this.pendingResponses;
    this.pendingResponses = '';
    this.responseInFlight = true;
    try {
      if (this.localMode) {
        if (this.localChannelId.length > 0) await NativeSshCore.writeLocalShell(this.localChannelId, responses);
        return;
      }
      const updated: TerminalTab | undefined = await TerminalSessionManager.writeRaw(requestedTabId, responses);
      if (updated !== undefined && this.tabId === requestedTabId) this.updateFromTab(updated);
    } catch (error) {
      this.status = this.t('terminal.responseError');
    } finally {
      this.responseInFlight = false;
      if (this.pendingResponses.length > 0) this.flushEmulatorResponses();
    }
  }

  private sendCursorKey(key: string): void {
    const prefix: string = this.emulator.isApplicationCursorKeysEnabled() ? '\u001bO' : '\u001b[';
    this.sendControl(prefix + key);
  }

  private consumeModifierCode(): number {
    const code: number = 1 + (this.shiftPending ? 1 : 0) + (this.altPending ? 2 : 0) +
      (this.ctrlPending ? 4 : 0);
    this.ctrlPending = false;
    this.altPending = false;
    this.shiftPending = false;
    return code;
  }

  private sendTerminalSpecial(key: string): void {
    const modifier: number = this.consumeModifierCode();
    const modified: boolean = modifier > 1;
    const altUsed: boolean = ((modifier - 1) & 2) !== 0;
    let sequence: string = '';
    if (key === 'Enter') sequence = '\r';
    else if (key === 'Backspace') sequence = '\u007f';
    else if (key === 'Esc') sequence = '\u001b';
    else if (key === 'Tab') sequence = modifier === 2 ? '\u001b[Z' : '\t';
    else if (key === 'Up' || key === 'Down' || key === 'Right' || key === 'Left' ||
      key === 'Home' || key === 'End') {
      let suffix: string = 'A';
      if (key === 'Down') suffix = 'B';
      else if (key === 'Right') suffix = 'C';
      else if (key === 'Left') suffix = 'D';
      else if (key === 'Home') suffix = 'H';
      else if (key === 'End') suffix = 'F';
      sequence = modified ? '\u001b[1;' + modifier.toString() + suffix :
        (this.emulator.isApplicationCursorKeysEnabled() ? '\u001bO' : '\u001b[') + suffix;
    } else if (key === 'Insert' || key === 'Delete' || key === 'PageUp' || key === 'PageDown') {
      let number: string = '2';
      if (key === 'Delete') number = '3';
      else if (key === 'PageUp') number = '5';
      else if (key === 'PageDown') number = '6';
      sequence = '\u001b[' + number + (modified ? ';' + modifier.toString() : '') + '~';
    } else if (key.substring(0, 1) === 'F') {
      const functionNumber: number = Number.parseInt(key.substring(1));
      if (functionNumber >= 1 && functionNumber <= 4) {
        const suffixes: string[] = ['P', 'Q', 'R', 'S'];
        sequence = modified ? '\u001b[1;' + modifier.toString() + suffixes[functionNumber - 1] :
          '\u001bO' + suffixes[functionNumber - 1];
      } else {
        const codes: string[] = ['15', '17', '18', '19', '20', '21', '23', '24'];
        const index: number = functionNumber - 5;
        if (index >= 0 && index < codes.length) {
          sequence = '\u001b[' + codes[index] + (modified ? ';' + modifier.toString() : '') + '~';
        }
      }
    }
    if (altUsed && (key === 'Enter' || key === 'Backspace' || key === 'Esc' || key === 'Tab') &&
      sequence.length > 0) sequence = '\u001b' + sequence;
    this.sendControl(sequence);
    if (key === 'Enter') this.command = '';
  }

  private focusTerminalInput(): void {
    const generation: number = ++this.imeWakeGeneration;
    try {
      const focusController = this.getUIContext().getFocusController();
      if (this.avoidKeyboardHeight > 0) {
        focusController.requestFocus('terminal-ime-input');
        return;
      }
      focusController.clearFocus();
      setTimeout((): void => {
        if (generation !== this.imeWakeGeneration) return;
        try {
          focusController.requestFocus('terminal-ime-input');
          setTimeout((): void => {
            if (generation !== this.imeWakeGeneration) return;
            const controller = inputMethod.getController();
            controller.showTextInput().catch(() => {});
            setTimeout((): void => {
              if (generation !== this.imeWakeGeneration) return;
              controller.showTextInput().catch(() => {});
            }, 120);
          }, 40);
        } catch (error) {
        }
      }, 20);
    } catch (error) {
    }
  }

  @Builder
  TerminalKey(label: string, action: () => void) {
    Button(label)
      .height(36)
      .padding({ left: 13, right: 13 })
      .fontSize(13)
      .fontColor(this.textPrimary())
      .backgroundColor(AppTheme.isDark(this.themeMode) ? '#C0171A1E' : '#C0F0F4FA')
      .border({ width: 1, color: AppTheme.isDark(this.themeMode) ? '#55FFFFFF' : '#70FFFFFF' })
      .borderRadius(8)
      .shadow({ radius: 5, color: AppTheme.isDark(this.themeMode) ? '#44000000' : '#18000000', offsetY: 2 })
      .focusable(false)
      .onClick(action)
  }

  private modifierActive(modifier: string): boolean {
    if (modifier === 'ctrl') return this.ctrlPending;
    if (modifier === 'alt') return this.altPending;
    return this.shiftPending;
  }

  private toggleModifier(modifier: string): void {
    if (modifier === 'ctrl') this.ctrlPending = !this.ctrlPending;
    else if (modifier === 'alt') this.altPending = !this.altPending;
    else this.shiftPending = !this.shiftPending;
    this.focusTerminalInput();
  }

  @Builder
  TerminalModifierKey(label: string, modifier: string) {
    Button(label)
      .height(36)
      .padding({ left: 13, right: 13 })
      .fontSize(13)
      .fontWeight(this.modifierActive(modifier) ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.modifierActive(modifier) ? '#071B2E' : this.textPrimary())
      .backgroundColor(this.modifierActive(modifier) ? '#E00A84FF' :
        (AppTheme.isDark(this.themeMode) ? '#C0171A1E' : '#C0F0F4FA'))
      .border({ width: this.modifierActive(modifier) ? 2 : 1,
        color: this.modifierActive(modifier) ? '#D0FFFFFF' :
          (AppTheme.isDark(this.themeMode) ? '#55FFFFFF' : '#70FFFFFF') })
      .borderRadius(8)
      .shadow({ radius: this.modifierActive(modifier) ? 8 : 5,
        color: this.modifierActive(modifier) ? '#660A84FF' :
          (AppTheme.isDark(this.themeMode) ? '#44000000' : '#18000000'), offsetY: 2 })
      .focusable(false)
      .onClick(() => this.toggleModifier(modifier))
  }

  private lineColor(): string {
    return AppTheme.isDark(this.themeMode) ? '#64748B' : '#7C8CA3';
  }

  private updateTerminalSize(width: number, height: number): void {
    if (width <= 0 || height <= 0) return;
    if (this.terminalStableWidth > 0 && Math.abs(width - this.terminalStableWidth) > this.terminalStableWidth * 0.2) {
      this.terminalStableHeight = 0;
    }
    this.terminalStableWidth = width;
    this.terminalStableHeight = Math.max(this.terminalStableHeight, height + this.avoidKeyboardHeight);
    // Keep a very small visual gutter without advertising columns that the
    // rendered Text node cannot actually fit. The terminal output itself uses
    // 2vp on each side, so PTY sizing must subtract the same 4vp.
    const usableWidth: number = Math.max(1, width - 4);
    const columns: number = Math.max(20, Math.min(300, Math.floor(usableWidth / this.measuredTerminalCellWidth())));
    const rows: number = Math.max(5, Math.min(120, Math.floor(this.terminalStableHeight /
      (this.terminalLineHeight() + 1))));
    if (columns === this.pendingColumns && rows === this.pendingRows) return;
    this.pendingColumns = columns;
    this.pendingRows = rows;
    if (this.reflowOnNextResize && !this.localMode && this.tabId.length > 0) {
      const currentTab: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
      if (currentTab !== undefined) {
        const rebuilt: TerminalEmulator = new TerminalEmulator(columns, rows);
        rebuilt.consume(currentTab.buffer);
        rebuilt.drainResponses();
        this.emulator = rebuilt;
        this.consumedLength = currentTab.buffer.length;
      } else {
        this.emulator.resize(columns, rows);
      }
    } else {
      this.emulator.resize(columns, rows);
    }
    this.reflowOnNextResize = false;
    this.terminalText = this.emulator.render();
    this.terminalLines = this.emulator.renderLines();
    this.flushTerminalResize();
  }

  private async flushTerminalResize(): Promise<void> {
    if (this.resizeInFlight || this.tabId.length === 0) return;
    if (this.localMode) {
      if (this.localChannelId.length > 0) {
        await NativeSshCore.resizeLocalShell(this.localChannelId, this.pendingColumns, this.pendingRows);
      }
      return;
    }
    const tab: TerminalTab | undefined = TerminalSessionManager.getTab(this.tabId);
    if (tab === undefined || !tab.connected ||
      (tab.cols === this.pendingColumns && tab.rows === this.pendingRows)) return;
    const requestedTabId: string = this.tabId;
    const columns: number = this.pendingColumns;
    const rows: number = this.pendingRows;
    let succeeded: boolean = false;
    this.resizeInFlight = true;
    try {
      await TerminalSessionManager.resize(requestedTabId, columns, rows);
      succeeded = true;
    } catch (error) {
      if (this.tabId === requestedTabId) this.status = this.t('terminal.resizeError');
    } finally {
      this.resizeInFlight = false;
      const current: TerminalTab | undefined = TerminalSessionManager.getTab(requestedTabId);
      if (succeeded && current !== undefined &&
        (current.cols !== this.pendingColumns || current.rows !== this.pendingRows)) {
        this.flushTerminalResize();
      }
    }
  }

  @Builder
  terminalOutput() {
    if (this.terminalLines.length === 0) {
      Text(this.terminalText)
        .width('100%')
        .textAlign(TextAlign.Start)
        .fontFamily(this.terminalFontFamily)
        .fontSize(this.terminalFontSize())
        .lineHeight(this.terminalLineHeight())
        .letterSpacing(-0.52)
        .fontColor(this.configuredTerminalForeground('#D1FAE5'))
        .copyOption(CopyOptions.LocalDevice)
    } else {
      Text() {
        ForEach(this.terminalLines, (line: TerminalRenderLine, lineIndex: number) => {
          ForEach(line.runs, (run: TerminalRenderRun) => {
            Span(run.text)
              .fontColor(run.cursor ? '#0A84FF' : this.configuredTerminalForeground(run.foreground))
              .backgroundColor(Color.Transparent)
              .fontWeight(run.bold ? FontWeight.Bold : FontWeight.Normal)
              .fontStyle(run.italic ? FontStyle.Italic : FontStyle.Normal)
              .decoration({
                type: run.underline ? TextDecorationType.Underline :
                  (run.strikeThrough ? TextDecorationType.LineThrough : TextDecorationType.None)
              })
              .opacity(run.dim ? 0.68 : 1.0)
          })
          if (lineIndex < this.terminalLines.length - 1) {
            Span('\n')
          }
        })
      }
      .width('100%')
      .textAlign(TextAlign.Start)
      .fontFamily(this.terminalFontFamily)
      .fontSize(this.terminalFontSize())
      .lineHeight(this.terminalLineHeight())
      .letterSpacing(-0.62)
      .copyOption(CopyOptions.LocalDevice)
    }
  }

  closeAndBack(): void {
    this.intentionalClose = true;
    this.cancelReconnectTimer();
    if (this.tabId.length > 0) {
      if (this.localMode && this.localChannelId.length > 0) {
        NativeSshCore.closeLocalShell(this.localChannelId);
        this.localChannelId = '';
      } else {
        TerminalSessionManager.close(this.tabId);
      }
      this.tabId = '';
    }
    router.back();
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        TextInput({ text: this.command })
          .key('terminal-ime-input')
          .width(2)
          .height(2)
          .opacity(0.01)
          .position({ x: 4, y: 4 })
          .backgroundColor(Color.Transparent)
          .fontColor(Color.Transparent)
          .caretColor(Color.Transparent)
          .defaultFocus(true)
          .focusable(true)
          .enterKeyType(EnterKeyType.Send)
          .onClick(() => this.focusTerminalInput())
          .onChange((value: string) => this.onTerminalInputChanged(value))
          .onSubmit((_enterKey: EnterKeyType, event: SubmitEvent) => {
            event.keepEditableState();
            this.sendCommand();
          })

        Scroll(this.terminalScroller) {
          Column() {
            // This spacer belongs to the scroll content instead of the Scroll
            // viewport: the resting/top boundary stays below the logo header,
            // while long terminal output can still move underneath its
            // translucent gradient when the user scrolls.
            Blank()
              .height(this.avoidStatusBarHeight + 54)
            this.terminalOutput()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 2, right: 2, top: 0,
          bottom: this.terminalExtraKeysEnabled ? 66 : 12 })
        .onTouch((event: TouchEvent) => {
          if (event.type === TouchType.Down) {
            this.terminalTouching = true;
            this.terminalTouchMoved = false;
            if (event.touches.length > 0) {
              this.terminalTouchStartX = event.touches[0].x;
              this.terminalTouchStartY = event.touches[0].y;
            }
          } else if (event.type === TouchType.Move && event.touches.length > 0) {
            const deltaX: number = Math.abs(event.touches[0].x - this.terminalTouchStartX);
            const deltaY: number = Math.abs(event.touches[0].y - this.terminalTouchStartY);
            if (deltaX > 8 || deltaY > 8) {
              this.terminalTouchMoved = true;
              this.manualScrollBrowsing = true;
            }
          } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
            this.terminalTouching = false;
            if (event.type === TouchType.Up && !this.terminalTouchMoved) this.focusTerminalInput();
          }
        })
      }
      .height('100%')
      .width('100%')
      .backgroundColor(this.shellBg())
      .onAreaChange((_oldValue, newValue) => {
        this.updateTerminalSize(Number(newValue.width), Number(newValue.height));
      })

      Column()
        .width('100%')
        .height(this.avoidStatusBarHeight + 50)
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
        .position({ x: 0, y: 0 })
        .zIndex(1)

      Column() {
        Row() {
          Button(this.t('common.close')).fontColor(AppTheme.controlText(this.themeMode))
            .backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.closeAndBack())
          Column() {
            Text(this.displayTitle())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.textPrimary())
            Text(this.status)
              .fontSize(12)
              .fontColor(AppTheme.infoText(this.themeMode))
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 12 })
          .layoutWeight(1)
          if (!this.localMode) {
            Button(this.t('terminal.sftp'))
              .fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode))
              .enabled(this.tabId.length > 0)
              .onClick(() => this.openSftp())
          }
          if (this.canReconnectNow()) {
            Button(this.t('terminal.reconnectNow')).fontColor(AppTheme.controlText(this.themeMode))
              .backgroundColor(AppTheme.controlBg(this.themeMode)).margin({ left: 6 }).onClick(() => this.reconnectNow())
          }
        }
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 8, top: 8 })
        .backgroundColor(this.headerBg())

        Blank()

        if (this.terminalExtraKeysEnabled) {
          Scroll() {
          Row({ space: 6 }) {
            this.TerminalModifierKey('Ctrl', 'ctrl')
            this.TerminalModifierKey('Alt', 'alt')
            this.TerminalModifierKey('Shift', 'shift')
            this.TerminalKey('Esc', () => this.sendTerminalSpecial('Esc'))
            this.TerminalKey('Tab', () => this.sendTerminalSpecial('Tab'))
            this.TerminalKey('Enter', () => this.sendTerminalSpecial('Enter'))
            this.TerminalKey('Backspace', () => this.sendTerminalSpecial('Backspace'))
            this.TerminalKey('Insert', () => this.sendTerminalSpecial('Insert'))
            this.TerminalKey('Delete', () => this.sendTerminalSpecial('Delete'))
            this.TerminalKey('Home', () => this.sendTerminalSpecial('Home'))
            this.TerminalKey('End', () => this.sendTerminalSpecial('End'))
            this.TerminalKey('PgUp', () => this.sendTerminalSpecial('PageUp'))
            this.TerminalKey('PgDn', () => this.sendTerminalSpecial('PageDown'))
            this.TerminalKey('←', () => this.sendTerminalSpecial('Left'))
            this.TerminalKey('↑', () => this.sendTerminalSpecial('Up'))
            this.TerminalKey('↓', () => this.sendTerminalSpecial('Down'))
            this.TerminalKey('→', () => this.sendTerminalSpecial('Right'))
            this.TerminalKey('F1', () => this.sendTerminalSpecial('F1'))
            this.TerminalKey('F2', () => this.sendTerminalSpecial('F2'))
            this.TerminalKey('F3', () => this.sendTerminalSpecial('F3'))
            this.TerminalKey('F4', () => this.sendTerminalSpecial('F4'))
            this.TerminalKey('F5', () => this.sendTerminalSpecial('F5'))
            this.TerminalKey('F6', () => this.sendTerminalSpecial('F6'))
            this.TerminalKey('F7', () => this.sendTerminalSpecial('F7'))
            this.TerminalKey('F8', () => this.sendTerminalSpecial('F8'))
            this.TerminalKey('F9', () => this.sendTerminalSpecial('F9'))
            this.TerminalKey('F10', () => this.sendTerminalSpecial('F10'))
            this.TerminalKey('F11', () => this.sendTerminalSpecial('F11'))
            this.TerminalKey('F12', () => this.sendTerminalSpecial('F12'))
          }
          .padding({ left: 10, right: 10, top: 7, bottom: 7 })
          }
          .width('100%')
          .height(54)
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .backgroundColor(Color.Transparent)
          .padding({ bottom: 4 })
        }
      }
      .width('100%')
      .height('100%')
      .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
      .hitTestBehavior(HitTestMode.Transparent)
      .zIndex(2)
    }
    .height('100%')
    .width('100%')
    .backgroundColor(this.shellBg())
  }
}
