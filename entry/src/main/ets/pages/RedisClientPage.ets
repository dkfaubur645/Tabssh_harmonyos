import router from '@ohos.router';
import socket from '@ohos.net.socket';
import util from '@ohos.util';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { createIconColorFilter } from '../common/IconUtils';

@Entry
@Component
struct RedisClientPage {
  @State host: string = '127.0.0.1';
  @State portText: string = '6379';
  @State password: string = '';
  @State command: string = 'PING';
  @State output: string = '';
  @State connected: boolean = false;
  @State busy: boolean = false;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  private client: socket.TCPSocket | undefined = undefined;
  private readonly decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  private t(key: string): string { return I18n.t(this.language, key); }
  private resp(parts: string[]): string {
    let result: string = '*' + parts.length.toString() + '\r\n';
    parts.forEach((part: string) => result += '$' + part.length.toString() + '\r\n' + part + '\r\n');
    return result;
  }
  private commandParts(source: string): string[] {
    return source.trim().split(/\s+/).filter((part: string) => part.length > 0);
  }
  private async connect(): Promise<void> {
    if (this.connected || this.busy) return;
    const port: number = Number.parseInt(this.portText);
    if (this.host.trim().length === 0 || port <= 0 || port > 65535) {
      this.output = this.t('redis.invalidEndpoint');
      return;
    }
    this.busy = true;
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    tcp.on('message', (info: socket.SocketMessageInfo) => {
      const text: string = this.decoder.decode(new Uint8Array(info.message), { stream: false });
      this.output = this.output + (this.output.length > 0 ? '\n' : '') + text.trim();
    });
    tcp.on('close', () => { this.connected = false; this.client = undefined; });
    try {
      await tcp.connect({ address: { address: this.host.trim(), port: port, family: 1 }, timeout: 5000 });
      this.client = tcp;
      this.connected = true;
      this.output = this.t('redis.connected');
      if (this.password.length > 0) await tcp.send({ data: this.resp(['AUTH', this.password]) });
    } catch (error) {
      this.output = this.t('redis.connectFailed') + (error as Error).message;
      try { await tcp.close(); } catch (closeError) {}
    } finally {
      this.busy = false;
    }
  }
  private async send(): Promise<void> {
    if (!this.connected || this.client === undefined) await this.connect();
    if (!this.connected || this.client === undefined) return;
    const parts: string[] = this.commandParts(this.command);
    if (parts.length === 0) return;
    try {
      this.output = this.output + '\n> ' + this.command;
      await this.client.send({ data: this.resp(parts) });
    } catch (error) {
      this.output += '\n' + this.t('redis.sendFailed') + (error as Error).message;
    }
  }
  private async disconnect(): Promise<void> {
    const tcp: socket.TCPSocket | undefined = this.client;
    this.client = undefined;
    this.connected = false;
    if (tcp !== undefined) { try { await tcp.close(); } catch (error) {} }
  }
  aboutToDisappear(): void { this.disconnect(); }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
          .colorFilter(createIconColorFilter(AppTheme.textPrimary(this.themeMode))).onClick(() => router.back())
        Text(this.t('redis.title')).fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.textPrimary(this.themeMode)).layoutWeight(1).textAlign(TextAlign.Center)
        Circle().width(10).height(10).fill(this.connected ? '#22C55E' : '#94A3B8').margin({ right: 16 })
      }.width('100%').height(50).padding({ left: 14, right: 14, top: 2 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) }).zIndex(2)
      Column() {
      Blank().height(50)
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          TextInput({ text: this.host, placeholder: '127.0.0.1' }).layoutWeight(1)
            .onChange((value: string) => this.host = value)
          TextInput({ text: this.portText, placeholder: '6379' }).width(90).type(InputType.Number)
            .onChange((value: string) => this.portText = value)
        }
        TextInput({ text: this.password, placeholder: this.t('redis.password') }).type(InputType.Password)
          .onChange((value: string) => this.password = value)
        Row({ space: 8 }) {
          Button(this.connected ? this.t('redis.disconnect') : this.t('redis.connect')).layoutWeight(1)
            .fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode))
            .onClick(() => this.connected ? this.disconnect() : this.connect())
          Button(this.t('redis.clear')).fontColor(AppTheme.controlText(this.themeMode))
            .backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.output = '')
        }
      }.width('92%').padding(12).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(16)
      Scroll() {
        Text(this.output.length > 0 ? this.output : this.t('redis.outputHint')).width('100%')
          .fontFamily('monospace').fontSize(12).fontColor(AppTheme.textPrimary(this.themeMode)).copyOption(CopyOptions.LocalDevice)
      }.width('92%').layoutWeight(1).padding(12).margin({ top: 10 })
        .backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(16)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      Row({ space: 8 }) {
        TextInput({ text: this.command, placeholder: 'PING' }).layoutWeight(1).fontFamily('monospace')
          .onChange((value: string) => this.command = value).enterKeyType(EnterKeyType.Send).onSubmit(() => this.send())
        Button(this.t('redis.send')).fontColor(AppTheme.controlText(this.themeMode))
          .backgroundColor(AppTheme.controlBg(this.themeMode))
          .backgroundColor(AppTheme.iconSoftBg(this.themeMode)).onClick(() => this.send())
      }.width('92%').margin({ top: 10, bottom: 10 })
      }.width('100%').height('100%').justifyContent(FlexAlign.Start).alignItems(HorizontalAlign.Center).zIndex(1)
    }.width('100%').height('100%').alignContent(Alignment.Top)
      .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
      .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
