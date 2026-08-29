import router from '@ohos.router';
import socket from '@ohos.net.socket';
import connection from '@ohos.net.connection';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT, resolveEffectiveLanguage } from '../common/AppSettings';
import { createIconColorFilter, iconDefaultColor } from '../common/IconUtils';
import { ConnectionProfile, createEmptyConnectionProfile } from '../common/models/ConnectionProfile';
import { ProfileRepository } from '../common/storage/ProfileRepository';

@Entry
@Component
struct SshConnectPage {
  @State name: string = '';
  @State host: string = '';
  @State username: string = 'root';
  @State password: string = '';
  @State profiles: ConnectionProfile[] = [];
  @State onlineIds: string[] = [];
  @State offlineIds: string[] = [];
  @State checkingIds: string[] = [];
  @StorageProp('avoidStatusBarHeight') topInset: number = 0;
  @StorageProp('avoidNavigationBarHeight') bottomInset: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  private label(zh: string, en: string): string {
    return resolveEffectiveLanguage(this.language) === LANG_ZH ? zh : en;
  }
  private textPrimary(): string { return AppTheme.textPrimary(this.themeMode); }
  private textSecond(): string { return AppTheme.textSecond(this.themeMode); }
  private cardBg(): string { return AppTheme.cardBg(this.themeMode); }

  aboutToAppear(): void {
    this.profiles = ProfileRepository.list();
    this.profiles.forEach((profile: ConnectionProfile) => this.probe(profile));
  }

  private state(profileId: string): string {
    if (this.onlineIds.indexOf(profileId) >= 0) return 'online';
    if (this.offlineIds.indexOf(profileId) >= 0) return 'offline';
    return 'checking';
  }

  private setState(profileId: string, value: string): void {
    this.onlineIds = this.onlineIds.filter((id: string) => id !== profileId);
    this.offlineIds = this.offlineIds.filter((id: string) => id !== profileId);
    this.checkingIds = this.checkingIds.filter((id: string) => id !== profileId);
    if (value === 'online') this.onlineIds = this.onlineIds.concat([profileId]);
    else if (value === 'offline') this.offlineIds = this.offlineIds.concat([profileId]);
    else this.checkingIds = this.checkingIds.concat([profileId]);
  }

  private async probe(profile: ConnectionProfile): Promise<void> {
    this.setState(profile.id, 'checking');
    try {
      const addresses: string[] = [];
      if (/^\d+\.\d+\.\d+\.\d+$/.test(profile.host) || profile.host.indexOf(':') >= 0) {
        addresses.push(profile.host);
      } else {
        const net: connection.NetHandle = await connection.getDefaultNet();
        const resolved: connection.NetAddress[] = await net.getAddressesByName(profile.host);
        for (let i = 0; i < resolved.length; i++) {
          if (resolved[i].address.length > 0) addresses.push(resolved[i].address);
        }
      }
      let reachable: boolean = false;
      for (let i = 0; i < addresses.length && !reachable; i++) {
        let successfulProbes: number = 0;
        for (let attempt = 0; attempt < 3; attempt++) {
          const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
          try {
            await tcp.connect({ address: { address: addresses[i], port: profile.port,
              family: addresses[i].indexOf(':') >= 0 ? 2 : 1 }, timeout: 1800 });
            successfulProbes++;
          } catch (error) {
          } finally {
            try { await tcp.close(); } catch (error) {}
          }
          if (successfulProbes !== attempt + 1) break;
        }
        reachable = successfulProbes === 3;
      }
      this.setState(profile.id, reachable ? 'online' : 'offline');
    } catch (error) {
      this.setState(profile.id, 'offline');
    }
  }

  private quickConnect(): void {
    const address: string = this.host.trim();
    const user: string = this.username.trim();
    if (address.length === 0 || user.length === 0) return;
    const profile: ConnectionProfile = createEmptyConnectionProfile();
    profile.id = 'quick-' + new Date().getTime().toString();
    profile.name = this.name.trim().length > 0 ? this.name.trim() : address;
    profile.host = address;
    profile.username = user;
    profile.password = this.password;
    ProfileRepository.save(profile);
    router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } });
  }

  @Builder
  Header() {
    Row() {
      Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
        .colorFilter(createIconColorFilter(this.textPrimary())).onClick(() => router.back())
      Text(this.label('SSH 主机连接', 'SSH Host Connect')).fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(this.textPrimary()).layoutWeight(1).textAlign(TextAlign.Center)
      Blank().width(44)
    }.width('100%').height(50).padding({ left: 14, right: 14, top: 2 })
      .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })
  }

  @Builder
  DeviceCard(profile: ConnectionProfile, index: number) {
    Row() {
      Image($rawfile('settings_server.svg')).width(23).height(23)
        .colorFilter(createIconColorFilter(iconDefaultColor(index))).margin({ right: 11 })
      Column({ space: 3 }) {
        Text(profile.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
        Text(profile.username + '@' + profile.host + ':' + profile.port.toString())
          .fontSize(11).fontColor(this.textSecond()).maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Circle().width(8).height(8).fill(this.state(profile.id) === 'online' ? '#22C55E' :
        (this.state(profile.id) === 'checking' ? '#F59E0B' : '#94A3B8')).margin({ right: 8 })
      if (this.state(profile.id) === 'online') {
        Button(this.label('连接', 'Connect')).height(32).fontSize(12)
          .fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode))
          .onClick(() => router.pushUrl({ url: 'pages/TerminalPage', params: { profileId: profile.id } }))
      } else {
        Text(this.state(profile.id) === 'checking' ? this.label('检测中', 'Checking') : this.label('离线', 'Offline'))
          .fontSize(12).fontColor(this.textSecond())
      }
    }.width('92%').padding(14).backgroundColor(this.cardBg()).borderRadius(15).margin({ bottom: 8 })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column() {
          Blank().height(50)
          Column({ space: 9 }) {
            Text(this.label('快速连接', 'Quick Connect')).fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(this.textPrimary()).width('100%')
            TextInput({ text: this.name, placeholder: this.label('名称', 'Name') }).onChange((v: string) => this.name = v)
            TextInput({ text: this.host, placeholder: this.label('地址或域名', 'Address or host') }).onChange((v: string) => this.host = v)
            TextInput({ text: this.username, placeholder: this.label('用户', 'User') }).onChange((v: string) => this.username = v)
            TextInput({ text: this.password, placeholder: this.label('密码', 'Password') }).type(InputType.Password)
              .onChange((v: string) => this.password = v)
            Button(this.label('连接', 'Connect')).width('100%').height(42)
              .fontColor(AppTheme.controlText(this.themeMode)).backgroundColor(AppTheme.controlBg(this.themeMode))
              .onClick(() => this.quickConnect())
          }.width('92%').padding(16).margin({ top: 10, bottom: 14 }).backgroundColor(this.cardBg()).borderRadius(17)
          Text(this.label('保存的设备', 'Saved Devices')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.textSecond()).width('92%').margin({ bottom: 8 })
          ForEach(this.profiles, (profile: ConnectionProfile, index: number) => {
            this.DeviceCard(profile, index)
          }, (profile: ConnectionProfile) => profile.id)
          Blank().height(20)
        }.width('100%').alignItems(HorizontalAlign.Center).constraintSize({ minHeight: '100%' })
      }.width('100%').height('100%').edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      this.Header()
    }.width('100%').height('100%').padding({ top: this.topInset, bottom: this.bottomInset })
      .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
