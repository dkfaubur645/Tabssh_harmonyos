import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import preferences from '@ohos.data.preferences';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { createIconColorFilter } from '../common/IconUtils';

@Entry
@Component
struct OpsNotesPage {
  @State note: string = '';
  @State savedAt: string = '';
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  private store: preferences.Preferences | undefined = undefined;

  aboutToAppear(): void {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.store = preferences.getPreferencesSync(context, { name: 'opentabssh_ops_notes' });
      this.note = this.store.getSync('note', '') as string;
      this.savedAt = this.store.getSync('savedAt', '') as string;
    } catch (error) {
    }
  }
  private t(key: string): string { return I18n.t(this.language, key); }
  private save(): void {
    if (this.store === undefined) return;
    this.savedAt = new Date().toLocaleString();
    try {
      this.store.putSync('note', this.note);
      this.store.putSync('savedAt', this.savedAt);
      this.store.flushSync();
    } catch (error) {
    }
  }
  private clear(): void { this.note = ''; this.save(); }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
          .colorFilter(createIconColorFilter(AppTheme.textPrimary(this.themeMode))).onClick(() => router.back())
        Text(this.t('notes.title')).fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.textPrimary(this.themeMode)).layoutWeight(1).textAlign(TextAlign.Center)
        Blank().width(44)
      }.width('100%').height(50).padding({ left: 14, right: 14, top: 2 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) }).zIndex(2)
      Column() {
      Blank().height(50)
      TextArea({ text: this.note, placeholder: this.t('notes.placeholder') })
        .width('92%').layoutWeight(1).padding(14).fontSize(14)
        .fontColor(AppTheme.textPrimary(this.themeMode)).backgroundColor(AppTheme.cardBg(this.themeMode))
        .borderRadius(16).onChange((value: string) => this.note = value)
      Row({ space: 10 }) {
        Button(this.t('notes.clear')).layoutWeight(1).fontColor(AppTheme.controlText(this.themeMode))
          .backgroundColor(AppTheme.controlBg(this.themeMode)).onClick(() => this.clear())
        Button(this.t('notes.save')).layoutWeight(1).fontColor(AppTheme.controlText(this.themeMode))
          .backgroundColor(AppTheme.controlBg(this.themeMode))
          .backgroundColor(AppTheme.iconSoftBg(this.themeMode)).onClick(() => this.save())
      }.width('92%').margin({ top: 10 })
      Text(this.savedAt.length > 0 ? this.t('notes.savedAt') + this.savedAt : this.t('notes.localOnly'))
        .fontSize(12).fontColor(AppTheme.textSecond(this.themeMode)).width('88%').margin({ top: 8, bottom: 12 })
      }.width('100%').height('100%').justifyContent(FlexAlign.Start).alignItems(HorizontalAlign.Center).zIndex(1)
    }.width('100%').height('100%').alignContent(Alignment.Top)
      .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
      .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
