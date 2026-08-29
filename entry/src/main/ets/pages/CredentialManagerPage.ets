import router from '@ohos.router';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { createIconColorFilter } from '../common/IconUtils';
import { ConnectionProfile } from '../common/models/ConnectionProfile';
import { CredentialStore } from '../common/security/CredentialStore';
import { ProfileRepository } from '../common/storage/ProfileRepository';

@Entry
@Component
struct CredentialManagerPage {
  @State profiles: ConnectionProfile[] = [];
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  aboutToAppear(): void { this.reload(); }
  private t(key: string): string { return I18n.t(this.language, key); }
  private reload(): void { this.profiles = ProfileRepository.list(); }
  private credentialState(profile: ConnectionProfile): string {
    const password: boolean = CredentialStore.readPassword(profile.id).length > 0;
    const passphrase: boolean = CredentialStore.readPrivateKeyPassphrase(profile.id).length > 0;
    if (password && passphrase) return this.t('credentials.both');
    if (password) return this.t('credentials.password');
    if (passphrase) return this.t('credentials.passphrase');
    return this.t('credentials.none');
  }
  private clearCredential(profileId: string): void {
    CredentialStore.removeProfile(profileId);
    this.reload();
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
          .colorFilter(createIconColorFilter(AppTheme.textPrimary(this.themeMode))).onClick(() => router.back())
        Text(this.t('credentials.title')).fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.textPrimary(this.themeMode)).layoutWeight(1).textAlign(TextAlign.Center)
        Blank().width(44)
      }.width('100%').height(50).padding({ left: 14, right: 14, top: 2 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) }).zIndex(2)
      Column() {
      Blank().height(50)
      List({ space: 8 }) {
        ForEach(this.profiles, (profile: ConnectionProfile) => {
          ListItem() {
            Row() {
              Image($rawfile('settings_shield.svg')).width(22).height(22)
                .colorFilter(createIconColorFilter('#0A84FF')).margin({ right: 10 })
              Column({ space: 2 }) {
                Text(profile.name).fontSize(15).fontWeight(FontWeight.Medium)
                  .fontColor(AppTheme.textPrimary(this.themeMode))
                Text(this.credentialState(profile)).fontSize(12).fontColor(AppTheme.textSecond(this.themeMode))
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Button(this.t('credentials.clear')).fontSize(12).height(34)
                .enabled(this.credentialState(profile) !== this.t('credentials.none'))
                .onClick(() => this.clearCredential(profile.id))
            }.width('100%').padding(14).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(14)
          }
        }, (profile: ConnectionProfile) => profile.id)
      }.width('92%').layoutWeight(1)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      Text(this.t('credentials.hint')).fontSize(12).fontColor(AppTheme.textSecond(this.themeMode))
        .width('88%').margin({ top: 8, bottom: 12 })
      }.width('100%').height('100%').justifyContent(FlexAlign.Start).alignItems(HorizontalAlign.Center).zIndex(1)
    }.width('100%').height('100%').alignContent(Alignment.Top)
      .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
      .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
