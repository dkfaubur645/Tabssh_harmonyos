import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import common from '@ohos.app.ability.common';
import socket from '@ohos.net.socket';
import connection from '@ohos.net.connection';
import http from '@ohos.net.http';
import { createIconColorFilter } from '../common/IconUtils';
import { AppTheme } from '../common/AppTheme';
import { EFFECTIVE_THEME_KEY, LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { ProfileRepository } from '../common/storage/ProfileRepository';
import { ConnectionProfile } from '../common/models/ConnectionProfile';
import { NativeJsonResult, NativeSshCore } from '../common/native/NativeSshCore';
import util from '@ohos.util';
import { scanBarcode, scanCore, generateBarcode, detectBarcode, customScan } from '@kit.ScanKit';
import image from '@ohos.multimedia.image';
import { componentSnapshot } from '@kit.ArkUI';
import abilityAccessCtrl, { Permissions, PermissionRequestResult } from '@ohos.abilityAccessCtrl';
import { BusinessError } from '@ohos.base';

interface ToolboxItem {
  titleKey: string;
  subtitleKey: string;
  category: string;
  icon: Resource;
  color: string;
  bgColor: string;
}

interface ParsedEndpoint {
  host: string;
  ports: number[];
}

interface TcpProbeResult {
  host: string;
  address: string;
  port: number;
  ok: boolean;
  elapsedMs: number;
  detail: string;
}

interface Ipv4Link {
  address: string;
  prefixLength: number;
}

interface QrMatrixResult {
  version: number;
  size: number;
  dataCodewords: number;
  eccCodewords: number;
  lines: string[];
}

interface QrVisualCell {
  key: string;
  dark: boolean;
}

interface QrVisualRow {
  key: string;
  cells: QrVisualCell[];
}

interface TopologyNode {
  key: string;
  title: string;
  detail: string;
  color: string;
}

interface PortVisualResult {
  key: string;
  port: number;
  open: boolean;
  elapsedMs: number;
}

@Entry
@Component
struct ToolboxPage {
  @State keyword: string = '';
  @State selectedCategory: string = 'all';
  @State activeToolKey: string = '';
  @State toolInput: string = '';
  @State toolOutput: string = '';
  @State qrRows: QrVisualRow[] = [];
  @State qrSvgText: string = '';
  @State qrExporting: boolean = false;
  @State qrTemplateMode: string = 'text';
  @State qrContactName: string = '';
  @State qrContactPhone: string = '';
  @State qrEmailAddress: string = '';
  @State qrEmailSubject: string = '';
  @State qrEmailBody: string = '';
  @State qrSmsPhone: string = '';
  @State qrSmsBody: string = '';
  @State qrWifiName: string = '';
  @State qrWifiPassword: string = '';
  @State qrWebsiteUrl: string = '';
  @State codeMode: string = 'qr';
  @State qrCorrection: string = 'M';
  @State qrStyle: string = 'square';
  @State qrLogo: string = 'none';
  @State qrLogoUri: string = '';
  @State qrColorMode: string = 'colorful';
  @State qrOptionRevision: number = 0;
  @State generatedCodeImage: image.PixelMap | undefined = undefined;
  @State scanMode: string = 'auto';
  @State scanCameraActive: boolean = false;
  @State scanCameraStarting: boolean = false;
  @State nginxIncludeText: string = '';
  @State nginxIncludeSummary: string = '';
  @State nginxImporting: boolean = false;
  @State unitMode: string = 'm_ft';
  @State networkInFlight: boolean = false;
  @State topologyNodes: TopologyNode[] = [];
  @State topologyGateway: string = '';
  @State topologyInterface: string = '';
  @State portVisualResults: PortVisualResult[] = [];
  @State speedKbps: number = 0;
  @State speedElapsedMs: number = 0;
  @State speedBytes: number = 0;
  @State speedPingMs: number = 0;
  @State speedJitterMs: number = 0;
  @State speedDownloadMbps: number = 0;
  @State speedUploadMbps: number = 0;
  @State speedProgress: number = 0;
  @State showToolDetails: boolean = false;
  @State debugAddress: string = '';
  @State debugRunning: boolean = false;
  @State debugClientCount: number = 0;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink(EFFECTIVE_THEME_KEY) effectiveTheme: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  private readonly accentColor: string = '#0A84FF';
  private readonly base64Chars: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  private readonly categories: string[] = ['all', 'network', 'system', 'develop'];
  private readonly debugPort: number = 8022;
  private readonly debugToken: string = (100000 + Math.floor(Math.random() * 900000)).toString();
  private readonly decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
  private debugServer: socket.TCPSocketServer | undefined = undefined;
  private scanSurfaceController: XComponentController = new XComponentController();
  private readonly tools: ToolboxItem[] = [
    { titleKey: 'toolbox.topology', subtitleKey: 'toolbox.topologySub', category: 'network', icon: $rawfile('settings_network.svg'), color: '#8B5CF6', bgColor: '#F3E8FF' },
    { titleKey: 'toolbox.speed', subtitleKey: 'toolbox.speedSub', category: 'network', icon: $rawfile('iconoir_dashboard_speed.svg'), color: '#EF4444', bgColor: '#FFE4E6' },
    { titleKey: 'toolbox.nginx', subtitleKey: 'toolbox.nginxSub', category: 'network', icon: $rawfile('iconoir_server_connection.svg'), color: '#F97316', bgColor: '#FFEDD5' },
    { titleKey: 'toolbox.ipInfo', subtitleKey: 'toolbox.ipInfoSub', category: 'network', icon: $rawfile('iconoir_ip_address_tag.svg'), color: '#0EA5E9', bgColor: '#E0F2FE' },
    { titleKey: 'toolbox.ping', subtitleKey: 'toolbox.pingSub', category: 'network', icon: $rawfile('iconoir_network_reverse.svg'), color: '#10B981', bgColor: '#D1FAE5' },
    { titleKey: 'toolbox.portScan', subtitleKey: 'toolbox.portScanSub', category: 'network', icon: $rawfile('iconoir_antenna.svg'), color: '#7C3AED', bgColor: '#EDE9FE' },
    { titleKey: 'toolbox.systemInfo', subtitleKey: 'toolbox.systemInfoSub', category: 'system', icon: $rawfile('settings_info.svg'), color: '#0A84FF', bgColor: '#DBEAFE' },
    { titleKey: 'toolbox.storage', subtitleKey: 'toolbox.storageSub', category: 'system', icon: $rawfile('iconoir_hard_drive.svg'), color: '#22C55E', bgColor: '#DCFCE7' },
    { titleKey: 'toolbox.audit', subtitleKey: 'toolbox.auditSub', category: 'system', icon: $rawfile('iconoir_clipboard_check.svg'), color: '#F59E0B', bgColor: '#FEF3C7' },
    { titleKey: 'toolbox.json', subtitleKey: 'toolbox.jsonSub', category: 'develop', icon: $rawfile('iconoir_code_brackets.svg'), color: '#4661E6', bgColor: '#E0E7FF' },
    { titleKey: 'toolbox.encode', subtitleKey: 'toolbox.encodeSub', category: 'develop', icon: $rawfile('iconoir_data_transfer_both.svg'), color: '#7C3AED', bgColor: '#EDE9FE' },
    { titleKey: 'toolbox.qr', subtitleKey: 'toolbox.qrSub', category: 'develop', icon: $rawfile('iconoir_qr_code.svg'), color: '#10B981', bgColor: '#D1FAE5' },
    { titleKey: 'toolbox.scanQr', subtitleKey: 'toolbox.scanQrSub', category: 'develop', icon: $rawfile('iconoir_scan_qr_code.svg'), color: '#0284C7', bgColor: '#E0F2FE' },
    { titleKey: 'toolbox.color', subtitleKey: 'toolbox.colorSub', category: 'develop', icon: $rawfile('iconoir_color_filter.svg'), color: '#E11D48', bgColor: '#FCE7F3' },
    { titleKey: 'toolbox.text', subtitleKey: 'toolbox.textSub', category: 'develop', icon: $rawfile('iconoir_page_edit.svg'), color: '#3347A8', bgColor: '#E0E7FF' },
    { titleKey: 'toolbox.unit', subtitleKey: 'toolbox.unitSub', category: 'develop', icon: $rawfile('iconoir_ruler.svg'), color: '#EA580C', bgColor: '#FFEDD5' }
  ];

  aboutToAppear(): void {
    this.startDebugServer();
    const rawParams: Object = router.getParams();
    if (rawParams === undefined || rawParams === null) return;
    const params = rawParams as Record<string, string>;
    const requestedKey: string = params['openToolKey'] || '';
    if (requestedKey.length === 0) return;
    const item: ToolboxItem | undefined = this.tools.find((candidate: ToolboxItem) =>
      candidate.titleKey === requestedKey);
    if (item === undefined) return;
    this.openTool(item);
    if (params['autoRun'] === 'true' && requestedKey === 'toolbox.topology') {
      setTimeout((): void => {
        this.discoverSubnet();
      }, 120);
    }
  }

  aboutToDisappear(): void {
    this.stopDebugServer();
    this.stopCameraScan();
  }

  onBackPress(): boolean {
    if (this.activeToolKey.length > 0) {
      this.closeTool();
      return true;
    }
    return false;
  }

  private async attachDebugClient(client: socket.TCPSocketConnection): Promise<void> {
    let authenticated: boolean = false;
    let channelId: string = '';
    let pending: string = '';
    let closed: boolean = false;
    let polling: boolean = false;
    this.debugClientCount++;
    const pollTimer: number = setInterval(async (): Promise<void> => {
      if (closed || channelId.length === 0 || polling) return;
      polling = true;
      try {
        const result: NativeJsonResult = await NativeSshCore.readLocalShell(channelId);
        if (result.data.length > 0) await client.send({ data: result.data });
      } catch (error) {
      } finally {
        polling = false;
      }
    }, 120);
    const closeClient = (): void => {
      if (closed) return;
      closed = true;
      clearInterval(pollTimer);
      this.debugClientCount = Math.max(0, this.debugClientCount - 1);
      if (channelId.length > 0) NativeSshCore.closeLocalShell(channelId);
    };
    client.on('close', closeClient);
    client.on('error', closeClient);
    client.on('message', async (info: socket.SocketMessageInfo): Promise<void> => {
      pending += this.decoder.decode(new Uint8Array(info.message), { stream: false });
      if (!authenticated) {
        const newline: number = pending.search(/[\r\n]/);
        if (newline < 0) return;
        const supplied: string = pending.substring(0, newline).trim();
        pending = pending.substring(newline + 1).replace(/^\n/, '');
        if (supplied !== this.debugToken) {
          await client.send({ data: '\r\nAccess denied.\r\n' });
          try { await client.close(); } catch (error) {}
          return;
        }
        authenticated = true;
        const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
        channelId = await NativeSshCore.openLocalShell(context.filesDir, 100, 32);
        await client.send({ data: '\r\nAuthenticated. Type appinfo or help.\r\n' });
        const initial: NativeJsonResult = await NativeSshCore.readLocalShell(channelId);
        if (initial.data.length > 0) await client.send({ data: initial.data });
      }
      if (authenticated && pending.length > 0 && channelId.length > 0) {
        const input: string = pending;
        pending = '';
        await NativeSshCore.writeLocalShell(channelId, input);
      }
    });
    await client.send({ data: 'OpenTabSSH remote sandbox console\r\nAccess token: ' });
  }

  private async startDebugServer(): Promise<void> {
    if (this.debugServer !== undefined) return;
    try {
      const server: socket.TCPSocketServer = socket.constructTCPSocketServerInstance();
      server.on('connect', (client: socket.TCPSocketConnection) => this.attachDebugClient(client));
      await server.listen({ address: '0.0.0.0', port: this.debugPort, family: 1 });
      this.debugServer = server;
      this.debugRunning = true;
      const net: connection.NetHandle = await connection.getDefaultNet();
      const props = await connection.getConnectionProperties(net);
      for (let index: number = 0; index < props.linkAddresses.length; index++) {
        const address: string = props.linkAddresses[index].address.address;
        if (/^\d+\.\d+\.\d+\.\d+$/.test(address) && address !== '127.0.0.1') {
          this.debugAddress = address + ':' + this.debugPort.toString();
          break;
        }
      }
    } catch (error) {
      this.debugRunning = false;
      this.debugAddress = '';
    }
  }

  private async stopDebugServer(): Promise<void> {
    const server: socket.TCPSocketServer | undefined = this.debugServer;
    this.debugServer = undefined;
    this.debugRunning = false;
    if (server !== undefined) {
      try { await server.close(); } catch (error) {}
    }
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
    this.effectiveTheme;
    return AppTheme.pageBg(this.themeMode);
  }

  private cardBg(): string {
    this.effectiveTheme;
    return AppTheme.cardBg(this.themeMode);
  }

  private elevatedBg(): string {
    this.effectiveTheme;
    return AppTheme.elevatedBg(this.themeMode);
  }

  private chipBg(): string {
    return AppTheme.chipBg(this.themeMode);
  }

  private buttonSoftBg(): string {
    return AppTheme.controlBg(this.themeMode);
  }

  private categoryTitle(category: string): string {
    if (category === 'network') {
      return this.t('toolbox.network');
    }
    if (category === 'system') {
      return this.t('toolbox.systemCategory');
    }
    if (category === 'develop') {
      return this.t('toolbox.develop');
    }
    return this.t('common.all');
  }

  private categoryMenu(): MenuElement[] {
    return this.categories.map((category: string): MenuElement => {
      return {
        value: this.categoryTitle(category),
        action: (): void => {
          this.selectedCategory = category;
        }
      };
    });
  }

  private qrCorrectionMenu(): MenuElement[] {
    return ['L', 'M', 'Q', 'H'].map((value: string): MenuElement => ({
      value: value + (value === 'L' ? ' 7%' : value === 'M' ? ' 15%' : value === 'Q' ? ' 25%' : ' 30%'),
      action: (): void => { this.qrCorrection = value; this.qrOptionRevision++; this.regenerateCode(); }
    }));
  }

  private qrTemplateMenu(): MenuElement[] {
    return ['text', 'contact', 'email', 'sms', 'wifi', 'website'].map((value: string): MenuElement => ({
      value: this.qrTemplateLabel(value), action: (): void => { this.applyQrTemplate(value); this.qrOptionRevision++; }
    }));
  }

  private qrTemplateLabel(value: string): string {
    return this.t('toolbox.qr' + value.substring(0, 1).toUpperCase() + value.substring(1));
  }

  private qrStyleMenu(): MenuElement[] {
    return ['square', 'pixel', 'dot'].map((value: string): MenuElement => ({
      value: this.qrStyleLabel(value), action: (): void => { this.qrStyle = value; this.qrOptionRevision++; this.regenerateCode(); }
    }));
  }

  private qrLogoMenu(): MenuElement[] {
    return [
      { value: this.qrLogoLabel('none'), action: (): void => {
        this.qrLogo = 'none'; this.qrLogoUri = ''; this.qrOptionRevision++; this.regenerateCode();
      } },
      { value: this.qrLogoLabel('import'), action: (): void => { this.importQrLogo(); } }
    ];
  }

  private qrColorMenu(): MenuElement[] {
    return ['colorful', 'blue', 'purple', 'green', 'orange', 'black'].map((value: string): MenuElement => ({
      value: this.qrColorLabel(value), action: (): void => { this.qrColorMode = value; this.qrOptionRevision++; this.regenerateCode(); }
    }));
  }

  private qrStyleLabel(value: string): string {
    if (value === 'pixel') return this.t('toolbox.qrStylePixel');
    if (value === 'dot') return this.t('toolbox.qrStyleDot');
    return this.t('toolbox.qrStyleSquare');
  }

  private qrLogoLabel(value: string): string {
    if (value === 'import') return this.t('toolbox.qrLogoImport');
    return this.t('toolbox.qrLogoNone');
  }

  private async importQrLogo(): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const photoPicker: picker.PhotoViewPicker = new picker.PhotoViewPicker(context);
      const result: picker.PhotoSelectResult = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (result.photoUris.length > 0) {
        this.qrLogoUri = result.photoUris[0];
        this.qrLogo = 'import';
        this.qrOptionRevision++;
        this.regenerateCode();
      }
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    }
  }

  private qrColorLabel(value: string): string {
    return this.t('toolbox.qrColor' + value.substring(0, 1).toUpperCase() + value.substring(1));
  }

  private regenerateCode(): void {
    if (this.generatedCodeImage !== undefined || this.qrFormPayload().length > 0) this.generateVisualCode();
  }

  private toolShortTitle(item: ToolboxItem): string {
    if (item.titleKey === 'toolbox.nginx') return this.language === LANG_ZH ? '配置分析' : 'Nginx';
    if (item.titleKey === 'toolbox.qr') return this.language === LANG_ZH ? '二维码' : 'QR';
    const title: string = this.t(item.titleKey).replace(/\s+/g, '');
    return title.length > 4 ? title.substring(0, 4) : title;
  }

  private filteredTools(category: string): ToolboxItem[] {
    const keyword: string = this.keyword.trim().toLowerCase();
    return this.tools.filter((item: ToolboxItem) => {
      const categoryMatched: boolean = category === 'all' || item.category === category;
      if (!categoryMatched) {
        return false;
      }
      if (keyword.length === 0) {
        return true;
      }
      const title: string = this.t(item.titleKey).toLowerCase();
      const subtitle: string = this.t(item.subtitleKey).toLowerCase();
      return title.includes(keyword) || subtitle.includes(keyword);
    });
  }

  private defaultInputFor(toolKey: string): string {
    if (toolKey === 'toolbox.json') {
      return '{"name":"OpenTabSsh","port":22,"tags":["ssh","ohos"]}';
    }
    if (toolKey === 'toolbox.encode') {
      return 'OpenTabSsh HarmonyOS';
    }
    if (toolKey === 'toolbox.text') {
      return 'OpenTabSsh HarmonyOS\nSSH, SFTP, Terminal';
    }
    if (toolKey === 'toolbox.color') {
      return '#0A84FF';
    }
    if (toolKey === 'toolbox.unit') {
      return '1';
    }
    if (toolKey === 'toolbox.speed') {
      return 'https://speed.cloudflare.com';
    }
    if (toolKey === 'toolbox.nginx') {
      return 'upstream app { server 10.0.0.2:8080; }\nset $target http://app;\ninclude conf.d/*.conf;\nserver { listen 80; server_name example.com; location / { proxy_pass $target; } }';
    }
    if (toolKey === 'toolbox.ping') {
      return 'www.example.com 443';
    }
    if (toolKey === 'toolbox.portScan') {
      return '127.0.0.1 22,80,443';
    }
    if (toolKey === 'toolbox.qr') {
      return 'ssh://user@example.com:22';
    }
    return '';
  }

  private openTool(item: ToolboxItem): void {
    if (item.titleKey === 'toolbox.audit') {
      router.pushUrl({ url: 'pages/AuditLogPage' });
      return;
    }

    this.activeToolKey = item.titleKey;
    this.toolInput = this.defaultInputFor(item.titleKey);
    this.toolOutput = '';
    this.qrRows = [];
    this.qrSvgText = '';
    this.nginxIncludeText = '';
    this.nginxIncludeSummary = '';
    this.topologyNodes = [];
    this.portVisualResults = [];
    this.speedKbps = 0;
    this.speedElapsedMs = 0;
    this.speedBytes = 0;
    this.speedPingMs = 0;
    this.speedJitterMs = 0;
    this.speedDownloadMbps = 0;
    this.speedUploadMbps = 0;
    this.speedProgress = 0;
    this.showToolDetails = false;
    if (item.titleKey === 'toolbox.json') {
      this.formatJson(true);
    } else if (item.titleKey === 'toolbox.encode') {
      this.convertBase64(true);
    } else if (item.titleKey === 'toolbox.text') {
      this.analyzeText();
    } else if (item.titleKey === 'toolbox.color') {
      this.convertColor();
    } else if (item.titleKey === 'toolbox.unit') {
      this.convertUnit('m_ft');
    } else if (item.titleKey === 'toolbox.systemInfo') {
      this.showSystemInfo();
    } else if (item.titleKey === 'toolbox.storage') {
      this.showStorageInfo();
    } else if (item.titleKey === 'toolbox.ipInfo') {
      this.showIpInfo();
    } else if (item.titleKey === 'toolbox.topology') {
      this.showTopologySummary();
    } else if (item.titleKey === 'toolbox.nginx') {
      this.analyzeNginxConfig();
    } else if (item.titleKey === 'toolbox.speed') {
      this.toolOutput = this.t('toolbox.speedReady');
    } else if (item.titleKey === 'toolbox.ping') {
      this.toolOutput = this.t('toolbox.tcpProbeReady');
    } else if (item.titleKey === 'toolbox.portScan') {
      this.toolOutput = this.t('toolbox.portScanReady');
    } else if (item.titleKey === 'toolbox.qr') {
      this.generatedCodeImage = undefined;
      this.toolOutput = this.t('toolbox.qrFormHint');
    } else if (item.titleKey === 'toolbox.scanQr') {
      this.toolOutput = this.t('toolbox.scanQrReady');
    }
  }

  private closeTool(): void {
    this.stopCameraScan();
    this.activeToolKey = '';
    this.toolInput = '';
    this.toolOutput = '';
    this.qrRows = [];
    this.qrSvgText = '';
    this.nginxIncludeText = '';
    this.nginxIncludeSummary = '';
    this.topologyNodes = [];
    this.portVisualResults = [];
    this.showToolDetails = false;
  }

  private applyQrTemplate(mode: string): void {
    this.qrTemplateMode = mode;
    this.generatedCodeImage = undefined;
    if (mode === 'contact') {
      this.qrContactName = '';
      this.qrContactPhone = '';
    } else if (mode === 'email') {
      this.qrEmailAddress = '';
      this.qrEmailSubject = '';
      this.qrEmailBody = '';
    } else if (mode === 'sms') {
      this.qrSmsPhone = '';
      this.qrSmsBody = '';
    } else if (mode === 'wifi') {
      this.qrWifiName = '';
      this.qrWifiPassword = '';
    } else if (mode === 'website') {
      this.qrWebsiteUrl = '';
    } else {
      this.toolInput = '';
    }
    this.qrRows = [];
    this.qrSvgText = '';
    this.toolOutput = this.t('toolbox.qrFormHint');
  }

  private escapeQrField(value: string): string {
    return value.replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/:/g, '\\:').replace(/,/g, '\\,');
  }

  private qrFormPayload(): string {
    if (this.qrTemplateMode === 'contact') {
      if (this.qrContactName.trim().length === 0 || this.qrContactPhone.trim().length === 0) return '';
      return 'MECARD:N:' + this.escapeQrField(this.qrContactName.trim()) + ';TEL:' +
        this.escapeQrField(this.qrContactPhone.trim()) + ';;';
    }
    if (this.qrTemplateMode === 'email') {
      if (this.qrEmailAddress.trim().length === 0) return '';
      return 'mailto:' + this.qrEmailAddress.trim() + '?subject=' + encodeURIComponent(this.qrEmailSubject) +
        '&body=' + encodeURIComponent(this.qrEmailBody);
    }
    if (this.qrTemplateMode === 'sms') {
      if (this.qrSmsPhone.trim().length === 0) return '';
      return 'SMSTO:' + this.escapeQrField(this.qrSmsPhone.trim()) + ':' + this.escapeQrField(this.qrSmsBody);
    }
    if (this.qrTemplateMode === 'wifi') {
      if (this.qrWifiName.trim().length === 0) return '';
      return 'WIFI:T:WPA;S:' + this.escapeQrField(this.qrWifiName.trim()) + ';P:' +
        this.escapeQrField(this.qrWifiPassword) + ';;';
    }
    if (this.qrTemplateMode === 'website') return this.qrWebsiteUrl.trim();
    return this.toolInput.trim();
  }

  private qrValidationError(): string {
    const phonePattern: RegExp = /^[+0-9() .-]+$/;
    const controlPattern: RegExp = /[\u0000-\u001F\u007F]/;
    if (this.qrTemplateMode === 'contact') {
      const name: string = this.qrContactName.trim();
      const phone: string = this.qrContactPhone.trim();
      if (name.length === 0 || phone.length === 0) return this.t('toolbox.qrRequiredError');
      if (name.length > 80 || controlPattern.test(name)) return this.t('toolbox.qrNameError');
      if (!phonePattern.test(phone) || phone.replace(/\D/g, '').length < 5 ||
        phone.replace(/\D/g, '').length > 20) return this.t('toolbox.qrPhoneError');
    } else if (this.qrTemplateMode === 'email') {
      const email: string = this.qrEmailAddress.trim();
      if (email.length === 0) return this.t('toolbox.qrRequiredError');
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return this.t('toolbox.qrEmailError');
    } else if (this.qrTemplateMode === 'sms') {
      const phone: string = this.qrSmsPhone.trim();
      if (phone.length === 0) return this.t('toolbox.qrRequiredError');
      if (!phonePattern.test(phone) || phone.replace(/\D/g, '').length < 5 ||
        phone.replace(/\D/g, '').length > 20) return this.t('toolbox.qrPhoneError');
      if (controlPattern.test(this.qrSmsBody)) return this.t('toolbox.qrContentError');
    } else if (this.qrTemplateMode === 'wifi') {
      const name: string = this.qrWifiName.trim();
      if (name.length === 0) return this.t('toolbox.qrRequiredError');
      if (name.length > 32 || controlPattern.test(name)) return this.t('toolbox.qrWifiNameError');
      if (this.qrWifiPassword.length < 8 || this.qrWifiPassword.length > 63) return this.t('toolbox.qrWifiPasswordError');
    } else if (this.qrTemplateMode === 'website') {
      const website: string = this.qrWebsiteUrl.trim();
      if (website.length === 0) return this.t('toolbox.qrRequiredError');
      if (!/^https?:\/\/[^\s.]+(?:\.[^\s.]+)+(?:[^\s]*)$/i.test(website)) return this.t('toolbox.qrWebsiteError');
    } else {
      const text: string = this.toolInput.trim();
      if (text.length === 0) return this.t('toolbox.qrRequiredError');
      if (controlPattern.test(text)) return this.t('toolbox.qrContentError');
    }
    return '';
  }

  private qrContentType(value: string): string {
    const normalized: string = value.trim().toLowerCase();
    if (normalized.startsWith('mecard:') || normalized.startsWith('begin:vcard')) return this.t('toolbox.qrContact');
    if (normalized.startsWith('mailto:')) return this.t('toolbox.qrEmail');
    if (normalized.startsWith('smsto:') || normalized.startsWith('sms:')) return this.t('toolbox.qrSms');
    if (normalized.startsWith('wifi:')) return this.t('toolbox.qrWifi');
    if (normalized.startsWith('http://') || normalized.startsWith('https://')) return this.t('toolbox.qrWebsite');
    return this.t('toolbox.qrText');
  }

  private scanTypes(): scanCore.ScanType[] {
    return this.scanMode === 'qr' ? [scanCore.ScanType.QR_CODE] :
      (this.scanMode === 'barcode' ? [scanCore.ScanType.CODE128_CODE, scanCore.ScanType.CODE39_CODE,
        scanCore.ScanType.CODE93_CODE, scanCore.ScanType.EAN8_CODE, scanCore.ScanType.EAN13_CODE,
        scanCore.ScanType.UPC_A_CODE, scanCore.ScanType.UPC_E_CODE, scanCore.ScanType.CODABAR_CODE] : []);
  }

  private async scanAndParseQr(): Promise<void> {
    if (this.scanCameraActive || this.scanCameraStarting) return;
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const permissionResult: PermissionRequestResult = await manager.requestPermissionsFromUser(context,
        ['ohos.permission.CAMERA' as Permissions]);
      if (permissionResult.authResults.length === 0 || permissionResult.authResults[0] !== 0) {
        this.toolOutput = this.t('toolbox.scanQrFailed') + 'Camera permission denied';
        return;
      }
      this.scanCameraActive = true;
    } catch (error) {
      const message: string = this.errorMessage(error as Error);
      if (message.length > 0) this.toolOutput = this.t('toolbox.scanQrFailed') + message;
    }
  }

  private startCameraSurface(surfaceId: string): void {
    if (!this.scanCameraActive || this.scanCameraStarting) return;
    this.scanCameraStarting = true;
    try {
      const scanTypes: scanCore.ScanType[] = this.scanTypes();
      customScan.init(scanTypes.length > 0 ? { scanTypes: scanTypes } : {});
      customScan.start({ width: 360, height: 440, surfaceId: surfaceId },
        (error: BusinessError, results: Array<scanBarcode.ScanResult>): void => {
          this.scanCameraStarting = false;
          if (error !== undefined && error !== null) {
            this.toolOutput = this.t('toolbox.scanQrFailed') + error.message;
            this.stopCameraScan();
            return;
          }
          if (results.length === 0) return;
          const value: string = results[0].originalValue === undefined ? '' : results[0].originalValue.trim();
          if (value.length === 0) return;
          this.toolInput = value;
          this.toolOutput = this.t('toolbox.qrParsedType') + this.qrContentType(value) + '\n' +
            this.t('toolbox.qrParsedContent') + value;
          this.stopCameraScan();
        });
    } catch (error) {
      this.scanCameraStarting = false;
      this.toolOutput = this.t('toolbox.scanQrFailed') + this.errorMessage(error as Error);
      this.stopCameraScan();
    }
  }

  private async stopCameraScan(): Promise<void> {
    if (!this.scanCameraActive && !this.scanCameraStarting) return;
    this.scanCameraActive = false;
    this.scanCameraStarting = false;
    try { await customScan.stop(); } catch (error) {}
    try { await customScan.release(); } catch (error) {}
  }

  private async importCodeImage(): Promise<void> {
    try {
      const photoPicker: picker.PhotoViewPicker = new picker.PhotoViewPicker();
      const result: picker.PhotoSelectResult = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (result.photoUris.length === 0) return;
      const decoded: scanBarcode.ScanResult[] = await detectBarcode.decode({ uri: result.photoUris[0] });
      if (decoded.length === 0) {
        this.toolOutput = this.t('toolbox.scanImageEmpty');
        return;
      }
      this.toolInput = decoded[0].originalValue;
      this.toolOutput = this.t('toolbox.qrParsedType') + this.qrContentType(decoded[0].originalValue) + '\n' +
        this.t('toolbox.qrParsedContent') + decoded[0].originalValue;
    } catch (error) {
      this.toolOutput = this.t('toolbox.scanQrFailed') + this.errorMessage(error as Error);
    }
  }

  private errorMessage(error: Error): string {
    if (error.message !== undefined && error.message.length > 0) {
      return error.message;
    }
    return this.t('toolbox.errorUnknown');
  }

  private formatJson(pretty: boolean): void {
    try {
      const parsed: Object = JSON.parse(this.toolInput) as Object;
      this.toolOutput = JSON.stringify(parsed, null, pretty ? 2 : 0);
    } catch (error) {
      this.toolOutput = this.t('toolbox.jsonError') + this.errorMessage(error as Error);
    }
  }

  private utf8Bytes(text: string): number[] {
    const bytes: number[] = [];
    for (let i = 0; i < text.length; i++) {
      let code: number = text.charCodeAt(i);
      if (code >= 0xD800 && code <= 0xDBFF && i + 1 < text.length) {
        const next: number = text.charCodeAt(i + 1);
        if (next >= 0xDC00 && next <= 0xDFFF) {
          code = 0x10000 + ((code - 0xD800) << 10) + (next - 0xDC00);
          i++;
        }
      }
      if (code <= 0x7F) {
        bytes.push(code);
      } else if (code <= 0x7FF) {
        bytes.push(0xC0 | (code >> 6));
        bytes.push(0x80 | (code & 0x3F));
      } else if (code <= 0xFFFF) {
        bytes.push(0xE0 | (code >> 12));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      } else {
        bytes.push(0xF0 | (code >> 18));
        bytes.push(0x80 | ((code >> 12) & 0x3F));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      }
    }
    return bytes;
  }

  private textFromUtf8(bytes: number[]): string {
    let result: string = '';
    let i: number = 0;
    while (i < bytes.length) {
      const first: number = bytes[i++];
      if (first < 0x80) {
        result += String.fromCharCode(first);
      } else if ((first & 0xE0) === 0xC0 && i < bytes.length) {
        const second: number = bytes[i++];
        result += String.fromCharCode(((first & 0x1F) << 6) | (second & 0x3F));
      } else if ((first & 0xF0) === 0xE0 && i + 1 < bytes.length) {
        const second: number = bytes[i++];
        const third: number = bytes[i++];
        result += String.fromCharCode(((first & 0x0F) << 12) | ((second & 0x3F) << 6) | (third & 0x3F));
      } else if ((first & 0xF8) === 0xF0 && i + 2 < bytes.length) {
        const second: number = bytes[i++];
        const third: number = bytes[i++];
        const fourth: number = bytes[i++];
        const code: number = ((first & 0x07) << 18) | ((second & 0x3F) << 12) |
          ((third & 0x3F) << 6) | (fourth & 0x3F);
        const shifted: number = code - 0x10000;
        result += String.fromCharCode(0xD800 + (shifted >> 10), 0xDC00 + (shifted & 0x3FF));
      }
    }
    return result;
  }

  private base64Encode(text: string): string {
    const bytes: number[] = this.utf8Bytes(text);
    let output: string = '';
    for (let i = 0; i < bytes.length; i += 3) {
      const b1: number = bytes[i];
      const b2: number = i + 1 < bytes.length ? bytes[i + 1] : 0;
      const b3: number = i + 2 < bytes.length ? bytes[i + 2] : 0;
      output += this.base64Chars.charAt(b1 >> 2);
      output += this.base64Chars.charAt(((b1 & 0x03) << 4) | (b2 >> 4));
      output += i + 1 < bytes.length ? this.base64Chars.charAt(((b2 & 0x0F) << 2) | (b3 >> 6)) : '=';
      output += i + 2 < bytes.length ? this.base64Chars.charAt(b3 & 0x3F) : '=';
    }
    return output;
  }

  private base64Decode(text: string): string {
    const clean: string = text.replace(/[^A-Za-z0-9+/=]/g, '');
    const bytes: number[] = [];
    for (let i = 0; i < clean.length; i += 4) {
      const c1: number = this.base64Chars.indexOf(clean.charAt(i));
      const c2: number = this.base64Chars.indexOf(clean.charAt(i + 1));
      const c3: number = clean.charAt(i + 2) === '=' ? -1 : this.base64Chars.indexOf(clean.charAt(i + 2));
      const c4: number = clean.charAt(i + 3) === '=' ? -1 : this.base64Chars.indexOf(clean.charAt(i + 3));
      if (c1 < 0 || c2 < 0) {
        throw new Error(this.t('toolbox.base64Error'));
      }
      bytes.push((c1 << 2) | (c2 >> 4));
      if (c3 >= 0) {
        bytes.push(((c2 & 0x0F) << 4) | (c3 >> 2));
      }
      if (c3 >= 0 && c4 >= 0) {
        bytes.push(((c3 & 0x03) << 6) | c4);
      }
    }
    return this.textFromUtf8(bytes);
  }

  private convertBase64(encode: boolean): void {
    try {
      this.toolOutput = encode ? this.base64Encode(this.toolInput) : this.base64Decode(this.toolInput);
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    }
  }

  private hashText(): void {
    const bytes: number[] = this.utf8Bytes(this.toolInput);
    let hash: number = 0x811C9DC5;
    for (let i = 0; i < bytes.length; i++) {
      hash = hash ^ bytes[i];
      hash = (hash + ((hash << 1) + (hash << 4) + (hash << 7) + (hash << 8) + (hash << 24))) >>> 0;
    }
    const hex: string = ('00000000' + hash.toString(16).toUpperCase()).slice(-8);
    this.toolOutput = 'FNV-1a 32-bit: ' + hex + '\n' + this.t('toolbox.hashNote');
  }

  private analyzeText(): void {
    const trimmed: string = this.toolInput.trim();
    const words: string[] = trimmed.length === 0 ? [] : trimmed.split(/\s+/);
    const lines: string[] = this.toolInput.length === 0 ? [] : this.toolInput.split(/\r\n|\r|\n/);
    const bytes: number[] = this.utf8Bytes(this.toolInput);
    this.toolOutput = this.t('toolbox.textChars') + this.toolInput.length.toString() + '\n' +
      this.t('toolbox.textWords') + words.length.toString() + '\n' +
      this.t('toolbox.textLines') + lines.length.toString() + '\n' +
      this.t('toolbox.textBytes') + bytes.length.toString();
  }

  private convertColor(): void {
    const input: string = this.toolInput.trim();
    let r: number = 0;
    let g: number = 0;
    let b: number = 0;
    if (/^#[0-9a-fA-F]{6}$/.test(input)) {
      r = parseInt(input.slice(1, 3), 16);
      g = parseInt(input.slice(3, 5), 16);
      b = parseInt(input.slice(5, 7), 16);
    } else {
      const match: RegExpMatchArray | null = input.match(/^rgb\((\d{1,3}),\s*(\d{1,3}),\s*(\d{1,3})\)$/i);
      if (match === null) {
        this.toolOutput = this.t('toolbox.colorError');
        return;
      }
      r = Number(match[1]);
      g = Number(match[2]);
      b = Number(match[3]);
    }
    if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255) {
      this.toolOutput = this.t('toolbox.colorError');
      return;
    }
    const hex: string = '#' + this.colorPart(r) + this.colorPart(g) + this.colorPart(b);
    const luminance: number = Math.round((0.2126 * r + 0.7152 * g + 0.0722 * b) * 100) / 100;
    this.toolOutput = 'HEX: ' + hex + '\nRGB: rgb(' + r.toString() + ', ' + g.toString() + ', ' + b.toString() +
      ')\n' + this.t('toolbox.colorLuma') + luminance.toString();
  }

  private colorPart(value: number): string {
    return ('0' + value.toString(16).toUpperCase()).slice(-2);
  }

  private convertUnit(mode: string): void {
    this.unitMode = mode;
    const value: number = Number(this.toolInput);
    if (isNaN(value)) {
      this.toolOutput = this.t('toolbox.numberError');
      return;
    }
    let result: number = value;
    let label: string = '';
    if (mode === 'm_ft') {
      result = value * 3.280839895;
      label = 'm -> ft';
    } else if (mode === 'ft_m') {
      result = value / 3.280839895;
      label = 'ft -> m';
    } else if (mode === 'c_f') {
      result = value * 9 / 5 + 32;
      label = 'C -> F';
    } else if (mode === 'f_c') {
      result = (value - 32) * 5 / 9;
      label = 'F -> C';
    } else if (mode === 'kg_lb') {
      result = value * 2.2046226218;
      label = 'kg -> lb';
    } else if (mode === 'lb_kg') {
      result = value / 2.2046226218;
      label = 'lb -> kg';
    }
    this.toolOutput = label + '\n' + value.toString() + ' = ' + this.roundNumber(result);
  }

  private roundNumber(value: number): string {
    return (Math.round(value * 1000000) / 1000000).toString();
  }

  private showSystemInfo(): void {
    this.toolOutput = 'OpenTabSsh\nBundle: com.open.tabssh\nRuntime: HarmonyOS / ArkTS\n' +
      this.t('toolbox.savedHosts') + ProfileRepository.list().length.toString() + '\n' +
      this.t('settings.theme') + ': ' + (this.themeMode === THEME_LIGHT ? this.t('common.light') : this.t('common.dark')) +
      '\n' + this.t('settings.language') + ': ' + this.language;
  }

  private showStorageInfo(): void {
    this.toolOutput = this.t('toolbox.storageLocal') + '\n' +
      this.t('toolbox.savedHosts') + ProfileRepository.list().length.toString() + '\n' +
      this.t('toolbox.auditCount') + ProfileRepository.listAuditLogs(999).length.toString();
  }

  private showIpInfo(): void {
    this.showNetworkDetails();
  }

  private async queryPublicIp(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    const services: string[] = ['https://api.ipify.org', 'https://ifconfig.me/ip'];
    const failures: string[] = [];
    try {
      for (let i = 0; i < services.length; i++) {
        const request: http.HttpRequest = http.createHttp();
        try {
          const response: http.HttpResponse = await request.request(services[i], {
            method: http.RequestMethod.GET,
            expectDataType: http.HttpDataType.STRING,
            readTimeout: 8000,
            connectTimeout: 5000,
            header: {
              'User-Agent': 'OpenTabSsh-HarmonyOS'
            }
          });
          const responseText: string = this.responseToString(response.result);
          const publicIp: string = this.extractIpAddress(responseText);
          if (response.responseCode >= 200 && response.responseCode < 300 && publicIp.length > 0) {
            const hasDefaultNet: boolean = await connection.hasDefaultNet();
            this.toolOutput = this.t('toolbox.publicIp') + publicIp +
              '\n' + this.t('toolbox.publicIpSource') + services[i] +
              '\nHTTP ' + response.responseCode.toString() +
              '\n' + this.t('toolbox.defaultNet') +
              (hasDefaultNet ? this.t('common.enabled') : this.t('common.disabled')) +
              '\n' + this.t('toolbox.publicIpNote');
            return;
          }
          failures.push(services[i] + ' HTTP ' + response.responseCode.toString() + ' ' +
            this.t('toolbox.publicIpInvalid'));
        } catch (error) {
          failures.push(services[i] + ' ' + this.errorMessage(error as Error));
        } finally {
          request.destroy();
        }
      }
      this.toolOutput = this.t('toolbox.convertError') + failures.join('\n');
    } finally {
      this.networkInFlight = false;
    }
  }

  private parseEndpoint(input: string, defaultPorts: number[]): ParsedEndpoint {
    const normalized: string = input.trim().replace(/\r\n/g, '\n').replace(/\r/g, '\n');
    if (normalized.length === 0) {
      throw new Error(this.t('toolbox.hostRequired'));
    }
    const tokens: string[] = normalized.split(/\s+/).filter((part: string) => part.length > 0);
    let hostToken: string = tokens[0];
    let portText: string = tokens.slice(1).join(',');
    let host: string = hostToken;
    if (hostToken.startsWith('[')) {
      const closeIndex: number = hostToken.indexOf(']');
      if (closeIndex > 1) {
        host = hostToken.substring(1, closeIndex);
        const suffix: string = hostToken.substring(closeIndex + 1);
        if (suffix.startsWith(':')) {
          portText = suffix.substring(1) + (portText.length > 0 ? ',' + portText : '');
        }
      }
    } else {
      const firstColon: number = hostToken.indexOf(':');
      const lastColon: number = hostToken.lastIndexOf(':');
      if (firstColon > 0 && firstColon === lastColon && lastColon < hostToken.length - 1) {
        host = hostToken.substring(0, lastColon);
        portText = hostToken.substring(lastColon + 1) + (portText.length > 0 ? ',' + portText : '');
      }
    }
    const ports: number[] = this.parsePorts(portText, defaultPorts);
    if (host.trim().length === 0) {
      throw new Error(this.t('toolbox.hostRequired'));
    }
    return { host: host.trim(), ports: ports };
  }

  private parsePorts(input: string, defaultPorts: number[]): number[] {
    if (input.trim().length === 0) {
      return defaultPorts;
    }
    const parts: string[] = input.split(/[,\s]+/).filter((part: string) => part.length > 0);
    const ports: number[] = [];
    for (let i = 0; i < parts.length; i++) {
      const part: string = parts[i];
      if (part.indexOf('-') > 0) {
        const rangeParts: string[] = part.split('-');
        if (rangeParts.length !== 2) {
          throw new Error(this.t('toolbox.portInvalid'));
        }
        const start: number = Number(rangeParts[0]);
        const end: number = Number(rangeParts[1]);
        if (!this.isValidPort(start) || !this.isValidPort(end) || end < start) {
          throw new Error(this.t('toolbox.portInvalid'));
        }
        for (let port: number = start; port <= end && ports.length < 32; port++) {
          this.addUniquePort(ports, port);
        }
      } else {
        const port: number = Number(part);
        if (!this.isValidPort(port)) {
          throw new Error(this.t('toolbox.portInvalid'));
        }
        this.addUniquePort(ports, port);
      }
      if (ports.length >= 32) {
        break;
      }
    }
    if (ports.length === 0) {
      throw new Error(this.t('toolbox.portInvalid'));
    }
    return ports;
  }

  private addUniquePort(ports: number[], port: number): void {
    if (ports.indexOf(port) < 0) {
      ports.push(port);
    }
  }

  private isValidPort(port: number): boolean {
    return Number.isInteger(port) && port > 0 && port <= 65535;
  }

  private isIpv4Literal(host: string): boolean {
    if (!/^\d{1,3}(\.\d{1,3}){3}$/.test(host)) {
      return false;
    }
    const parts: string[] = host.split('.');
    for (let i = 0; i < parts.length; i++) {
      const value: number = Number(parts[i]);
      if (value < 0 || value > 255) {
        return false;
      }
    }
    return true;
  }

  private isIpv6Literal(host: string): boolean {
    return host.indexOf(':') >= 0 && /^[0-9a-fA-F:]+$/.test(host);
  }

  private ipv4ToNumber(address: string): number {
    const parts: string[] = address.split('.');
    return Number(parts[0]) * 16777216 + Number(parts[1]) * 65536 + Number(parts[2]) * 256 + Number(parts[3]);
  }

  private numberToIpv4(value: number): string {
    const a: number = Math.floor(value / 16777216) % 256;
    const b: number = Math.floor(value / 65536) % 256;
    const c: number = Math.floor(value / 256) % 256;
    const d: number = value % 256;
    return a.toString() + '.' + b.toString() + '.' + c.toString() + '.' + d.toString();
  }

  private addressFamily(host: string): number {
    return this.isIpv6Literal(host) ? 2 : 1;
  }

  private async resolveHost(host: string): Promise<string[]> {
    if (this.isIpv4Literal(host) || this.isIpv6Literal(host)) {
      return [host];
    }
    const defaultNet: connection.NetHandle = await connection.getDefaultNet();
    const addresses: connection.NetAddress[] = await defaultNet.getAddressesByName(host);
    const result: string[] = [];
    for (let i = 0; i < addresses.length && result.length < 4; i++) {
      const address: string = addresses[i].address;
      if (address.length > 0 && result.indexOf(address) < 0) {
        result.push(address);
      }
    }
    if (result.length === 0) {
      throw new Error(this.t('toolbox.dnsEmpty'));
    }
    return result;
  }

  private async probeTcp(host: string, port: number, timeoutMs: number): Promise<TcpProbeResult> {
    const addresses: string[] = await this.resolveHost(host);
    const address: string = addresses[0];
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    const start: number = new Date().getTime();
    try {
      await tcp.connect({
        address: {
          address: address,
          port: port,
          family: this.addressFamily(address)
        },
        timeout: timeoutMs
      });
      const elapsed: number = new Date().getTime() - start;
      return { host: host, address: address, port: port, ok: true, elapsedMs: elapsed, detail: this.t('toolbox.tcpOpen') };
    } catch (error) {
      const elapsed: number = new Date().getTime() - start;
      return {
        host: host,
        address: address,
        port: port,
        ok: false,
        elapsedMs: elapsed,
        detail: this.errorMessage(error as Error)
      };
    } finally {
      try {
        await tcp.close();
      } catch (error) {
      }
    }
  }

  private async runConnectivityTest(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const endpoint: ParsedEndpoint = this.parseEndpoint(this.toolInput, [443]);
      const hasDefaultNet: boolean = await connection.hasDefaultNet();
      const addresses: string[] = await this.resolveHost(endpoint.host);
      const result: TcpProbeResult = await this.probeTcp(endpoint.host, endpoint.ports[0], 3000);
      this.toolOutput = this.t('toolbox.defaultNet') + (hasDefaultNet ? this.t('common.enabled') : this.t('common.disabled')) +
        '\nDNS: ' + addresses.join(', ') +
        '\nTCP ' + endpoint.host + ':' + endpoint.ports[0].toString() + ' -> ' +
        (result.ok ? this.t('toolbox.tcpOpen') : this.t('toolbox.tcpClosed')) +
        ' (' + result.elapsedMs.toString() + ' ms)' +
        '\n' + this.t('toolbox.icmpNote');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private async runIcmpEquivalentTest(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const endpoint: ParsedEndpoint = this.parseEndpoint(this.toolInput, [443]);
      const hasDefaultNet: boolean = await connection.hasDefaultNet();
      const defaultNet: connection.NetHandle = await connection.getDefaultNet();
      const properties: connection.ConnectionProperties = await connection.getConnectionProperties(defaultNet);
      const addresses: string[] = await this.resolveHost(endpoint.host);
      const result: TcpProbeResult = await this.probeTcp(endpoint.host, endpoint.ports[0], 3000);
      const lines: string[] = [
        this.t('toolbox.icmpEquivalentTitle'),
        this.t('toolbox.icmpEquivalentPolicy'),
        this.t('toolbox.icmpEquivalentPath'),
        this.t('toolbox.defaultNet') + (hasDefaultNet ? this.t('common.enabled') : this.t('common.disabled')),
        this.t('toolbox.interfaceName') + (properties.interfaceName.length > 0 ? properties.interfaceName : this.t('toolbox.none')),
        'DNS: ' + addresses.join(', '),
        'TCP ' + endpoint.host + ':' + endpoint.ports[0].toString() + ' -> ' +
          (result.ok ? this.t('toolbox.tcpOpen') : this.t('toolbox.tcpClosed')) +
          ' (' + result.elapsedMs.toString() + ' ms)',
        this.t('toolbox.icmpEquivalentResult') +
          (result.ok ? this.t('toolbox.icmpEquivalentReachable') : this.t('toolbox.icmpEquivalentLimited'))
      ];
      this.toolOutput = lines.join('\n');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private async runPortScan(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.portVisualResults = [];
    this.toolOutput = this.t('toolbox.running');
    try {
      const endpoint: ParsedEndpoint = this.parseEndpoint(this.toolInput, [22, 80, 443]);
      const addresses: string[] = await this.resolveHost(endpoint.host);
      const lines: string[] = [
        this.t('toolbox.scanTarget') + endpoint.host,
        'DNS: ' + addresses.join(', '),
        this.t('toolbox.scanLimit')
      ];
      for (let i = 0; i < endpoint.ports.length; i++) {
        const result: TcpProbeResult = await this.probeTcp(endpoint.host, endpoint.ports[i], 1500);
        this.portVisualResults.push({ key: result.port.toString(), port: result.port,
          open: result.ok, elapsedMs: result.elapsedMs });
        lines.push(result.port.toString() + '/tcp ' +
          (result.ok ? this.t('toolbox.tcpOpen') : this.t('toolbox.tcpClosed')) +
          ' ' + result.elapsedMs.toString() + ' ms');
      }
      this.toolOutput = lines.join('\n');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private defaultIpv4Link(properties: connection.ConnectionProperties): Ipv4Link | undefined {
    for (let i = 0; i < properties.linkAddresses.length; i++) {
      const address: string = properties.linkAddresses[i].address.address;
      const prefixLength: number = properties.linkAddresses[i].prefixLength;
      if (this.isIpv4Literal(address) && prefixLength >= 16 && prefixLength <= 30) {
        return { address: address, prefixLength: prefixLength };
      }
    }
    return undefined;
  }

  private addSubnetCandidate(candidates: string[], host: string, localAddress: string, network: number,
    blockSize: number): void {
    if (!this.isIpv4Literal(host) || host === localAddress || candidates.indexOf(host) >= 0) {
      return;
    }
    const value: number = this.ipv4ToNumber(host);
    if (value <= network || value >= network + blockSize - 1) {
      return;
    }
    candidates.push(host);
  }

  private subnetCandidates(properties: connection.ConnectionProperties, profiles: ConnectionProfile[]): string[] {
    const link: Ipv4Link | undefined = this.defaultIpv4Link(properties);
    if (link === undefined) {
      return [];
    }
    const localValue: number = this.ipv4ToNumber(link.address);
    const blockSize: number = Math.pow(2, 32 - link.prefixLength);
    const network: number = Math.floor(localValue / blockSize) * blockSize;
    const candidates: string[] = [];
    for (let i = 0; i < properties.routes.length && candidates.length < 16; i++) {
      if (properties.routes[i].hasGateway) {
        this.addSubnetCandidate(candidates, properties.routes[i].gateway.address, link.address, network, blockSize);
      }
    }
    for (let i = 0; i < properties.dnses.length && candidates.length < 16; i++) {
      this.addSubnetCandidate(candidates, properties.dnses[i].address, link.address, network, blockSize);
    }
    for (let i = 0; i < profiles.length && candidates.length < 16; i++) {
      this.addSubnetCandidate(candidates, profiles[i].host, link.address, network, blockSize);
    }
    const start: number = network + 1;
    const end: number = network + blockSize - 2;
    for (let value: number = start; value <= end && candidates.length < 16; value++) {
      this.addSubnetCandidate(candidates, this.numberToIpv4(value), link.address, network, blockSize);
    }
    return candidates;
  }

  private subnetLabel(link: Ipv4Link): string {
    const localValue: number = this.ipv4ToNumber(link.address);
    const blockSize: number = Math.pow(2, 32 - link.prefixLength);
    const network: number = Math.floor(localValue / blockSize) * blockSize;
    return this.numberToIpv4(network) + '/' + link.prefixLength.toString();
  }

  private async discoverSubnet(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const hasDefaultNet: boolean = await connection.hasDefaultNet();
      if (!hasDefaultNet) {
        this.toolOutput = this.t('toolbox.defaultNet') + this.t('common.disabled');
        return;
      }
      const defaultNet: connection.NetHandle = await connection.getDefaultNet();
      const properties: connection.ConnectionProperties = await connection.getConnectionProperties(defaultNet);
      const link: Ipv4Link | undefined = this.defaultIpv4Link(properties);
      if (link === undefined) {
        this.toolOutput = this.t('toolbox.discoveryNoIpv4');
        return;
      }
      const profiles: ConnectionProfile[] = ProfileRepository.list();
      const candidates: string[] = this.subnetCandidates(properties, profiles);
      const lines: string[] = [
        this.t('toolbox.discoveryRange') + this.subnetLabel(link),
        this.t('toolbox.interfaceName') + properties.interfaceName,
        this.t('toolbox.discoveryLimit')
      ];
      let found: number = 0;
      const visualNodes: TopologyNode[] = [];
      this.topologyInterface = properties.interfaceName;
      this.topologyGateway = this.formatGateways(properties.routes);
      const ports: number[] = [22, 80, 443];
      for (let i = 0; i < candidates.length; i++) {
        const openPorts: string[] = [];
        for (let p = 0; p < ports.length; p++) {
          const result: TcpProbeResult = await this.probeTcp(candidates[i], ports[p], 600);
          if (result.ok) {
            openPorts.push(ports[p].toString() + '/tcp ' + result.elapsedMs.toString() + ' ms');
          }
        }
        if (openPorts.length > 0) {
          found++;
          visualNodes.push({ key: candidates[i], title: candidates[i], detail: openPorts.join(', '), color: '#22C55E' });
          lines.push(candidates[i] + ' -> ' + openPorts.join(', '));
        }
      }
      if (found === 0) {
        lines.push(this.t('toolbox.discoveryNone'));
      } else {
        lines.splice(3, 0, this.t('toolbox.discoveryFound') + found.toString());
      }
      this.toolOutput = lines.join('\n');
      this.topologyNodes = visualNodes;
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private responseBytes(result: string | Object | ArrayBuffer): number {
    if (typeof result === 'string') {
      return this.utf8Bytes(result).length;
    }
    if (result instanceof ArrayBuffer) {
      return result.byteLength;
    }
    return this.utf8Bytes(JSON.stringify(result)).length;
  }

  private responseToString(result: string | Object | ArrayBuffer): string {
    if (typeof result === 'string') {
      return result;
    }
    if (result instanceof ArrayBuffer) {
      const view: Uint8Array = new Uint8Array(result);
      const bytes: number[] = [];
      for (let i = 0; i < view.length; i++) {
        bytes.push(view[i]);
      }
      return this.textFromUtf8(bytes);
    }
    return JSON.stringify(result);
  }

  private extractIpAddress(text: string): string {
    const ipv4Match: RegExpMatchArray | null = text.match(/\b(?:\d{1,3}\.){3}\d{1,3}\b/);
    if (ipv4Match !== null && this.isIpv4Literal(ipv4Match[0])) {
      return ipv4Match[0];
    }
    const ipv6Match: RegExpMatchArray | null = text.match(/\b[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{0,4}){2,7}\b/);
    if (ipv6Match !== null && this.isIpv6Literal(ipv6Match[0])) {
      return ipv6Match[0];
    }
    return '';
  }

  private async runSpeedTest(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const baseUrl: string = this.toolInput.trim().replace(/\/$/, '');
      if (!/^https?:\/\//i.test(baseUrl)) {
        throw new Error(this.t('toolbox.urlInvalid'));
      }
      const downUrl: string = baseUrl.includes('speed.cloudflare.com') ?
        baseUrl + '/__down?bytes=5000000' : baseUrl;
      const upUrl: string = baseUrl.includes('speed.cloudflare.com') ? baseUrl + '/__up' : baseUrl;
      const latencyUrl: string = baseUrl.includes('speed.cloudflare.com') ?
        baseUrl + '/__down?bytes=0' : baseUrl;
      const latencySamples: number[] = [];
      this.speedProgress = 5;
      for (let i = 0; i < 10; i++) {
        const pingRequest: http.HttpRequest = http.createHttp();
        const pingStart: number = new Date().getTime();
        try {
          await pingRequest.request(latencyUrl + (latencyUrl.includes('?') ? '&' : '?') + 'r=' + new Date().getTime().toString(), {
            method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER,
            readTimeout: 6000, connectTimeout: 4000
          });
          latencySamples.push(Math.max(1, new Date().getTime() - pingStart));
        } finally {
          pingRequest.destroy();
        }
        this.speedProgress = 5 + i * 2;
      }
      this.speedPingMs = Math.min(...latencySamples);
      let weightedJitter: number = 0;
      for (let i = 2; i < latencySamples.length; i++) {
        const instant: number = Math.abs(latencySamples[i] - latencySamples[i - 1]);
        weightedJitter = i === 2 ? instant : (instant > weightedJitter ?
          weightedJitter * 0.3 + instant * 0.7 : weightedJitter * 0.8 + instant * 0.2);
      }
      this.speedJitterMs = Math.round(weightedJitter);

      const downloadStart: number = new Date().getTime();
      const downloadJobs: Array<Promise<number>> = [];
      for (let i = 0; i < 6; i++) downloadJobs.push(this.speedDownloadStream(downUrl, i));
      const downloadResults: number[] = await Promise.all(downloadJobs);
      const downloadElapsed: number = Math.max(1, new Date().getTime() - downloadStart);
      const downloadedBytes: number = downloadResults.reduce((sum: number, value: number) => sum + value, 0);
      this.speedDownloadMbps = Math.round(downloadedBytes * 8 * 100 / downloadElapsed / 1000000) / 100;
      this.speedProgress = 70;

      const payload: string = this.buildUploadPayload(2097152);
      const uploadStart: number = new Date().getTime();
      const uploadJobs: Array<Promise<number>> = [];
      for (let i = 0; i < 4; i++) uploadJobs.push(this.speedUploadStream(upUrl, payload, i));
      const uploadResults: number[] = await Promise.all(uploadJobs);
      const uploadElapsed: number = Math.max(1, new Date().getTime() - uploadStart);
      const uploadedBytes: number = uploadResults.reduce((sum: number, value: number) => sum + value, 0);
      this.speedUploadMbps = Math.round(uploadedBytes * 8 * 100 / uploadElapsed / 1000000) / 100;
      this.speedKbps = Math.round(this.speedDownloadMbps * 1000);
      this.speedElapsedMs = downloadElapsed + uploadElapsed;
      this.speedBytes = downloadedBytes;
      this.speedProgress = 100;
      this.toolOutput = this.t('toolbox.pingMetric') + this.speedPingMs.toString() + ' ms' +
        '\n' + this.t('toolbox.jitterMetric') + this.speedJitterMs.toString() + ' ms' +
        '\n' + this.t('toolbox.downloadMetric') + this.speedDownloadMbps.toString() + ' Mbps' +
        '\n' + this.t('toolbox.uploadMetric') + this.speedUploadMbps.toString() + ' Mbps' +
        '\n' + this.t('toolbox.speedMethodNote');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private buildUploadPayload(bytes: number): string {
    const chunk: string = 'OpenTabSsh-HarmonyOS-upload-sample-0123456789\n';
    let output: string = '';
    while (output.length < bytes) {
      output += chunk;
    }
    return output.substring(0, bytes);
  }

  private async runUploadTest(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    const request: http.HttpRequest = http.createHttp();
    try {
      const url: string = this.toolInput.trim();
      if (!/^https?:\/\//i.test(url)) {
        throw new Error(this.t('toolbox.urlInvalid'));
      }
      const payload: string = this.buildUploadPayload(65536);
      const uploadBytes: number = this.utf8Bytes(payload).length;
      const start: number = new Date().getTime();
      const response: http.HttpResponse = await request.request(url, {
        method: http.RequestMethod.POST,
        expectDataType: http.HttpDataType.STRING,
        extraData: payload,
        readTimeout: 10000,
        connectTimeout: 5000,
        header: {
          'Content-Type': 'text/plain; charset=utf-8',
          'User-Agent': 'OpenTabSsh-HarmonyOS'
        }
      });
      const elapsed: number = Math.max(1, new Date().getTime() - start);
      const kbps: number = Math.round(uploadBytes * 8 / elapsed);
      this.speedKbps = kbps;
      this.speedElapsedMs = elapsed;
      this.speedBytes = uploadBytes;
      const responseBytes: number = this.responseBytes(response.result);
      this.toolOutput = 'HTTP ' + response.responseCode.toString() +
        '\n' + this.t('toolbox.uploadedBytes') + uploadBytes.toString() +
        '\n' + this.t('toolbox.downloadedBytes') + responseBytes.toString() +
        '\n' + this.t('toolbox.elapsed') + elapsed.toString() + ' ms' +
        '\n' + this.t('toolbox.throughput') + kbps.toString() + ' kbps' +
        '\n' + this.t('toolbox.uploadNote');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      request.destroy();
      this.networkInFlight = false;
    }
  }

  private async showNetworkDetails(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const hasDefaultNet: boolean = await connection.hasDefaultNet();
      const lines: string[] = [
        'Loopback: 127.0.0.1',
        'System: ohos',
        this.t('toolbox.defaultNet') + (hasDefaultNet ? this.t('common.enabled') : this.t('common.disabled'))
      ];
      if (hasDefaultNet) {
        const defaultNet: connection.NetHandle = await connection.getDefaultNet();
        const properties: connection.ConnectionProperties = await connection.getConnectionProperties(defaultNet);
        lines.push(this.t('toolbox.interfaceName') + properties.interfaceName);
        lines.push('MTU: ' + properties.mtu.toString());
        lines.push(this.t('toolbox.linkAddresses') + this.formatLinkAddresses(properties.linkAddresses));
        lines.push('DNS: ' + this.formatNetAddresses(properties.dnses));
        lines.push(this.t('toolbox.gateway') + this.formatGateways(properties.routes));
        lines.push(this.t('toolbox.routes') + this.formatRoutes(properties.routes));
        await this.appendAllNetworkDetails(lines, defaultNet.netId);
      } else {
        await this.appendAllNetworkDetails(lines, 0);
      }
      lines.push(this.t('toolbox.ipNoteResolved'));
      this.toolOutput = lines.join('\n');
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private async appendAllNetworkDetails(lines: string[], defaultNetId: number): Promise<void> {
    const nets: connection.NetHandle[] = await connection.getAllNets();
    lines.push(this.t('toolbox.allNetworks') + nets.length.toString());
    for (let i = 0; i < nets.length && i < 8; i++) {
      const marker: string = nets[i].netId === defaultNetId ? ' [' + this.t('toolbox.defaultMarker') + ']' : '';
      try {
        const properties: connection.ConnectionProperties = await connection.getConnectionProperties(nets[i]);
        const capabilities: connection.NetCapabilities = await connection.getNetCapabilities(nets[i]);
        const networkCaps: connection.NetCap[] = capabilities.networkCap === undefined ? [] : capabilities.networkCap;
        lines.push('#' + (i + 1).toString() + ' ' + this.t('toolbox.netId') + nets[i].netId.toString() + marker);
        lines.push('  ' + this.t('toolbox.interfaceName') +
          (properties.interfaceName.length > 0 ? properties.interfaceName : this.t('toolbox.none')) +
          ' / MTU: ' + properties.mtu.toString());
        lines.push('  ' + this.t('toolbox.bearers') + this.formatBearerTypes(capabilities.bearerTypes) +
          ' / ' + this.t('toolbox.capabilities') + this.formatNetworkCaps(networkCaps));
        if (capabilities.linkUpBandwidthKbps !== undefined || capabilities.linkDownBandwidthKbps !== undefined) {
          lines.push('  ' + this.t('toolbox.bandwidth') +
            (capabilities.linkUpBandwidthKbps === undefined ? this.t('toolbox.none') :
              capabilities.linkUpBandwidthKbps.toString() + ' kbps') + ' / ' +
            (capabilities.linkDownBandwidthKbps === undefined ? this.t('toolbox.none') :
              capabilities.linkDownBandwidthKbps.toString() + ' kbps'));
        }
        lines.push('  ' + this.t('toolbox.linkAddresses') + this.formatLinkAddresses(properties.linkAddresses));
        lines.push('  DNS: ' + this.formatNetAddresses(properties.dnses));
        lines.push('  ' + this.t('toolbox.gateway') + this.formatGateways(properties.routes));
        const validity: string = this.formatLinkValidity(properties);
        if (validity.length > 0) {
          lines.push('  ' + this.t('toolbox.linkValidity') + validity);
        }
      } catch (error) {
        lines.push('#' + (i + 1).toString() + ' ' + this.t('toolbox.netId') + nets[i].netId.toString() +
          marker + ' ' + this.t('toolbox.convertError') + this.errorMessage(error as Error));
      }
    }
    if (nets.length > 8) {
      lines.push('... +' + (nets.length - 8).toString());
    }
    lines.push(this.t('toolbox.multiNetNote'));
  }

  private formatNetAddresses(addresses: connection.NetAddress[]): string {
    if (addresses.length === 0) {
      return this.t('toolbox.none');
    }
    const values: string[] = [];
    for (let i = 0; i < addresses.length; i++) {
      if (addresses[i].address.length > 0) {
        values.push(addresses[i].address);
      }
    }
    return values.length > 0 ? values.join(', ') : this.t('toolbox.none');
  }

  private formatAddressFamily(address: connection.NetAddress): string {
    if (address.family === undefined) {
      return 'family unknown';
    }
    if (address.family === 1) {
      return 'IPv4';
    }
    if (address.family === 2) {
      return 'IPv6';
    }
    return 'family ' + address.family.toString();
  }

  private formatLinkAddresses(addresses: connection.LinkAddress[]): string {
    if (addresses.length === 0) {
      return this.t('toolbox.none');
    }
    const values: string[] = [];
    for (let i = 0; i < addresses.length; i++) {
      values.push(addresses[i].address.address + '/' + addresses[i].prefixLength.toString() +
        ' ' + this.formatAddressFamily(addresses[i].address));
    }
    return values.join(', ');
  }

  private formatLinkValidity(properties: connection.ConnectionProperties): string {
    const values: string[] = [];
    if (properties.isIPv4LinkValid !== undefined) {
      values.push('IPv4=' + (properties.isIPv4LinkValid ? this.t('common.enabled') : this.t('common.disabled')));
    }
    if (properties.isIPv6LinkValid !== undefined) {
      values.push('IPv6=' + (properties.isIPv6LinkValid ? this.t('common.enabled') : this.t('common.disabled')));
    }
    return values.join(', ');
  }

  private bearerTypeName(type: connection.NetBearType): string {
    if (type === connection.NetBearType.BEARER_CELLULAR) {
      return 'cellular';
    }
    if (type === connection.NetBearType.BEARER_WIFI) {
      return 'wifi';
    }
    if (type === connection.NetBearType.BEARER_BLUETOOTH) {
      return 'bluetooth';
    }
    if (type === connection.NetBearType.BEARER_ETHERNET) {
      return 'ethernet';
    }
    if (type === connection.NetBearType.BEARER_VPN) {
      return 'vpn';
    }
    return 'bearer unknown';
  }

  private formatBearerTypes(types: connection.NetBearType[]): string {
    if (types.length === 0) {
      return this.t('toolbox.none');
    }
    const values: string[] = [];
    for (let i = 0; i < types.length; i++) {
      values.push(this.bearerTypeName(types[i]));
    }
    return values.join(', ');
  }

  private netCapName(cap: connection.NetCap): string {
    if (cap === connection.NetCap.NET_CAPABILITY_NOT_METERED) {
      return 'not-metered';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_INTERNET) {
      return 'internet';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_NOT_VPN) {
      return 'not-vpn';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_VALIDATED) {
      return 'validated';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_PORTAL) {
      return 'portal';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_CHECKING_CONNECTIVITY) {
      return 'checking';
    }
    if (cap === connection.NetCap.NET_CAPABILITY_MMS) {
      return 'mms';
    }
    return 'cap unknown';
  }

  private formatNetworkCaps(caps: connection.NetCap[]): string {
    if (caps.length === 0) {
      return this.t('toolbox.none');
    }
    const values: string[] = [];
    for (let i = 0; i < caps.length; i++) {
      values.push(this.netCapName(caps[i]));
    }
    return values.join(', ');
  }

  private formatGateways(routes: connection.RouteInfo[]): string {
    const values: string[] = [];
    for (let i = 0; i < routes.length; i++) {
      if (routes[i].hasGateway && routes[i].gateway.address.length > 0 && values.indexOf(routes[i].gateway.address) < 0) {
        values.push(routes[i].gateway.address);
      }
    }
    return values.length > 0 ? values.join(', ') : this.t('toolbox.none');
  }

  private formatRoutes(routes: connection.RouteInfo[]): string {
    if (routes.length === 0) {
      return this.t('toolbox.none');
    }
    const values: string[] = [];
    for (let i = 0; i < routes.length && values.length < 8; i++) {
      const gateway: string = routes[i].hasGateway && routes[i].gateway.address.length > 0 ?
        routes[i].gateway.address : this.t('toolbox.none');
      const destination: string = routes[i].destination.address.address + '/' + routes[i].destination.prefixLength.toString();
      const networkInterface: string = routes[i].interface.length > 0 ? routes[i].interface : this.t('toolbox.none');
      values.push('route' + (i + 1).toString() + ' ' + destination + ' gateway=' + gateway +
        ' dev=' + networkInterface + (routes[i].isDefaultRoute ? ' default' : ''));
    }
    return values.join('; ');
  }

  private async showTopologySummary(): Promise<void> {
    if (this.networkInFlight) {
      return;
    }
    this.networkInFlight = true;
    this.toolOutput = this.t('toolbox.running');
    try {
      const profiles: ConnectionProfile[] = ProfileRepository.list();
      const visualNodes: TopologyNode[] = [];
      const lines: string[] = [
        this.t('toolbox.topologyLocal'),
        this.t('toolbox.savedHosts') + profiles.length.toString()
      ];
      if (profiles.length === 0) {
        lines.push(this.t('workbench.noHosts'));
      } else {
        for (let i = 0; i < profiles.length && i < 8; i++) {
          lines.push('- ' + profiles[i].name + ' -> ' + profiles[i].username + '@' +
            profiles[i].host + ':' + profiles[i].port.toString());
          visualNodes.push({ key: profiles[i].id, title: profiles[i].name,
            detail: profiles[i].host + ':' + profiles[i].port.toString(),
            color: ['#1976C9', '#0F9D8A', '#7C5CE5', '#E18428', '#D84E78'][i % 5] });
        }
      }
      const hasDefaultNet: boolean = await connection.hasDefaultNet();
      lines.push(this.t('toolbox.defaultNet') + (hasDefaultNet ? this.t('common.enabled') : this.t('common.disabled')));
      if (hasDefaultNet) {
        const defaultNet: connection.NetHandle = await connection.getDefaultNet();
        const properties: connection.ConnectionProperties = await connection.getConnectionProperties(defaultNet);
        this.topologyInterface = properties.interfaceName;
        this.topologyGateway = this.formatGateways(properties.routes);
        lines.push(this.t('toolbox.interfaceName') + properties.interfaceName);
        lines.push(this.t('toolbox.linkAddresses') + this.formatLinkAddresses(properties.linkAddresses));
        lines.push(this.t('toolbox.gateway') + this.formatGateways(properties.routes));
      }
      lines.push(this.t('toolbox.topologyNote'));
      this.toolOutput = lines.join('\n');
      this.topologyNodes = visualNodes;
    } catch (error) {
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    } finally {
      this.networkInFlight = false;
    }
  }

  private stripNginxComment(line: string): string {
    const index: number = line.indexOf('#');
    return (index >= 0 ? line.substring(0, index) : line).trim();
  }

  private countTextLines(text: string): number {
    if (text.length === 0) {
      return 0;
    }
    return text.split(/\r\n|\r|\n/).length;
  }

  private nginxAnalysisInput(): string {
    if (this.nginxIncludeText.length === 0) {
      return this.toolInput;
    }
    return this.toolInput + '\n\n# OpenTabSsh external include expansion\n' + this.nginxIncludeText;
  }

  private clearNginxInclude(): void {
    this.nginxIncludeText = '';
    this.nginxIncludeSummary = '';
    this.analyzeNginxConfig();
  }

  private async importNginxIncludeFile(): Promise<void> {
    if (this.nginxImporting) {
      return;
    }
    this.nginxImporting = true;
    try {
      const text: string = await this.readSelectedText('nginx-include');
      if (text.length === 0) {
        promptAction.showToast({ message: this.t('toolbox.nginxIncludeCanceled'), duration: 1600 });
        return;
      }
      let includeText: string = text;
      let suffix: string = '';
      if (includeText.length > 65536) {
        includeText = includeText.substring(0, 65536);
        suffix = ' / ' + this.t('toolbox.nginxIncludeTruncated');
      }
      this.nginxIncludeText = includeText;
      this.nginxIncludeSummary = this.countTextLines(includeText).toString() + ' lines / ' +
        includeText.length.toString() + ' chars' + suffix;
      this.analyzeNginxConfig();
      promptAction.showToast({ message: this.t('toolbox.nginxIncludeImported'), duration: 1600 });
    } catch (error) {
      this.toolOutput = this.t('toolbox.nginxIncludeFailed') + this.errorMessage(error as Error);
    } finally {
      this.nginxImporting = false;
    }
  }

  private analyzeNginxConfig(): void {
    const normalized: string = this.nginxAnalysisInput().replace(/\{/g, '{\n').replace(/;/g, ';\n');
    const lines: string[] = normalized.split(/\r\n|\r|\n/);
    let serverCount: number = 0;
    const listens: string[] = [];
    const serverNames: string[] = [];
    const upstreams: string[] = [];
    const upstreamServers: string[] = [];
    const locations: string[] = [];
    const proxies: string[] = [];
    const includes: string[] = [];
    const variableNames: string[] = [];
    const variableValues: string[] = [];
    let currentUpstream: string = '';
    for (let i = 0; i < lines.length; i++) {
      const line: string = this.stripNginxComment(lines[i]);
      if (line.length === 0) {
        continue;
      }
      if (line === '}') {
        currentUpstream = '';
        continue;
      }
      if (/^server\s*\{/.test(line)) {
        serverCount++;
      }
      const upstream: RegExpMatchArray | null = line.match(/^upstream\s+([A-Za-z0-9_.-]+)/);
      if (upstream !== null) {
        upstreams.push(upstream[1]);
        currentUpstream = upstream[1];
      }
      const upstreamServer: RegExpMatchArray | null = line.match(/^server\s+([^;]+)/);
      if (upstreamServer !== null && currentUpstream.length > 0) {
        upstreamServers.push(currentUpstream + ' -> ' + upstreamServer[1].trim());
      }
      const listen: RegExpMatchArray | null = line.match(/^listen\s+([^;]+)/);
      if (listen !== null) {
        listens.push(listen[1].trim());
      }
      const serverName: RegExpMatchArray | null = line.match(/^server_name\s+([^;]+)/);
      if (serverName !== null) {
        serverNames.push(serverName[1].trim());
      }
      const location: RegExpMatchArray | null = line.match(/^location\s+([^\s{]+)/);
      if (location !== null) {
        locations.push(location[1].trim());
      }
      const include: RegExpMatchArray | null = line.match(/^include\s+([^;]+)/);
      if (include !== null) {
        includes.push(include[1].trim());
      }
      const variable: RegExpMatchArray | null = line.match(/^set\s+(\$[A-Za-z0-9_]+)\s+([^;]+)/);
      if (variable !== null) {
        variableNames.push(variable[1]);
        variableValues.push(variable[2].trim());
      }
      const proxy: RegExpMatchArray | null = line.match(/^proxy_pass\s+([^;]+)/);
      if (proxy !== null) {
        const rawProxy: string = proxy[1].trim();
        const expandedProxy: string = this.expandNginxVariables(rawProxy, variableNames, variableValues);
        proxies.push(rawProxy === expandedProxy ? rawProxy : rawProxy + ' -> ' + expandedProxy);
      }
    }
    const includeExpanded: string = this.nginxIncludeText.length > 0 ?
      '\n' + this.t('toolbox.nginxIncludeExpanded') + this.nginxIncludeSummary : '';
    this.toolOutput = 'server blocks: ' + serverCount.toString() +
      '\nlisten: ' + this.joinOrNone(listens) +
      '\nserver_name: ' + this.joinOrNone(serverNames) +
      '\nupstream: ' + this.joinOrNone(upstreams) +
      '\n' + this.t('toolbox.nginxUpstreamServers') + this.joinOrNone(upstreamServers) +
      '\nlocation: ' + this.joinOrNone(locations) +
      '\nproxy_pass: ' + this.joinOrNone(proxies) +
      '\ninclude: ' + this.joinOrNone(includes) +
      '\n' + this.t('toolbox.nginxVariables') + this.formatNginxVariables(variableNames, variableValues) +
      includeExpanded +
      '\n' + this.t('toolbox.nginxNote');
  }

  private expandNginxVariables(value: string, names: string[], values: string[]): string {
    let output: string = value;
    for (let i = 0; i < names.length; i++) {
      output = output.split(names[i]).join(values[i]);
    }
    return output;
  }

  private formatNginxVariables(names: string[], values: string[]): string {
    if (names.length === 0) {
      return this.t('toolbox.none');
    }
    const output: string[] = [];
    for (let i = 0; i < names.length; i++) {
      output.push(names[i] + '=' + values[i]);
    }
    return output.join(', ');
  }

  private joinOrNone(values: string[]): string {
    return values.length > 0 ? values.join(', ') : this.t('toolbox.none');
  }

  private generateQrPayload(): void {
    const payload: string = this.qrFormPayload();
    if (payload.length === 0) {
      this.toolOutput = this.t('toolbox.inputPlaceholder');
      this.qrRows = [];
      this.qrSvgText = '';
      return;
    }
    try {
      const qr: QrMatrixResult = this.buildQrMatrix(payload);
      this.qrRows = this.qrVisualRows(qr.lines);
      this.qrSvgText = this.buildQrSvg(this.qrRows, payload, qr);
      this.toolOutput = this.t('toolbox.qrGenerated') + this.t('toolbox.qrTypeLabel') +
        this.t('toolbox.qr' + this.qrTemplateMode.substring(0, 1).toUpperCase() + this.qrTemplateMode.substring(1)) +
        '\n' + this.t('toolbox.qrScanHint');
    } catch (error) {
      this.qrRows = [];
      this.qrSvgText = '';
      this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
    }
  }

  private qrVisualRows(lines: string[]): QrVisualRow[] {
    const rows: QrVisualRow[] = [];
    for (let row = 0; row < lines.length; row++) {
      const cells: QrVisualCell[] = [];
      for (let col = 0; col < lines[row].length; col += 2) {
        cells.push({
          key: row.toString() + '-' + (col / 2).toString(),
          dark: lines[row].substring(col, col + 2) === '##'
        });
      }
      rows.push({ key: row.toString(), cells: cells });
    }
    return rows;
  }

  private escapeXml(value: string): string {
    return value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&apos;');
  }

  private buildQrSvg(rows: QrVisualRow[], payload: string, qr: QrMatrixResult): string {
    const moduleSize: number = 10;
    const canvasSize: number = rows.length * moduleSize;
    const darkColor: string = '#111827';
    const finderColor: string = '#0A84FF';
    const svgTag: string = 'svg';
    const parts: string[] = [
      '<' + svgTag + ' xmlns="http://www.w3.org/2000/svg" width="' + canvasSize.toString() + '" height="' +
        canvasSize.toString() + '" viewBox="0 0 ' + canvasSize.toString() + ' ' + canvasSize.toString() +
        '" role="img" aria-label="OpenTabSsh QR">',
      '<title>OpenTabSsh QR</title>',
      '<desc>' + this.escapeXml('Version ' + qr.version.toString() + '-L Byte: ' + payload) + '</desc>',
      '<rect width="100%" height="100%" rx="18" fill="#FFFFFF"/>'
    ];
    for (let row = 0; row < rows.length; row++) {
      for (let col = 0; col < rows[row].cells.length; col++) {
        if (rows[row].cells[col].dark) {
          const inFinder: boolean = (row >= 4 && row <= 10 && col >= 4 && col <= 10) ||
            (row >= 4 && row <= 10 && col >= rows.length - 11 && col <= rows.length - 5) ||
            (row >= rows.length - 11 && row <= rows.length - 5 && col >= 4 && col <= 10);
          parts.push('<rect x="' + (col * moduleSize).toString() + '" y="' + (row * moduleSize).toString() +
            '" width="' + moduleSize.toString() + '" height="' + moduleSize.toString() +
            '" rx="1.8" fill="' + (inFinder ? finderColor : darkColor) + '"/>');
        }
      }
    }
    parts.push('</svg>');
    return parts.join('\n');
  }

  private pad(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  private qrSvgFileName(): string {
    const date: Date = new Date();
    return 'opentabssh-qr-' + date.getFullYear().toString() + this.pad(date.getMonth() + 1) +
      this.pad(date.getDate()) + '-' + this.pad(date.getHours()) + this.pad(date.getMinutes()) + '.svg';
  }

  private async exportQrSvg(): Promise<void> {
    if (this.qrExporting) {
      return;
    }
    if (this.qrSvgText.length === 0) {
      this.generateQrPayload();
    }
    if (this.qrSvgText.length === 0) {
      return;
    }
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const fileName: string = this.qrSvgFileName();
    const cachePath: string = context.cacheDir + '/' + fileName;
    this.qrExporting = true;
    try {
      const output: fs.File = fs.openSync(cachePath,
        fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(output.fd, this.qrSvgText);
      } finally {
        fs.closeSync(output);
      }

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      options.newFileNames = [fileName];
      const destinationUris: Array<string> = await documentPicker.save(options);
      if (destinationUris.length === 0) {
        this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgCanceled');
        promptAction.showToast({ message: this.t('toolbox.qrSvgCanceled'), duration: 1800 });
        return;
      }
      const destination: fs.File = fs.openSync(destinationUris[0],
        fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(destination.fd, this.qrSvgText);
      } finally {
        fs.closeSync(destination);
      }
      if (!await this.verifySavedText(destinationUris[0], this.qrSvgText, cachePath + '.verify')) {
        this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgVerifyFailed');
        promptAction.showToast({ message: this.t('toolbox.qrSvgVerifyFailed'), duration: 1800 });
        return;
      }
      this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgSaved');
      promptAction.showToast({ message: this.t('toolbox.qrSvgSaved'), duration: 1800 });
    } catch (error) {
      this.toolOutput = this.toolOutput + '\n' + this.t('toolbox.qrSvgFailed');
      promptAction.showToast({ message: this.t('toolbox.qrSvgFailed'), duration: 1800 });
    } finally {
      if (fs.accessSync(cachePath)) {
        fs.unlinkSync(cachePath);
      }
      this.qrExporting = false;
    }
  }

  private async verifySavedText(uri: string, expected: string, verifyPath: string): Promise<boolean> {
    const source: fs.File = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    try {
      await fs.copyFile(source.fd, verifyPath);
    } finally {
      fs.closeSync(source);
    }
    try {
      const actual: string = fs.readTextSync(verifyPath);
      return actual === expected;
    } finally {
      if (fs.accessSync(verifyPath)) {
        fs.unlinkSync(verifyPath);
      }
    }
  }

  private async readSelectedText(label: string): Promise<string> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const selectedUris: Array<string> = await documentPicker.select(options);
    if (selectedUris.length === 0) {
      return '';
    }
    const cachePath: string = context.cacheDir + '/opentabssh-toolbox-' + label.replace(/\s+/g, '-') + '-' +
      new Date().getTime().toString() + '.txt';
    const source: fs.File = fs.openSync(selectedUris[0], fs.OpenMode.READ_ONLY);
    try {
      await fs.copyFile(source.fd, cachePath);
    } finally {
      fs.closeSync(source);
    }
    try {
      return fs.readTextSync(cachePath);
    } finally {
      if (fs.accessSync(cachePath)) {
        fs.unlinkSync(cachePath);
      }
    }
  }

  private appendBits(bits: number[], value: number, length: number): void {
    for (let i = length - 1; i >= 0; i--) {
      bits.push((value >>> i) & 1);
    }
  }

  private gfMul(left: number, right: number): number {
    let x: number = left;
    let y: number = right;
    let output: number = 0;
    while (y > 0) {
      if ((y & 1) !== 0) {
        output ^= x;
      }
      x <<= 1;
      if ((x & 0x100) !== 0) {
        x ^= 0x11D;
      }
      y >>>= 1;
    }
    return output & 0xFF;
  }

  private gfPow(power: number): number {
    let output: number = 1;
    for (let i = 0; i < power; i++) {
      output = this.gfMul(output, 2);
    }
    return output;
  }

  private rsGenerator(degree: number): number[] {
    let result: number[] = [1];
    for (let i = 0; i < degree; i++) {
      const next: number[] = [];
      for (let j = 0; j < result.length + 1; j++) {
        next.push(0);
      }
      const root: number = this.gfPow(i);
      for (let j = 0; j < result.length; j++) {
        next[j] ^= result[j];
        next[j + 1] ^= this.gfMul(result[j], root);
      }
      result = next;
    }
    return result;
  }

  private reedSolomonRemainder(data: number[], degree: number): number[] {
    const generator: number[] = this.rsGenerator(degree);
    const message: number[] = [];
    for (let i = 0; i < data.length; i++) {
      message.push(data[i]);
    }
    for (let i = 0; i < degree; i++) {
      message.push(0);
    }
    for (let i = 0; i < data.length; i++) {
      const factor: number = message[i];
      if (factor === 0) {
        continue;
      }
      for (let j = 0; j < generator.length; j++) {
        message[i + j] ^= this.gfMul(generator[j], factor);
      }
    }
    return message.slice(message.length - degree);
  }

  private setQrFunctionModule(modules: boolean[][], reserved: boolean[][], row: number, col: number,
    dark: boolean): void {
    if (row < 0 || col < 0 || row >= modules.length || col >= modules.length) {
      return;
    }
    modules[row][col] = dark;
    reserved[row][col] = true;
  }

  private drawQrFinder(modules: boolean[][], reserved: boolean[][], row: number, col: number): void {
    for (let dy = -1; dy <= 7; dy++) {
      for (let dx = -1; dx <= 7; dx++) {
        const r: number = row + dy;
        const c: number = col + dx;
        const inPattern: boolean = dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6;
        const dark: boolean = inPattern && (dx === 0 || dx === 6 || dy === 0 || dy === 6 ||
          (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4));
        this.setQrFunctionModule(modules, reserved, r, c, dark);
      }
    }
  }

  private drawQrAlignment(modules: boolean[][], reserved: boolean[][], center: number): void {
    for (let dy = -2; dy <= 2; dy++) {
      for (let dx = -2; dx <= 2; dx++) {
        const distance: number = Math.max(Math.abs(dx), Math.abs(dy));
        this.setQrFunctionModule(modules, reserved, center + dy, center + dx, distance === 0 || distance === 2);
      }
    }
  }

  private reserveQrFormatAreas(modules: boolean[][], reserved: boolean[][]): void {
    const size: number = modules.length;
    for (let i = 0; i <= 8; i++) {
      this.setQrFunctionModule(modules, reserved, 8, i, false);
      this.setQrFunctionModule(modules, reserved, i, 8, false);
    }
    for (let i = 0; i < 8; i++) {
      this.setQrFunctionModule(modules, reserved, size - 1 - i, 8, false);
    }
    for (let i = 8; i < 15; i++) {
      this.setQrFunctionModule(modules, reserved, 8, size - 15 + i, false);
    }
  }

  private qrFormatBits(): number {
    const data: number = (1 << 3);
    let bits: number = data << 10;
    for (let i = 14; i >= 10; i--) {
      if (((bits >>> i) & 1) !== 0) {
        bits ^= 0x537 << (i - 10);
      }
    }
    return ((data << 10) | bits) ^ 0x5412;
  }

  private qrBit(value: number, index: number): boolean {
    return ((value >>> index) & 1) !== 0;
  }

  private drawQrFormatBits(modules: boolean[][], reserved: boolean[][]): void {
    const size: number = modules.length;
    const bits: number = this.qrFormatBits();
    for (let i = 0; i <= 5; i++) {
      this.setQrFunctionModule(modules, reserved, 8, i, this.qrBit(bits, i));
    }
    this.setQrFunctionModule(modules, reserved, 8, 7, this.qrBit(bits, 6));
    this.setQrFunctionModule(modules, reserved, 8, 8, this.qrBit(bits, 7));
    this.setQrFunctionModule(modules, reserved, 7, 8, this.qrBit(bits, 8));
    for (let i = 9; i < 15; i++) {
      this.setQrFunctionModule(modules, reserved, 14 - i, 8, this.qrBit(bits, i));
    }
    for (let i = 0; i < 8; i++) {
      this.setQrFunctionModule(modules, reserved, size - 1 - i, 8, this.qrBit(bits, i));
    }
    for (let i = 8; i < 15; i++) {
      this.setQrFunctionModule(modules, reserved, 8, size - 15 + i, this.qrBit(bits, i));
    }
  }

  private buildQrMatrix(payload: string): QrMatrixResult {
    const bytes: number[] = this.utf8Bytes(payload);
    if (bytes.length > 32) {
      throw new Error(this.t('toolbox.qrTooLong'));
    }
    const version: number = 2;
    const size: number = 25;
    const dataCodewords: number = 34;
    const eccCodewords: number = 10;
    const dataBits: number[] = [];
    this.appendBits(dataBits, 0x4, 4);
    this.appendBits(dataBits, bytes.length, 8);
    for (let i = 0; i < bytes.length; i++) {
      this.appendBits(dataBits, bytes[i], 8);
    }
    const capacityBits: number = dataCodewords * 8;
    const terminator: number = Math.min(4, capacityBits - dataBits.length);
    this.appendBits(dataBits, 0, terminator);
    while (dataBits.length % 8 !== 0) {
      dataBits.push(0);
    }
    const data: number[] = [];
    for (let i = 0; i < dataBits.length; i += 8) {
      let value: number = 0;
      for (let j = 0; j < 8; j++) {
        value = (value << 1) | dataBits[i + j];
      }
      data.push(value);
    }
    const pads: number[] = [0xEC, 0x11];
    let padIndex: number = 0;
    while (data.length < dataCodewords) {
      data.push(pads[padIndex % 2]);
      padIndex++;
    }
    const ecc: number[] = this.reedSolomonRemainder(data, eccCodewords);
    const codewords: number[] = data.concat(ecc);
    const bits: number[] = [];
    for (let i = 0; i < codewords.length; i++) {
      this.appendBits(bits, codewords[i], 8);
    }
    const modules: boolean[][] = [];
    const reserved: boolean[][] = [];
    for (let row = 0; row < size; row++) {
      const moduleRow: boolean[] = [];
      const reservedRow: boolean[] = [];
      for (let col = 0; col < size; col++) {
        moduleRow.push(false);
        reservedRow.push(false);
      }
      modules.push(moduleRow);
      reserved.push(reservedRow);
    }
    this.drawQrFinder(modules, reserved, 0, 0);
    this.drawQrFinder(modules, reserved, 0, size - 7);
    this.drawQrFinder(modules, reserved, size - 7, 0);
    for (let i = 8; i < size - 8; i++) {
      this.setQrFunctionModule(modules, reserved, 6, i, i % 2 === 0);
      this.setQrFunctionModule(modules, reserved, i, 6, i % 2 === 0);
    }
    this.drawQrAlignment(modules, reserved, 18);
    this.setQrFunctionModule(modules, reserved, 4 * version + 9, 8, true);
    this.reserveQrFormatAreas(modules, reserved);
    let bitIndex: number = 0;
    let upward: boolean = true;
    for (let col = size - 1; col >= 1; col -= 2) {
      if (col === 6) {
        col--;
      }
      for (let rowOffset = 0; rowOffset < size; rowOffset++) {
        const row: number = upward ? size - 1 - rowOffset : rowOffset;
        for (let c = 0; c < 2; c++) {
          const x: number = col - c;
          if (reserved[row][x]) {
            continue;
          }
          let dark: boolean = bitIndex < bits.length && bits[bitIndex] === 1;
          bitIndex++;
          if ((row + x) % 2 === 0) {
            dark = !dark;
          }
          modules[row][x] = dark;
        }
      }
      upward = !upward;
    }
    this.drawQrFormatBits(modules, reserved);
    const output: string[] = [];
    for (let row = -4; row < size + 4; row++) {
      let line: string = '';
      for (let col = -4; col < size + 4; col++) {
        const dark: boolean = row >= 0 && row < size && col >= 0 && col < size && modules[row][col];
        line += dark ? '##' : '..';
      }
      output.push(line);
    }
    return { version: version, size: size, dataCodewords: dataCodewords, eccCodewords: eccCodewords, lines: output };
  }

  @Builder
  Header() {
    Row() {
      Row() {
        Stack() {
          Image($rawfile('ft_back.svg'))
            .width(22)
            .height(22)
            .colorFilter(createIconColorFilter(this.activeToolKey.length > 0 ? this.textMuted() : this.textPrimary()))
          if (this.activeToolKey.length > 0) {
            Image($rawfile('iconoir_slash.svg'))
              .width(22)
              .height(22)
              .colorFilter(createIconColorFilter(this.textMuted()))
          }
        }
      }
      .width(44)
      .height(44)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.elevatedBg())
      .borderRadius(22)
      .onClick(() => {
        if (this.activeToolKey.length === 0) router.back();
      })

      Text(this.t('toolbox.title'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.textPrimary())
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      if (this.activeToolKey.length > 0) {
        Row() {
          Image($rawfile('iconoir_xmark.svg')).width(22).height(22)
            .colorFilter(createIconColorFilter(this.textPrimary()))
        }.width(44).height(44).justifyContent(FlexAlign.Center)
          .backgroundColor(this.elevatedBg()).borderRadius(22)
          .onClick(() => this.closeTool())
      } else {
        Blank().width(44)
      }
    }
    .width('100%')
    .height(50)
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })
    .padding({ left: 18, right: 18, top: 8 })
  }

  @Builder
  LocalInfoCard() {
    Row({ space: 10 }) {
        Image($rawfile('iconoir_dashboard_dots.svg')).width(21).height(21)
        .colorFilter(createIconColorFilter(this.accentColor))
      Column({ space: 2 }) {
        Text(this.t('toolbox.remoteConsole')).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(this.textPrimary())
        Text(this.debugRunning && this.debugAddress.length > 0 ?
          this.debugAddress + ' · ' + this.t('toolbox.accessToken') + this.debugToken :
          this.t('toolbox.remoteConsoleStarting')).fontSize(11).fontColor(this.textSecond())
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Circle().width(8).height(8).fill(this.debugRunning ? '#22C55E' : '#EF4444')
      Text(this.debugClientCount > 0 ? this.debugClientCount.toString() :
        (this.debugRunning ? this.t('toolbox.listening') : this.t('toolbox.offline')))
        .fontSize(12).fontColor(this.debugRunning ? AppTheme.successText(this.themeMode) :
          AppTheme.dangerText(this.themeMode))
    }
    .width('92%')
    .height(58)
    .padding({ left: 14, right: 14 })
    .backgroundColor(this.cardBg())
    .border({ width: 1, color: AppTheme.line(this.themeMode) })
    .borderRadius(14)
    .margin({ top: 8 })
  }

  private async speedDownloadStream(url: string, index: number): Promise<number> {
    const request: http.HttpRequest = http.createHttp();
    try {
      const separator: string = url.includes('?') ? '&' : '?';
      const response: http.HttpResponse = await request.request(url + separator + 'stream=' + index.toString() +
        '&r=' + new Date().getTime().toString(), {
        method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER,
        readTimeout: 30000, connectTimeout: 6000,
        header: { 'Cache-Control': 'no-cache' }
      });
      return this.responseBytes(response.result);
    } finally {
      request.destroy();
    }
  }

  private async speedUploadStream(url: string, payload: string, index: number): Promise<number> {
    const request: http.HttpRequest = http.createHttp();
    try {
      const separator: string = url.includes('?') ? '&' : '?';
      await request.request(url + separator + 'stream=' + index.toString(), {
        method: http.RequestMethod.POST, expectDataType: http.HttpDataType.STRING, extraData: payload,
        readTimeout: 30000, connectTimeout: 6000,
        header: { 'Content-Type': 'application/octet-stream', 'Cache-Control': 'no-cache' }
      });
      return this.utf8Bytes(payload).length;
    } finally {
      request.destroy();
    }
  }

  private qrPngFileName(): string {
    const date: Date = new Date();
    return 'opentabssh-' + (this.codeMode === 'barcode' ? 'barcode-' : 'qr-') +
      date.getFullYear().toString() + this.pad(date.getMonth() + 1) + this.pad(date.getDate()) + '-' +
      this.pad(date.getHours()) + this.pad(date.getMinutes()) + this.pad(date.getSeconds()) + '.png';
  }

  private async saveQrPreview(): Promise<void> {
    if (this.qrExporting || (this.qrRows.length === 0 && this.generatedCodeImage === undefined)) return;
    this.qrExporting = true;
    let pixelMap: image.PixelMap | undefined = undefined;
    try {
      pixelMap = await componentSnapshot.get('qr-export-preview');
      const packer: image.ImagePacker = image.createImagePacker();
      let png: ArrayBuffer;
      try {
        png = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
      } finally {
        packer.release();
      }
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const pickerView: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      options.newFileNames = [this.qrPngFileName()];
      const destinations: string[] = await pickerView.save(options);
      if (destinations.length === 0) return;
      const output: fs.File = fs.openSync(destinations[0], fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try { fs.writeSync(output.fd, png); } finally { fs.closeSync(output); }
      this.toolOutput += '\n' + this.t('toolbox.qrPngSaved');
      promptAction.showToast({ message: this.t('toolbox.qrPngSaved'), duration: 1800 });
    } catch (error) {
      this.toolOutput += '\n' + this.t('toolbox.qrPngFailed');
      promptAction.showToast({ message: this.t('toolbox.qrPngFailed'), duration: 1800 });
    } finally {
      if (pixelMap !== undefined) {
        try { pixelMap.release(); } catch (error) {}
      }
      this.qrExporting = false;
    }
  }

  private correctionLevel(): generateBarcode.ErrorCorrectionLevel {
    if (this.qrCorrection === 'L') return generateBarcode.ErrorCorrectionLevel.LEVEL_L;
    if (this.qrCorrection === 'Q') return generateBarcode.ErrorCorrectionLevel.LEVEL_Q;
    if (this.qrCorrection === 'H') return generateBarcode.ErrorCorrectionLevel.LEVEL_H;
    return generateBarcode.ErrorCorrectionLevel.LEVEL_M;
  }

  private codePixelColor(payload: string): number {
    const colors: number[] = [0xFF2563EB, 0xFF7C3AED, 0xFF059669, 0xFFEA580C, 0xFFE11D48];
    if (this.qrColorMode === 'blue') return colors[0];
    if (this.qrColorMode === 'purple') return colors[1];
    if (this.qrColorMode === 'green') return colors[2];
    if (this.qrColorMode === 'orange') return colors[3];
    if (this.qrColorMode === 'black') return 0xFF111827;
    let hash: number = 0;
    for (let index = 0; index < payload.length; index++) hash = (hash * 31 + payload.charCodeAt(index)) >>> 0;
    return colors[hash % colors.length];
  }

  private barcodeModuleColor(payload: string): number {
    return AppTheme.isDark(this.themeMode) ? 0xFFFFFFFF : this.codePixelColor(payload);
  }

  private barcodeCanvasColor(): number {
    // Keep the bitmap visually continuous with the elevated preview container.
    return AppTheme.isDark(this.themeMode) ? 0xFF252A33 : 0xFFF7FAFF;
  }

  private qrCanvasColor(): number {
    return AppTheme.isDark(this.themeMode) ? 0xFF252A33 : 0xFFF7FAFF;
  }

  private qrForegroundColor(payload: string, x: number, y: number, width: number, height: number): number {
    if (this.qrColorMode === 'black') return AppTheme.isDark(this.themeMode) ? 0xFFF8FAFC : 0xFF111827;
    if (this.qrColorMode !== 'colorful') return this.codePixelColor(payload);
    const denominator: number = Math.max(1, width + height - 2);
    const hex: string = this.rainbowHex(((x + y) / denominator) * 330);
    return 0xFF000000 | Number.parseInt(hex.substring(1), 16);
  }

  private argbChannels(color: number): number[] {
    // PixelMaps created from a raw buffer are BGRA on the target HarmonyOS device even when the
    // public option is RGBA_8888. Writing B,G,R keeps the rendered color equal to the ARGB value.
    return [color & 0xFF, (color >>> 8) & 0xFF, (color >>> 16) & 0xFF, (color >>> 24) & 0xFF];
  }

  private async normalizeBarcodeColors(pixelMap: image.PixelMap, payload: string): Promise<image.PixelMap> {
    const info: image.ImageInfo = await pixelMap.getImageInfo();
    const width: number = info.size.width;
    const height: number = info.size.height;
    if (width <= 0 || height <= 0) return pixelMap;
    const bytes: Uint8Array = new Uint8Array(width * height * 4);
    await pixelMap.readPixelsToBuffer(bytes.buffer);
    // ScanKit output color roles vary between device releases. A corner is always in the quiet
    // zone, so use its actual pixel as the background reference instead of trusting option names.
    const cornerRed: number = bytes[0];
    const cornerGreen: number = bytes[1];
    const cornerBlue: number = bytes[2];
    const background: number[] = this.argbChannels(this.barcodeCanvasColor());
    const foreground: number[] = this.argbChannels(this.barcodeModuleColor(payload));
    for (let index = 0; index + 3 < bytes.length; index += 4) {
      const redDelta: number = bytes[index] - cornerRed;
      const greenDelta: number = bytes[index + 1] - cornerGreen;
      const blueDelta: number = bytes[index + 2] - cornerBlue;
      const isBackground: boolean = redDelta * redDelta + greenDelta * greenDelta + blueDelta * blueDelta < 900;
      const target: number[] = isBackground ? background : foreground;
      bytes[index] = target[0];
      bytes[index + 1] = target[1];
      bytes[index + 2] = target[2];
      bytes[index + 3] = target[3];
    }
    return await image.createPixelMap(bytes.buffer, {
      size: { width: width, height: height },
      pixelFormat: image.PixelMapFormat.RGBA_8888,
      editable: false
    });
  }

  private async normalizeQrPixelMap(pixelMap: image.PixelMap, payload: string): Promise<image.PixelMap> {
    const info: image.ImageInfo = await pixelMap.getImageInfo();
    const width: number = info.size.width;
    const height: number = info.size.height;
    if (width <= 0 || height <= 0) return pixelMap;
    const bytes: Uint8Array = new Uint8Array(width * height * 4);
    await pixelMap.readPixelsToBuffer(bytes.buffer);
    const cornerRed: number = bytes[0];
    const cornerGreen: number = bytes[1];
    const cornerBlue: number = bytes[2];
    const background: number[] = this.argbChannels(this.qrCanvasColor());
    const grid: number[] = this.detectQrGrid(bytes, width, height, cornerRed, cornerGreen, cornerBlue);
    for (let index = 0; index + 3 < bytes.length; index += 4) {
      const redDelta: number = bytes[index] - cornerRed;
      const greenDelta: number = bytes[index + 1] - cornerGreen;
      const blueDelta: number = bytes[index + 2] - cornerBlue;
      let isBackground: boolean = redDelta * redDelta + greenDelta * greenDelta + blueDelta * blueDelta < 900;
      const pixel: number = index / 4;
      const x: number = pixel % width;
      const y: number = Math.floor(pixel / width);
      if (!isBackground && this.qrStyle !== 'square' && grid[0] > 2) {
        const pitch: number = grid[0];
        const moduleX: number = Math.floor((x - grid[1]) / pitch);
        const moduleY: number = Math.floor((y - grid[2]) / pitch);
        const localX: number = ((x - grid[1]) % pitch + pitch) % pitch;
        const localY: number = ((y - grid[2]) % pitch + pitch) % pitch;
        const center: number = (pitch - 1) / 2;
        if (this.qrStyle === 'dot') {
          const dx: number = localX - center;
          const dy: number = localY - center;
          isBackground = dx * dx + dy * dy > pitch * pitch * 0.23;
        } else {
          const inset: number = Math.max(1, Math.floor(pitch * 0.18));
          const cornerX: number = Math.min(localX, pitch - 1 - localX);
          const cornerY: number = Math.min(localY, pitch - 1 - localY);
          if (cornerX < inset && cornerY < inset) {
            const dx: number = inset - cornerX;
            const dy: number = inset - cornerY;
            isBackground = dx * dx + dy * dy > inset * inset;
          }
        }
      }
      const target: number[] = isBackground ? background : this.argbChannels(
        this.qrForegroundColor(payload, x, y, width, height));
      bytes[index] = target[0];
      bytes[index + 1] = target[1];
      bytes[index + 2] = target[2];
      bytes[index + 3] = target[3];
    }
    return await image.createPixelMap(bytes.buffer, {
      size: { width: width, height: height },
      pixelFormat: image.PixelMapFormat.RGBA_8888,
      editable: false
    });
  }

  private detectQrGrid(bytes: Uint8Array, width: number, height: number,
    cornerRed: number, cornerGreen: number, cornerBlue: number): number[] {
    const histogram: number[] = new Array<number>(48).fill(0);
    let firstX: number = width;
    let firstY: number = height;
    let lastX: number = 0;
    let lastY: number = 0;
    for (let y = 0; y < height; y += 2) {
      let previous: boolean = false;
      let run: number = 0;
      for (let x = 0; x < width; x++) {
        const index: number = (y * width + x) * 4;
        const dr: number = bytes[index] - cornerRed;
        const dg: number = bytes[index + 1] - cornerGreen;
        const db: number = bytes[index + 2] - cornerBlue;
        const foreground: boolean = dr * dr + dg * dg + db * db >= 900;
        if (foreground) {
          firstX = Math.min(firstX, x); firstY = Math.min(firstY, y);
          lastX = Math.max(lastX, x); lastY = Math.max(lastY, y);
        }
        if (x === 0 || foreground === previous) {
          run++;
        } else {
          if (run >= 3 && run < histogram.length) histogram[run]++;
          run = 1;
        }
        previous = foreground;
      }
      if (run >= 3 && run < histogram.length) histogram[run]++;
    }
    let pitch: number = 0;
    let best: number = 0;
    for (let size = 4; size < histogram.length; size++) {
      if (histogram[size] > best) { best = histogram[size]; pitch = size; }
    }
    return [pitch, firstX, firstY, lastX, lastY];
  }

  private async generateVisualCode(): Promise<void> {
    const validationError: string = this.qrValidationError();
    if (validationError.length > 0) {
      this.generatedCodeImage = undefined;
      this.qrRows = [];
      this.qrSvgText = '';
      this.toolOutput = validationError;
      return;
    }
    const payload: string = this.qrFormPayload();
    if (payload.length === 0) {
      this.toolOutput = this.t('toolbox.qrFormRequired');
      this.generatedCodeImage = undefined;
      return;
    }
    try {
      const generatedImage: image.PixelMap = await generateBarcode.createBarcode(payload, {
        scanType: this.codeMode === 'barcode' ? scanCore.ScanType.CODE128_CODE : scanCore.ScanType.QR_CODE,
        width: this.codeMode === 'barcode' ? 720 : 520,
        height: this.codeMode === 'barcode' ? 260 : 520,
        // Real-device output shows that pixelMapColor paints the quiet zone and backgroundColor
        // paints the encoded modules. Match the barcode canvas to its surrounding container; in
        // dark mode use white bars, while light mode preserves the selected original color.
        backgroundColor: 0xFF000000,
        pixelMapColor: 0xFFFFFFFF,
        margin: 4,
        level: this.codeMode === 'qr' ? this.correctionLevel() : undefined
      });
      let verified: boolean = false;
      if (this.codeMode === 'barcode') {
        // Verify the standards-compliant black-on-white source before applying the requested
        // dark-theme inverse presentation.
        verified = await this.verifyGeneratedCode(generatedImage, payload);
        this.generatedCodeImage = await this.normalizeBarcodeColors(generatedImage, payload);
        generatedImage.release();
      } else {
        verified = await this.verifyGeneratedCode(generatedImage, payload);
        this.generatedCodeImage = await this.normalizeQrPixelMap(generatedImage, payload);
        generatedImage.release();
      }
      this.qrRows = [];
      this.qrSvgText = '';
      if (this.codeMode === 'qr') {
        try {
          const styledQr: QrMatrixResult = this.buildQrMatrix(payload);
          this.qrRows = this.qrVisualRows(styledQr.lines);
        } catch (error) {
          // Long payloads remain available through the system-generated image.
        }
      }
      this.toolOutput = this.t(this.codeMode === 'qr' ? 'toolbox.qrGeneratedSimple' : 'toolbox.barcodeGenerated');
      this.toolOutput += '\n' + this.t(verified ? 'toolbox.codeVerifyPassed' : 'toolbox.codeVerifyFailed');
    } catch (error) {
      this.generatedCodeImage = undefined;
      if (this.codeMode === 'qr' && this.errorMessage(error as Error).indexOf('Emulator is not supported') >= 0) {
        // ScanKit does not create codes on the emulator. Keep QR generation useful there by falling back to
        // the application's own matrix renderer; physical devices still use ScanKit and the decode self-test.
        this.generateQrPayload();
      } else {
        this.qrRows = [];
        this.qrSvgText = '';
        this.toolOutput = this.t('toolbox.convertError') + this.errorMessage(error as Error);
      }
    }
  }

  private async verifyGeneratedCode(pixelMap: image.PixelMap, expected: string): Promise<boolean> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const path: string = context.cacheDir + '/generated-code-self-test.png';
    const packer: image.ImagePacker = image.createImagePacker();
    try {
      const packed: ArrayBuffer = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
      const output = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      try { fs.writeSync(output.fd, packed); } finally { fs.closeSync(output); }
      const results: scanBarcode.ScanResult[] = await detectBarcode.decode({ uri: path });
      return results.some((item: scanBarcode.ScanResult) => item.originalValue === expected);
    } catch (error) {
      return false;
    } finally {
      try { packer.release(); } catch (error) {}
      try { fs.unlinkSync(path); } catch (error) {}
    }
  }

  private activeTool(): ToolboxItem | undefined {
    return this.tools.find((item: ToolboxItem) => item.titleKey === this.activeToolKey);
  }

  private activeToolColor(): string {
    const item: ToolboxItem | undefined = this.activeTool();
    return item === undefined ? this.accentColor : item.color;
  }

  private activeToolIcon(): Resource {
    const item: ToolboxItem | undefined = this.activeTool();
    return item === undefined ? $rawfile('iconoir_toolbox.svg') : item.icon;
  }

  private activeToolSubtitle(): string {
    const item: ToolboxItem | undefined = this.activeTool();
    return item === undefined ? '' : this.t(item.subtitleKey);
  }

  @Builder
  SearchBox() {
    Row() {
        Image($rawfile('iconoir_activity.svg'))
        .width(18)
        .height(18)
        .colorFilter(createIconColorFilter(this.textMuted()))
        .margin({ right: 8 })
      TextInput({ placeholder: this.t('toolbox.search'), text: this.keyword })
        .fontSize(14)
        .fontColor(this.textPrimary())
        .placeholderColor(this.textMuted())
        .backgroundColor(Color.Transparent)
        .layoutWeight(1)
        .height(40)
        .onChange((value: string) => {
          this.keyword = value;
        })
    }
    .layoutWeight(1)
    .height(44)
    .padding({ left: 12, right: 12 })
    .backgroundColor(this.elevatedBg())
    .borderRadius(14)
    .margin({ right: 10 })
  }

  @Builder
  CategorySelector() {
    Button(this.categoryTitle(this.selectedCategory))
      .width(86)
      .height(44)
      .fontSize(13)
      .fontWeight(FontWeight.Medium)
      .fontColor(AppTheme.controlText(this.themeMode))
      .backgroundColor(this.buttonSoftBg())
      .borderRadius(14)
      .bindMenu(this.categoryMenu(), {
        placement: Placement.BottomRight,
        showInSubWindow: false,
        backgroundColor: this.cardBg()
      })
  }

  @Builder
  ToolCard(item: ToolboxItem) {
    Column({ space: 1 }) {
      Row() {
        Image(item.icon)
          .width(24)
          .height(24)
          .colorFilter(createIconColorFilter(item.color))
      }
      .width(38)
      .height(30)
      .justifyContent(FlexAlign.Center)

      Text(this.toolShortTitle(item))
        .width(38)
        .fontSize(8)
        .fontColor(this.textSecond())
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('15%')
    .height(48)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(Color.Transparent)
    .border({ width: this.activeToolKey === item.titleKey ? 1 : 0,
      color: this.activeToolKey === item.titleKey ? this.accentColor : Color.Transparent })
    .borderRadius(11)
    .margin({ right: 5, bottom: 5 })
    .onClick(() => this.openTool(item))
  }

  @Builder
  ActionButton(title: string, selected: boolean, action: () => void) {
    Button(title)
      .height(34)
      .fontSize(12)
      .fontColor(AppTheme.controlText(this.themeMode))
      .backgroundColor(this.buttonSoftBg())
      .borderRadius(17)
      .margin({ right: 8, bottom: 8 })
      .onClick(action)
  }

  @Builder
  ToolInputBox(placeholder: string) {
    TextArea({ placeholder: placeholder, text: this.toolInput })
      .height(86)
      .fontSize(13)
      .fontColor(this.textPrimary())
      .placeholderColor(this.textMuted())
      .backgroundColor(this.elevatedBg())
      .borderRadius(12)
      .padding({ left: 12, right: 12 })
      .onChange((value: string) => {
        this.toolInput = value;
      })
  }

  @Builder
  QrPreview() {
    if (this.codeMode === 'qr' && this.qrRows.length > 0) {
      Column({ space: 10 }) {
        Stack() {
          Column() {
            ForEach(this.qrRows, (row: QrVisualRow) => {
              Row() {
                ForEach(row.cells, (cell: QrVisualCell) => {
                  if (cell.dark) {
                    if (this.qrStyle === 'dot') {
                      Circle().width(7).height(7).fill(this.qrModuleColor(cell.key))
                    } else {
                      Blank().width(7).height(7).backgroundColor(this.qrModuleColor(cell.key))
                        .borderRadius(this.qrStyle === 'pixel' ? 2 : 0)
                    }
                  } else {
                    Blank().width(7).height(7).backgroundColor(this.qrCanvasBg())
                  }
                }, (cell: QrVisualCell) => cell.key)
              }.height(7)
            }, (row: QrVisualRow) => row.key)
          }.padding(14).backgroundColor(this.qrCanvasBg()).borderRadius(10)
          if (this.qrLogo === 'import' && this.qrLogoUri.length > 0) {
            Row() {
              Image(this.qrLogoUri).width(32).height(32).objectFit(ImageFit.Cover).borderRadius(7)
            }.width(44).height(44).justifyContent(FlexAlign.Center)
              .backgroundColor(this.qrCanvasBg()).borderRadius(10)
          }
        }.id('qr-export-preview')
        Text(this.t('toolbox.qrPreview')).fontSize(12).fontColor(this.textMuted())
      }.width('100%').alignItems(HorizontalAlign.Center)
    } else if (this.generatedCodeImage !== undefined) {
      Column({ space: 10 }) {
        Stack() {
          Image(this.generatedCodeImage)
            .width(this.codeMode === 'barcode' ? '100%' : 232)
            .height(this.codeMode === 'barcode' ? 112 : 232)
            .objectFit(ImageFit.Contain)
            .borderRadius(0)
          if (this.codeMode === 'qr' && this.qrLogo === 'import' && this.qrLogoUri.length > 0) {
            Row() {
              Image(this.qrLogoUri).width(32).height(32).objectFit(ImageFit.Cover).borderRadius(7)
            }.width(44).height(44).justifyContent(FlexAlign.Center)
              .backgroundColor(this.qrCanvasBg()).borderRadius(10)
          }
        }.width('100%').height(this.codeMode === 'barcode' ? 126 : 246).id('qr-export-preview')
        Text(this.t(this.codeMode === 'barcode' ? 'toolbox.barcodePreview' : 'toolbox.qrPreview'))
          .fontSize(12).fontColor(this.textMuted())
      }.width('100%')
    }
  }

  private qrModuleColor(key: string): string {
    if (this.qrColorMode === 'blue') return AppTheme.isDark(this.themeMode) ? '#60A5FA' : '#2563EB';
    if (this.qrColorMode === 'purple') return AppTheme.isDark(this.themeMode) ? '#A78BFA' : '#7C3AED';
    if (this.qrColorMode === 'green') return AppTheme.isDark(this.themeMode) ? '#34D399' : '#059669';
    if (this.qrColorMode === 'orange') return AppTheme.isDark(this.themeMode) ? '#FB923C' : '#EA580C';
    if (this.qrColorMode === 'black') return AppTheme.isDark(this.themeMode) ? '#F8FAFC' : '#111827';
    const parts: string[] = key.split('-');
    const row: number = parts.length > 0 ? Number(parts[0]) : 0;
    const col: number = parts.length > 1 ? Number(parts[1]) : 0;
    const denominator: number = Math.max(1, (this.qrRows.length - 1) * 2);
    return this.rainbowHex(((row + col) / denominator) * 330);
  }

  private rainbowHex(hue: number): string {
    const chroma: number = 0.78;
    const segment: number = hue / 60;
    const x: number = chroma * (1 - Math.abs(segment % 2 - 1));
    let red: number = 0;
    let green: number = 0;
    let blue: number = 0;
    if (segment < 1) { red = chroma; green = x; }
    else if (segment < 2) { red = x; green = chroma; }
    else if (segment < 3) { green = chroma; blue = x; }
    else if (segment < 4) { green = x; blue = chroma; }
    else if (segment < 5) { red = x; blue = chroma; }
    else { red = chroma; blue = x; }
    const offset: number = 0.10;
    return '#' + this.hexByte((red + offset) * 255) + this.hexByte((green + offset) * 255) +
      this.hexByte((blue + offset) * 255);
  }

  private hexByte(value: number): string {
    const bounded: number = Math.max(0, Math.min(255, Math.round(value)));
    const text: string = bounded.toString(16).toUpperCase();
    return text.length === 1 ? '0' + text : text;
  }

  private qrCanvasBg(): string {
    this.effectiveTheme;
    return AppTheme.elevatedBg(this.themeMode);
  }

  @Builder
  QrOptionSelector(optionKey: string, color: string, menu: MenuElement[]) {
    Row({ space: 6 }) {
      Circle().width(8).height(8).fill(color)
      Text(this.qrOptionLabel(optionKey)).fontSize(10).fontColor(this.textMuted())
      Text(this.qrOptionValue(optionKey)).fontSize(12).fontWeight(FontWeight.Medium).fontColor(color).layoutWeight(1)
      Image($rawfile('ft_up.svg')).width(13).height(13).rotate({ angle: 180 })
        .colorFilter(createIconColorFilter(color))
    }.width('48%').height(38).padding({ left: 10, right: 9 }).margin({ right: 6, bottom: 7 })
      .backgroundColor(this.elevatedBg()).borderRadius(11)
      .id('qr-option-' + optionKey + '-' + this.qrOptionRevision.toString())
      .bindMenu(menu, { placement: Placement.Bottom, showInSubWindow: false, backgroundColor: this.cardBg() })
  }

  private qrOptionLabel(optionKey: string): string {
    if (optionKey === 'template') return this.t('toolbox.qrTemplateTitle');
    if (optionKey === 'correction') return this.t('toolbox.qrCorrectionTitle');
    if (optionKey === 'style') return this.t('toolbox.qrStyleTitle');
    if (optionKey === 'logo') return this.t('toolbox.qrLogoTitle');
    return this.t('toolbox.qrColorTitle');
  }

  private qrOptionValue(optionKey: string): string {
    if (optionKey === 'template') return this.qrTemplateLabel(this.qrTemplateMode);
    if (optionKey === 'correction') return this.qrCorrection;
    if (optionKey === 'style') return this.qrStyleLabel(this.qrStyle);
    if (optionKey === 'logo') return this.qrLogoLabel(this.qrLogo);
    return this.qrColorLabel(this.qrColorMode);
  }

  @Builder
  QrField(label: string, value: string, changed: (value: string) => void) {
    Column({ space: 5 }) {
      Text(label).fontSize(12).fontColor(this.textSecond()).width('100%')
      TextInput({ placeholder: label, text: value })
        .height(42).fontSize(14).fontColor(this.textPrimary()).placeholderColor(this.textMuted())
        .backgroundColor(this.elevatedBg()).borderRadius(11).padding({ left: 12, right: 12 })
        .onChange(changed)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  QrFormFields() {
    Column({ space: 10 }) {
      if (this.qrTemplateMode === 'contact') {
        this.QrField(this.t('toolbox.qrNameField'), this.qrContactName, (value: string) => this.qrContactName = value)
        this.QrField(this.t('toolbox.qrPhoneField'), this.qrContactPhone, (value: string) => this.qrContactPhone = value)
      } else if (this.qrTemplateMode === 'email') {
        this.QrField(this.t('toolbox.qrEmailField'), this.qrEmailAddress, (value: string) => this.qrEmailAddress = value)
        this.QrField(this.t('toolbox.qrSubjectField'), this.qrEmailSubject, (value: string) => this.qrEmailSubject = value)
        this.QrField(this.t('toolbox.qrContentField'), this.qrEmailBody, (value: string) => this.qrEmailBody = value)
      } else if (this.qrTemplateMode === 'sms') {
        this.QrField(this.t('toolbox.qrPhoneField'), this.qrSmsPhone, (value: string) => this.qrSmsPhone = value)
        this.QrField(this.t('toolbox.qrContentField'), this.qrSmsBody, (value: string) => this.qrSmsBody = value)
      } else if (this.qrTemplateMode === 'wifi') {
        this.QrField(this.t('toolbox.qrWifiNameField'), this.qrWifiName, (value: string) => this.qrWifiName = value)
        this.QrField(this.t('toolbox.qrWifiPasswordField'), this.qrWifiPassword, (value: string) => this.qrWifiPassword = value)
      } else if (this.qrTemplateMode === 'website') {
        this.QrField(this.t('toolbox.qrWebsiteField'), this.qrWebsiteUrl, (value: string) => this.qrWebsiteUrl = value)
      } else {
        this.ToolInputBox(this.t('toolbox.qrTextField'))
      }
    }.width('100%')
  }

  @Builder
  ScanGuide() {
    Column({ space: 8 }) {
      if (this.scanCameraActive) {
        Stack({ alignContent: Alignment.Center }) {
          XComponent({ id: 'toolboxScanner', type: XComponentType.SURFACE,
            controller: this.scanSurfaceController })
            .width(360).height(440)
            .onLoad((): void => this.startCameraSurface(this.scanSurfaceController.getXComponentSurfaceId()))
          this.CameraScanCorners()
        }.width('100%').height(440).backgroundColor('#101318').borderRadius(16).clip(true)
      }
      Text(this.t(this.scanMode === 'barcode' ? 'toolbox.scanBarcodeGuide' :
        (this.scanMode === 'qr' ? 'toolbox.scanQrGuide' : 'toolbox.scanAutoGuide')))
        .fontSize(11).fontColor(this.textMuted()).textAlign(TextAlign.Center)
    }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 6, bottom: 6 })
  }

  @Builder
  CameraScanCorners() {
    Stack() {
      Column().width(28).height(28)
        .border({ width: { left: 3, top: 3 }, color: '#FFFFFF' }).position({ x: 0, y: 0 })
      Column().width(28).height(28)
        .border({ width: { right: 3, top: 3 }, color: '#FFFFFF' })
        .position({ x: this.scanMode === 'barcode' ? 252 : 182, y: 0 })
      Column().width(28).height(28)
        .border({ width: { left: 3, bottom: 3 }, color: '#FFFFFF' })
        .position({ x: 0, y: this.scanMode === 'barcode' ? 112 : 182 })
      Column().width(28).height(28)
        .border({ width: { right: 3, bottom: 3 }, color: '#FFFFFF' })
        .position({ x: this.scanMode === 'barcode' ? 252 : 182, y: this.scanMode === 'barcode' ? 112 : 182 })
    }
    .width(this.scanMode === 'barcode' ? 280 : 210)
    .height(this.scanMode === 'barcode' ? 140 : 210)
  }

  private outputLines(): string[] {
    return this.toolOutput.split(/\r\n|\r|\n/).filter((line: string) => line.trim().length > 0);
  }

  private colorPreviewValue(): string {
    const value: string = this.toolInput.trim();
    return /^#[0-9a-fA-F]{6}$/.test(value) ? value : this.chipBg();
  }

  private usesVisualOutput(): boolean {
    return this.activeToolKey === 'toolbox.topology' || this.activeToolKey === 'toolbox.portScan' ||
      this.activeToolKey === 'toolbox.speed' || this.activeToolKey === 'toolbox.color' ||
      this.activeToolKey === 'toolbox.systemInfo' || this.activeToolKey === 'toolbox.storage' ||
      this.activeToolKey === 'toolbox.ipInfo' || this.activeToolKey === 'toolbox.ping';
  }

  private outputPanelTitle(): string {
    return this.usesVisualOutput() ? this.t('toolbox.visualResult') : this.t('toolbox.rawDetails');
  }

  @Builder
  TopologyDiagram() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Image($rawfile('iconoir_cloud.svg')).width(22).height(22)
          .colorFilter(createIconColorFilter('#1976C9'))
        Column({ space: 1 }) {
          Text(this.t('toolbox.topologyLocal')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(this.topologyInterface.length > 0 ? this.topologyInterface : 'HarmonyOS')
            .fontSize(11).fontColor(this.textSecond())
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%').height(50).padding({ left: 12, right: 12 }).backgroundColor(this.elevatedBg()).borderRadius(12)
      Divider().vertical(true).height(18).color('#7C5CE5').strokeWidth(2)
      Row({ space: 8 }) {
        Image($rawfile('iconoir_link.svg')).width(21).height(21)
          .colorFilter(createIconColorFilter('#7C5CE5'))
        Text(this.topologyGateway.length > 0 ? this.topologyGateway : this.t('toolbox.gateway'))
          .fontSize(12).fontColor(this.textPrimary()).maxLines(2)
      }.width('100%').height(52).padding({ left: 12, right: 12 })
        .backgroundColor(this.elevatedBg()).borderRadius(12)
      Divider().vertical(true).height(18).color('#0F9D8A').strokeWidth(2)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.topologyNodes, (node: TopologyNode) => {
          Column({ space: 3 }) {
        Image($rawfile('settings_server.svg')).width(20).height(20)
              .colorFilter(createIconColorFilter(node.color))
            Text(node.title).fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(node.detail).fontSize(9).fontColor(this.textSecond()).maxLines(2)
          }.width('31%').height(76).padding(7).margin({ right: 6, bottom: 6 })
            .border({ width: 1, color: node.color }).borderRadius(11)
        }, (node: TopologyNode) => node.key)
      }.width('100%')
      if (this.topologyNodes.length === 0) {
        Text(this.t('toolbox.discoveryNone')).fontSize(12).fontColor(this.textMuted()).width('100%').textAlign(TextAlign.Center)
      }
    }.width('100%')
  }

  @Builder
  PortResultGrid() {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.portVisualResults, (result: PortVisualResult) => {
        Column({ space: 3 }) {
          Text(result.port.toString()).fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor(result.open ? AppTheme.successText(this.themeMode) : AppTheme.dangerText(this.themeMode))
          Text(result.open ? this.t('toolbox.tcpOpen') : this.t('toolbox.tcpClosed'))
            .fontSize(11).fontColor(this.textSecond())
          Text(result.elapsedMs.toString() + ' ms').fontSize(10).fontColor(this.textMuted())
        }.width('31%').height(70).justifyContent(FlexAlign.Center).margin({ right: 6, bottom: 6 })
          .border({ width: 1, color: result.open ? '#22C55E' : '#EF4444' }).borderRadius(11)
      }, (result: PortVisualResult) => result.key)
    }.width('100%')
  }

  @Builder
  SpeedDashboard() {
    Column({ space: 10 }) {
      Stack() {
        Progress({ value: this.speedProgress, total: 100, type: ProgressType.Ring })
          .width(126).height(126).color(this.activeToolColor()).backgroundColor(this.chipBg())
        Column({ space: 2 }) {
          Text(this.speedDownloadMbps.toString()).fontSize(28).fontWeight(FontWeight.Bold).fontColor(this.textPrimary())
          Text('Mbps').fontSize(11).fontColor(this.textSecond())
          Text(this.t('toolbox.downloadMetric')).fontSize(9).fontColor(this.textMuted())
        }
      }.width('100%').height(138)
      Row({ space: 8 }) {
        this.MetricCard(this.t('toolbox.pingMetric'), this.speedPingMs.toString() + ' ms', '#7C5CE5')
        this.MetricCard(this.t('toolbox.jitterMetric'), this.speedJitterMs.toString() + ' ms', '#E18428')
        this.MetricCard(this.t('toolbox.uploadMetric'), this.speedUploadMbps.toString() + ' Mbps', '#0F9D8A')
      }.width('100%')
    }.width('100%')
  }

  @Builder
  MetricCard(label: string, value: string, color: string) {
    Column({ space: 4 }) {
      Row().width(20).height(3).backgroundColor(color).borderRadius(2)
      Text(value).fontSize(14).fontWeight(FontWeight.Bold).fontColor(this.textPrimary()).maxLines(1)
      Text(label).fontSize(9).fontColor(this.textSecond()).maxLines(1)
    }.layoutWeight(1).height(58).justifyContent(FlexAlign.Center)
      .backgroundColor(this.elevatedBg()).borderRadius(11)
  }

  @Builder
  PanelLabel(title: string, color: string) {
    Row({ space: 7 }) {
      Row().width(3).height(14).backgroundColor(color).borderRadius(2)
      Text(title).fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.textSecond())
    }.width('100%').height(24)
  }

  @Builder
  RawDetailsPanel() {
    Column() {
      Row() {
        this.PanelLabel(this.t('toolbox.rawDetails'), this.activeToolColor())
        Image($rawfile('ft_up.svg')).width(15).height(15)
          .rotate({ angle: this.showToolDetails ? 0 : 180 })
          .colorFilter(createIconColorFilter(this.textMuted()))
      }.width('100%').onClick(() => this.showToolDetails = !this.showToolDetails)
      if (this.showToolDetails) {
        Text(this.toolOutput.length > 0 ? this.toolOutput : this.t('toolbox.noOutput'))
          .fontSize(11).fontColor(this.textSecond()).fontFamily('monospace')
          .copyOption(CopyOptions.LocalDevice).width('100%').padding(10)
          .backgroundColor(this.elevatedBg()).borderRadius(10)
      }
    }.width('100%')
  }

  @Builder
  StructuredOutput() {
    Column({ space: 6 }) {
      ForEach(this.outputLines(), (line: string, index: number) => {
        Row({ space: 8 }) {
          Circle().width(7).height(7).fill(['#1976C9', '#0F9D8A', '#7C5CE5', '#E18428'][index % 4])
          Text(line).fontSize(12).fontColor(this.textPrimary()).layoutWeight(1).copyOption(CopyOptions.LocalDevice)
        }.width('100%').height(40).padding({ left: 10, right: 10 })
          .backgroundColor(this.elevatedBg()).borderRadius(9)
      }, (line: string, index: number) => index.toString() + line)
    }.width('100%')
  }

  @Builder
  ToolRunner() {
    if (this.activeToolKey.length > 0) {
      Column({ space: 12 }) {
        Row() {
          Image(this.activeToolIcon()).width(24).height(24)
            .colorFilter(createIconColorFilter(this.activeToolColor())).margin({ right: 10 })
          Column({ space: 2 }) {
            Text(this.t(this.activeToolKey)).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.textPrimary())
            Text(this.activeToolSubtitle()).fontSize(11).fontColor(this.textSecond()).maxLines(1)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Row({ space: 5 }) {
            Circle().width(7).height(7).fill(this.networkInFlight ? '#F59E0B' : '#22C55E')
            Text(this.networkInFlight ? this.t('toolbox.running') : this.t('common.enabled'))
              .fontSize(10).fontColor(this.networkInFlight ? AppTheme.warningText(this.themeMode) :
                AppTheme.successText(this.themeMode))
          }.margin({ right: 8 })
          if (this.activeToolKey === 'toolbox.qr') {
            Row() {
              Text(this.codeMode === 'qr' ? this.t('toolbox.qrMode') : this.t('toolbox.barcodeMode'))
                .fontSize(11).fontColor(this.activeToolColor())
            }.height(30).padding({ left: 10, right: 10 }).backgroundColor(this.chipBg()).borderRadius(15)
              .onClick(() => {
                this.codeMode = this.codeMode === 'qr' ? 'barcode' : 'qr';
                this.generatedCodeImage = undefined;
                this.qrRows = [];
              })
          }
        }
        .width('100%').height(52).padding({ left: 2, right: 2 })

        Divider().color(AppTheme.line(this.themeMode))

        this.PanelLabel(this.t('toolbox.operationPanel'), this.activeToolColor())

        if (this.activeToolKey === 'toolbox.systemInfo' || this.activeToolKey === 'toolbox.storage' ||
          this.activeToolKey === 'toolbox.ipInfo' || this.activeToolKey === 'toolbox.topology') {
          Flex({ wrap: FlexWrap.Wrap }) {
            if (this.activeToolKey === 'toolbox.systemInfo') {
              this.ActionButton(this.t('toolbox.refresh'), false, () => this.showSystemInfo())
            } else if (this.activeToolKey === 'toolbox.storage') {
              this.ActionButton(this.t('toolbox.refresh'), false, () => this.showStorageInfo())
            } else if (this.activeToolKey === 'toolbox.ipInfo') {
              this.ActionButton(this.t('toolbox.refresh'), false, () => this.showIpInfo())
              this.ActionButton(this.t('toolbox.publicIpButton'), this.networkInFlight, () => this.queryPublicIp())
            } else {
              this.ActionButton(this.t('toolbox.refresh'), false, () => this.showTopologySummary())
              this.ActionButton(this.t('toolbox.discover'), this.networkInFlight, () => this.discoverSubnet())
            }
          }
          .width('100%')
        } else {
          if (this.activeToolKey === 'toolbox.qr') {
            this.QrOptionSelector('template', '#E11D48', this.qrTemplateMenu())
            if (this.codeMode === 'qr') {
              Flex({ wrap: FlexWrap.Wrap }) {
                this.QrOptionSelector('correction', '#2563EB', this.qrCorrectionMenu())
                this.QrOptionSelector('style', '#7C3AED', this.qrStyleMenu())
                this.QrOptionSelector('logo', '#059669', this.qrLogoMenu())
                this.QrOptionSelector('color', '#EA580C', this.qrColorMenu())
              }.width('100%')
            }
          }
          if (this.activeToolKey === 'toolbox.qr') {
            this.QrFormFields()
          } else if (this.activeToolKey === 'toolbox.scanQr') {
            this.ScanGuide()
          } else {
            this.ToolInputBox(this.t('toolbox.inputPlaceholder'))
          }
          Flex({ wrap: FlexWrap.Wrap }) {
            if (this.activeToolKey === 'toolbox.json') {
              this.ActionButton(this.t('toolbox.format'), false, () => this.formatJson(true))
              this.ActionButton(this.t('toolbox.minify'), false, () => this.formatJson(false))
            } else if (this.activeToolKey === 'toolbox.encode') {
              this.ActionButton(this.t('toolbox.base64Encode'), false, () => this.convertBase64(true))
              this.ActionButton(this.t('toolbox.base64Decode'), false, () => this.convertBase64(false))
              this.ActionButton(this.t('toolbox.hash'), false, () => this.hashText())
            } else if (this.activeToolKey === 'toolbox.text') {
              this.ActionButton(this.t('toolbox.analyze'), false, () => this.analyzeText())
            } else if (this.activeToolKey === 'toolbox.color') {
              this.ActionButton(this.t('toolbox.convert'), false, () => this.convertColor())
            } else if (this.activeToolKey === 'toolbox.unit') {
              this.ActionButton('m -> ft', this.unitMode === 'm_ft', () => this.convertUnit('m_ft'))
              this.ActionButton('ft -> m', this.unitMode === 'ft_m', () => this.convertUnit('ft_m'))
              this.ActionButton('C -> F', this.unitMode === 'c_f', () => this.convertUnit('c_f'))
              this.ActionButton('F -> C', this.unitMode === 'f_c', () => this.convertUnit('f_c'))
              this.ActionButton('kg -> lb', this.unitMode === 'kg_lb', () => this.convertUnit('kg_lb'))
              this.ActionButton('lb -> kg', this.unitMode === 'lb_kg', () => this.convertUnit('lb_kg'))
            } else if (this.activeToolKey === 'toolbox.speed') {
              this.ActionButton(this.t('toolbox.startSpeedTest'), this.networkInFlight, () => this.runSpeedTest())
            } else if (this.activeToolKey === 'toolbox.nginx') {
              this.ActionButton(this.t('toolbox.analyze'), false, () => this.analyzeNginxConfig())
              this.ActionButton(this.t('toolbox.nginxImportInclude'), this.nginxImporting, () => this.importNginxIncludeFile())
              this.ActionButton(this.t('toolbox.nginxClearInclude'), this.nginxIncludeText.length > 0, () => this.clearNginxInclude())
            } else if (this.activeToolKey === 'toolbox.ping') {
              this.ActionButton(this.t('toolbox.tcpProbe'), this.networkInFlight, () => this.runConnectivityTest())
              this.ActionButton(this.t('toolbox.icmpEquivalent'), this.networkInFlight, () => this.runIcmpEquivalentTest())
            } else if (this.activeToolKey === 'toolbox.portScan') {
              this.ActionButton(this.t('toolbox.scan'), this.networkInFlight, () => this.runPortScan())
            } else if (this.activeToolKey === 'toolbox.qr') {
              this.ActionButton(this.t('toolbox.generate'), false, () => this.generateVisualCode())
              if (this.qrRows.length > 0 || this.generatedCodeImage !== undefined) {
                this.ActionButton(this.t('toolbox.qrSavePng'), this.qrExporting, () => this.saveQrPreview())
              }
            } else if (this.activeToolKey === 'toolbox.scanQr') {
              this.ActionButton(this.t('toolbox.scanModeAuto'), this.scanMode === 'auto', () => this.scanMode = 'auto')
              this.ActionButton(this.t('toolbox.qrMode'), this.scanMode === 'qr', () => this.scanMode = 'qr')
              this.ActionButton(this.t('toolbox.barcodeMode'), this.scanMode === 'barcode', () => this.scanMode = 'barcode')
              this.ActionButton(this.t('toolbox.scanQrAction'), false, () => this.scanAndParseQr())
              this.ActionButton(this.t('toolbox.scanImportImage'), false, () => this.importCodeImage())
            }
          }
          .width('100%')
        }

        if (this.activeToolKey === 'toolbox.qr') {
          this.QrPreview()
        }
        this.PanelLabel(this.outputPanelTitle(), this.activeToolColor())
        if (this.activeToolKey === 'toolbox.topology') {
          this.TopologyDiagram()
        } else if (this.activeToolKey === 'toolbox.portScan' && this.portVisualResults.length > 0) {
          this.PortResultGrid()
        } else if (this.activeToolKey === 'toolbox.speed' && this.speedElapsedMs > 0) {
          this.SpeedDashboard()
        } else if (this.activeToolKey === 'toolbox.color') {
          Row({ space: 12 }) {
            Row().width(54).height(54).backgroundColor(this.colorPreviewValue()).borderRadius(12)
              .border({ width: 1, color: AppTheme.line(this.themeMode) })
            Text(this.toolOutput.length > 0 ? this.toolOutput : this.t('toolbox.noOutput'))
              .fontSize(13).fontColor(this.textPrimary()).layoutWeight(1).copyOption(CopyOptions.LocalDevice)
          }.width('100%').padding(10).backgroundColor(this.elevatedBg()).borderRadius(12)
        } else if (this.activeToolKey === 'toolbox.systemInfo' || this.activeToolKey === 'toolbox.storage' ||
          this.activeToolKey === 'toolbox.ipInfo' || this.activeToolKey === 'toolbox.ping') {
          this.StructuredOutput()
        } else {
          Text(this.toolOutput.length > 0 ? this.toolOutput : this.t('toolbox.noOutput'))
            .fontSize(13).fontColor(this.textPrimary()).fontFamily('monospace')
            .copyOption(CopyOptions.LocalDevice).width('100%').padding(12)
            .backgroundColor(this.elevatedBg()).borderRadius(12)
        }
        if (this.usesVisualOutput()) {
          this.RawDetailsPanel()
        }
      }
      .width('92%')
      .padding(16)
      .backgroundColor(this.cardBg())
      .borderRadius(18)
      .shadow({ radius: 8, color: AppTheme.shadow(this.themeMode), offsetY: 2 })
      .margin({ bottom: 12 })
    }
  }

  @Builder
  ToolSection(category: string) {
    if (this.filteredTools(category).length > 0) {
      Text(this.categoryTitle(category))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.textSecond())
        .width('92%')
        .margin({ top: 12, bottom: 8 })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.filteredTools(category), (item: ToolboxItem) => {
          this.ToolCard(item)
        }, (item: ToolboxItem) => item.titleKey)
      }
      .width('92%')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column() {
          Blank().height(50)
          if (this.activeToolKey.length > 0) {
            this.ToolRunner()
          } else {
            this.LocalInfoCard()
            Row() {
              this.SearchBox()
              this.CategorySelector()
            }
            .width('92%')
            .margin({ top: 18 })

            if (this.selectedCategory === 'all') {
              this.ToolSection('network')
              this.ToolSection('system')
              this.ToolSection('develop')
            } else {
              this.ToolSection(this.selectedCategory)
            }
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ bottom: 18 })
      }
      .layoutWeight(1)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      this.Header()
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .backgroundColor(this.pageBg())
  }
}
