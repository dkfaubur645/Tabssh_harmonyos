import router from '@ohos.router';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import common from '@ohos.app.ability.common';
import socket from '@ohos.net.socket';
import connection from '@ohos.net.connection';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';

@Entry
@Component
struct LanTransferPage {
  @State fileName: string = '';
  @State status: string = '';
  @State address: string = '';
  @State running: boolean = false;
  @State downloads: number = 0;
  @State portText: string = '8088';
  @StorageProp('avoidStatusBarHeight') topInset: number = 0;
  @StorageProp('avoidNavigationBarHeight') bottomInset: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  private server: socket.TCPSocketServer | undefined = undefined;
  private localPath: string = '';
  private t(key: string): string { return I18n.t(this.language, key); }
  private async chooseFile(): Promise<void> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const view: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions(); options.maxSelectNumber = 1;
      const uris: string[] = await view.select(options); if (uris.length === 0) return;
      const path: string = context.cacheDir + '/lan_share_' + Date.now().toString();
      const source: fs.File = fs.openSync(uris[0], fs.OpenMode.READ_ONLY);
      try { await fs.copyFile(source.fd, path); } finally { fs.closeSync(source); }
      this.localPath = path; this.fileName = uris[0].substring(uris[0].lastIndexOf('/') + 1) || 'download.bin';
      this.status = this.t('lanTransfer.ready');
    } catch (error) { this.status = this.t('lanTransfer.chooseFailed'); }
  }
  private async serve(client: socket.TCPSocketConnection): Promise<void> {
    try {
      const stat: fs.Stat = fs.statSync(this.localPath);
      await client.send({ data: 'HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename="' +
        this.fileName.replace(/"/g, '') + '"\r\nContent-Length: ' + stat.size.toString() + '\r\nConnection: close\r\n\r\n' });
      const file: fs.File = fs.openSync(this.localPath, fs.OpenMode.READ_ONLY);
      try {
        let offset: number = 0;
        while (offset < stat.size) {
          const buffer: ArrayBuffer = new ArrayBuffer(Math.min(65536, stat.size - offset));
          const count: number = fs.readSync(file.fd, buffer, { offset: offset });
          if (count <= 0) break;
          await client.send({ data: count === buffer.byteLength ? buffer : buffer.slice(0, count) }); offset += count;
        }
      } finally { fs.closeSync(file); }
      this.downloads++; this.status = this.t('lanTransfer.sent');
    } catch (error) { this.status = this.t('lanTransfer.sendFailed'); }
    finally { try { await client.close(); } catch (error) {} }
  }
  private async start(): Promise<void> {
    if (this.running || this.localPath.length === 0) return;
    const port: number = Number(this.portText); if (!Number.isInteger(port) || port < 1024 || port > 65535) { this.status = this.t('lanTransfer.invalidPort'); return; }
    try {
      const server: socket.TCPSocketServer = socket.constructTCPSocketServerInstance();
      server.on('connect', (client: socket.TCPSocketConnection) => { client.on('message', () => { this.serve(client); }); });
      await server.listen({ address: '0.0.0.0', port: port, family: 1 }); this.server = server; this.running = true;
      const net: connection.NetHandle = await connection.getDefaultNet(); const props = await connection.getConnectionProperties(net);
      for (let i = 0; i < props.linkAddresses.length; i++) { const a: string = props.linkAddresses[i].address.address; if (/^\d+\.\d+\.\d+\.\d+$/.test(a)) { this.address = 'http://' + a + ':' + port.toString() + '/'; break; } }
      this.status = this.t('lanTransfer.running');
    } catch (error) { this.status = this.t('lanTransfer.startFailed'); }
  }
  private async stop(): Promise<void> { const server = this.server; this.server = undefined; if (server !== undefined) { try { await server.close(); } catch (error) {} } this.running = false; this.status = this.t('lanTransfer.stopped'); }
  aboutToDisappear(): void { this.stop(); }
  build() {
    Stack({ alignContent: Alignment.Top }) {
      Row() { Button(this.t('common.back')).fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => router.back()); Text(this.t('lanTransfer.title')).fontSize(22).fontWeight(FontWeight.Bold).margin({ left: 12 }) }.width('100%').height(50).padding({ left: 14, right: 14 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) }).zIndex(2)
      Scroll() { Column() { Blank().height(50)
      Column({ space: 12 }) {
        Button(this.fileName.length > 0 ? this.fileName : this.t('lanTransfer.choose')).width('100%').enabled(!this.running).fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.chooseFile())
        TextInput({ text: this.portText, placeholder: '8088' }).type(InputType.Number).enabled(!this.running).onChange((v: string) => this.portText = v)
        Button(this.running ? this.t('lanTransfer.stop') : this.t('lanTransfer.start')).width('100%').fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.running ? this.stop() : this.start())
        if (this.address.length > 0) { Text(this.address).fontSize(18).fontColor(AppTheme.controlText(this.themeMode)).copyOption(CopyOptions.LocalDevice).width('100%') }
        Text(this.status).fontSize(13).fontColor(AppTheme.textSecond(this.themeMode)).width('100%')
        Text(this.t('lanTransfer.downloads') + this.downloads.toString()).fontSize(13).width('100%')
        Text(this.t('lanTransfer.hint')).fontSize(12).fontColor(AppTheme.textSecond(this.themeMode)).width('100%')
      }.width('92%').padding(16).margin({ top: 12 }).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(16)
      Blank().height(20) }.width('100%').alignItems(HorizontalAlign.Center)
        .justifyContent(FlexAlign.Start).constraintSize({ minHeight: '100%' }) }
        .width('100%').height('100%').edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true }).zIndex(1)
    }.width('100%').height('100%').alignContent(Alignment.Top).padding({ top: this.topInset, bottom: this.bottomInset }).backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
