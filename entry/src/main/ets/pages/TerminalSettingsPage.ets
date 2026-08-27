import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { createIconColorFilter } from '../common/IconUtils';
import { AppSettingsRepository, LANG_ZH, TERMINAL_EXTRA_KEYS_KEY, TERMINAL_FONT_FAMILY_KEY,
  TERMINAL_FONT_SIZE_KEY, THEME_DARK, THEME_LIGHT } from '../common/AppSettings';
import { AppTheme } from '../common/AppTheme';
import { I18n } from '../common/I18n';
import { OptionLayout } from '../common/OptionLayout';

@Entry
@Component
struct TerminalSettingsPage {
  @StorageLink(TERMINAL_FONT_SIZE_KEY) fontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_FAMILY_KEY) fontFamily: string = 'monospace';
  @StorageLink(TERMINAL_EXTRA_KEYS_KEY) extraKeysEnabled: boolean = true;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private pageBg(): string {
    return AppTheme.pageBg(this.themeMode);
  }

  private cardBg(): string {
    return AppTheme.cardBg(this.themeMode);
  }

  private textPrimary(): string {
    return AppTheme.textPrimary(this.themeMode);
  }

  private textSecond(): string {
    return AppTheme.textSecond(this.themeMode);
  }

  private lineColor(): string {
    return AppTheme.line(this.themeMode);
  }

  private fontSizeLabel(): string {
    if (this.fontSizeMode === 'small') return this.t('common.small');
    if (this.fontSizeMode === 'large') return this.t('common.large');
    return this.t('common.medium');
  }

  private cycleFontSize(): void {
    const next: string = this.fontSizeMode === 'small' ? 'medium' :
      (this.fontSizeMode === 'medium' ? 'large' : 'small');
    this.fontSizeMode = next;
    AppSettingsRepository.setTerminalFontSize(next);
  }

  private cycleFontFamily(): void {
    const next: string = this.fontFamily === 'monospace' ? 'sans-serif' :
      (this.fontFamily === 'sans-serif' ? 'serif' : 'monospace');
    this.fontFamily = next;
    AppSettingsRepository.setTerminalFontFamily(next);
  }

  private toggleTheme(): void {
    const next: string = this.themeMode === THEME_DARK ? THEME_LIGHT : THEME_DARK;
    this.themeMode = next;
    AppSettingsRepository.setThemeMode(next);
  }

  private toggleExtraKeys(): void {
    this.extraKeysEnabled = !this.extraKeysEnabled;
    AppSettingsRepository.setTerminalExtraKeys(this.extraKeysEnabled);
  }

  private toast(message: string): void {
    promptAction.showToast({ message: message, duration: 1800 });
  }

  @Builder
  OptionRow(icon: Resource, title: string, value: string, color: string, action: () => void,
    showDivider: boolean = true) {
    Column() {
      Row() {
        Row() {
          Image(icon).width(OptionLayout.ICON_SIZE).height(OptionLayout.ICON_SIZE)
            .colorFilter(createIconColorFilter(color))
        }
          .width(OptionLayout.ICON_BOX_SIZE).height(OptionLayout.ICON_BOX_SIZE)
          .justifyContent(FlexAlign.Center)
          .margin({ right: OptionLayout.ICON_GAP })
        Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary()).layoutWeight(1)
        Text(value).fontSize(13).fontColor(this.textSecond()).margin({ right: 8 })
        Image($rawfile('ft_up.svg')).width(18).height(18).rotate({ angle: 90 })
          .colorFilter(createIconColorFilter('#94A3B8'))
      }
      .width('100%').height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING }).onClick(action)
      if (showDivider) { Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START }) }
    }
  }

  build() {
    Column() {
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 10, right: 10 })
          .colorFilter(createIconColorFilter(this.textPrimary())).onClick(() => router.back())
        Text(this.t('terminalSettings.title')).fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.textPrimary())
          .layoutWeight(1).textAlign(TextAlign.Center)
        Blank().width(44)
      }
      .width('100%').height(64).padding({ left: 14, right: 14, top: 8 })

      Column() {
        this.OptionRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'), this.fontFamily, '#0A84FF',
          () => this.cycleFontFamily())
        this.OptionRow($rawfile('settings_palette.svg'), this.t('terminalSettings.theme'),
          this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light'), '#6554D9',
          () => this.toggleTheme())
        this.OptionRow($rawfile('settings_tune.svg'), this.t('terminalSettings.fontSize'), this.fontSizeLabel(), '#20B8E6', () => {
          this.cycleFontSize();
        })
        this.OptionRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
          this.extraKeysEnabled ? this.t('common.enabled') : this.t('common.disabled'), '#FF9F0A',
          () => this.toggleExtraKeys(), false)
      }
      .width(OptionLayout.CARD_WIDTH)
      .backgroundColor(this.cardBg())
      .borderRadius(OptionLayout.CARD_RADIUS)
      .clip(true)
      .margin({ top: 10 })

      Text(this.t('terminalSettings.hint'))
        .fontSize(12).fontColor(this.textSecond()).width('88%').margin({ top: 10 })
      Blank()
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.pageBg())
  }
}
