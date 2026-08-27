import router from '@ohos.router';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { createIconColorFilter } from '../common/IconUtils';
import { NativeSshCore } from '../common/native/NativeSshCore';
import { ProfileRepository } from '../common/storage/ProfileRepository';

@Entry
@Component
struct LocalTerminalPage {
  @State input: string = '';
  @State output: string = '';
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  aboutToAppear(): void {
    this.output = this.t('localTerminal.welcome') + '\n' + this.t('localTerminal.helpHint');
  }

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private run(): void {
    const source: string = this.input.trim();
    if (source.length === 0) return;
    this.input = '';
    const firstSpace: number = source.indexOf(' ');
    const command: string = (firstSpace < 0 ? source : source.substring(0, firstSpace)).toLowerCase();
    const argument: string = firstSpace < 0 ? '' : source.substring(firstSpace + 1);
    if (command === 'clear' || command === 'cls') {
      this.output = '';
      return;
    }
    let result: string = '';
    if (command === 'help') result = 'help, clear, date, echo <text>, version, hosts, theme, language, pwd';
    else if (command === 'date') result = new Date().toString();
    else if (command === 'echo') result = argument;
    else if (command === 'version') result = NativeSshCore.version();
    else if (command === 'hosts') result = this.t('localTerminal.hostCount') + ProfileRepository.list().length.toString();
    else if (command === 'theme') result = this.themeMode;
    else if (command === 'language') result = this.language;
    else if (command === 'pwd') result = this.t('localTerminal.sandbox');
    else result = this.t('localTerminal.unknown') + command;
    const prefix: string = this.output.length > 0 ? this.output + '\n' : '';
    this.output = prefix + '$ ' + source + '\n' + result;
  }

  build() {
    Column() {
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
          .colorFilter(createIconColorFilter(AppTheme.textPrimary(this.themeMode))).onClick(() => router.back())
        Text(this.t('localTerminal.title')).fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.textPrimary(this.themeMode)).layoutWeight(1).textAlign(TextAlign.Center)
        Blank().width(44)
      }.width('100%').height(64).padding({ left: 14, right: 14, top: 8 })
      Scroll() {
        Text(this.output.length > 0 ? this.output : ' ')
          .width('100%').fontFamily('monospace').fontSize(12).lineHeight(17)
          .fontColor(AppTheme.textPrimary(this.themeMode)).copyOption(CopyOptions.LocalDevice)
      }
      .layoutWeight(1).width('92%').padding(14).backgroundColor(AppTheme.cardBg(this.themeMode)).borderRadius(16)
      Row({ space: 8 }) {
        TextInput({ text: this.input, placeholder: this.t('localTerminal.placeholder') })
          .layoutWeight(1).height(44).fontFamily('monospace').backgroundColor(AppTheme.cardBg(this.themeMode))
          .fontColor(AppTheme.textPrimary(this.themeMode)).onChange((value: string) => this.input = value)
          .enterKeyType(EnterKeyType.Go).onSubmit(() => this.run())
        Button(this.t('localTerminal.run')).height(44).fontColor(AppTheme.controlText(this.themeMode))
          .backgroundColor(AppTheme.controlBg(this.themeMode))
          .backgroundColor(AppTheme.iconSoftBg(this.themeMode)).onClick(() => this.run())
      }.width('92%').margin({ top: 10, bottom: 10 })
    }
    .width('100%').height('100%')
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
