import router from '@ohos.router';
import connection from '@ohos.net.connection';
import socket from '@ohos.net.socket';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';

interface FoundLanDevice { address: string; services: string; }

@Entry
@Component
struct LanDiscoveryPage {
  @State scanning: boolean = false;
  @State status: string = '';
  @State subnet: string = '';
  @State devices: FoundLanDevice[] = [];
  @StorageProp('avoidStatusBarHeight') topInset: number = 0;
  @StorageProp('avoidNavigationBarHeight') bottomInset: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  private t(key: string): string { return I18n.t(this.language, key); }
  private ipv4Number(value: string): number {
    const p: string[] = value.split('.');
    return Number(p[0]) * 16777216 + Number(p[1]) * 65536 + Number(p[2]) * 256 + Number(p[3]);
  }
  private ipv4(value: number): string {
    return Math.floor(value / 16777216 % 256).toString() + '.' + Math.floor(value / 65536 % 256).toString() + '.' +
      Math.floor(value / 256 % 256).toString() + '.' + Math.floor(value % 256).toString();
  }
  private validIpv4(value: string): boolean { return /^\d{1,3}(\.\d{1,3}){3}$/.test(value); }
  private async open(host: string, port: number): Promise<boolean> {
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    try {
      await tcp.connect({ address: { address: host, port: port, family: 1 }, timeout: 450 });
      return true;
    } catch (error) { return false; }
    finally { try { await tcp.close(); } catch (error) {} }
  }
  private async scan(): Promise<void> {
    if (this.scanning) return;
    this.scanning = true; this.devices = []; this.status = this.t('lanDiscovery.scanning');
    try {
      const net: connection.NetHandle = await connection.getDefaultNet();
      const props: connection.ConnectionProperties = await connection.getConnectionProperties(net);
      let local: string = ''; let prefix: number = 24;
      for (let i = 0; i < props.linkAddresses.length; i++) {
        const candidate: string = props.linkAddresses[i].address.address;
        if (this.validIpv4(candidate)) { local = candidate; prefix = props.linkAddresses[i].prefixLength; break; }
      }
      if (local.length === 0) { this.status = this.t('lanDiscovery.noIpv4'); return; }
      const block: number = Math.pow(2, 32 - Math.min(30, Math.max(16, prefix)));
      const network: number = Math.floor(this.ipv4Number(local) / block) * block;
      this.subnet = this.ipv4(network) + '/' + prefix.toString();
      const found: FoundLanDevice[] = [];
      for (let offset = 1; offset < block - 1 && offset <= 32; offset++) {
        const host: string = this.ipv4(network + offset);
        if (host === local) continue;
        const services: string[] = [];
        if (await this.open(host, 22)) services.push('SSH 22');
        if (await this.open(host, 80)) services.push('HTTP 80');
        if (await this.open(host, 443)) services.push('HTTPS 443');
        if (services.length > 0) { found.push({ address: host, services: services.join(' · ') }); this.devices = found.slice(); }
      }
      this.status = this.t('lanDiscovery.done') + found.length.toString();
    } catch (error) { this.status = this.t('lanDiscovery.failed'); }
    finally { this.scanning = false; }
  }
  aboutToAppear(): void { this.scan(); }
  build() {
    Column() {
      Row() { Button(this.t('common.back')).fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => router.back()); Text(this.t('lanDiscovery.title')).fontSize(22).fontWeight(FontWeight.Bold).margin({ left: 12 }) }
        .width('100%').height(50).padding({ left: 14, right: 14 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })
      Column({ space: 10 }) {
        Text(this.subnet.length > 0 ? this.subnet : this.t('lanDiscovery.currentNetwork')).fontSize(14).width('100%')
        Button(this.scanning ? this.t('lanDiscovery.scanning') : this.t('lanDiscovery.rescan')).enabled(!this.scanning).width('100%').fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.scan())
        Text(this.status).fontSize(12).fontColor(AppTheme.textSecond(this.themeMode)).width('100%')
      }.padding(14).margin(12).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(16)
      Scroll() { Column({ space: 8 }) {
        ForEach(this.devices, (item: FoundLanDevice) => {
          Column({ space: 4 }) { Text(item.address).fontSize(16).fontWeight(FontWeight.Medium); Text(item.services).fontSize(12).fontColor(AppTheme.textSecond(this.themeMode)) }
            .alignItems(HorizontalAlign.Start).width('100%').padding(14).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(14)
        }, (item: FoundLanDevice) => item.address)
      }.width('100%').padding({ left: 12, right: 12, bottom: 20 }) }.layoutWeight(1).width('100%')
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    }.width('100%').height('100%').justifyContent(FlexAlign.Start).padding({ top: this.topInset, bottom: this.bottomInset }).backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
