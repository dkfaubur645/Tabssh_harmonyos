import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { createIconColorFilter } from '../common/IconUtils';
import { AppSettingsRepository, ICON_COLORFUL, LANG_ZH, TERMINAL_EXTRA_KEYS_KEY, TERMINAL_FONT_COLOR_KEY,
  TERMINAL_FONT_FAMILY_KEY, TERMINAL_FONT_SIZE_KEY, TERMINAL_THEME_KEY, THEME_APP, THEME_DARK, THEME_LIGHT } from '../common/AppSettings';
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
  @StorageLink(TERMINAL_THEME_KEY) terminalThemeMode: string = THEME_APP;
  @StorageLink(TERMINAL_FONT_COLOR_KEY) terminalFontColorMode: string = ICON_COLORFUL;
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
    if (this.fontSizeMode === 'extraSmall') return this.t('common.extraSmall');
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

  private familyMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    ['monospace', 'sans-serif', 'serif'].forEach((family: string) => {
      const item: MenuElement = { value: family, action: () => {
        this.fontFamily = family; AppSettingsRepository.setTerminalFontFamily(family); } };
      items.push(item);
    });
    return items;
  }

  private themeMenu(): MenuElement[] {
    return [
      { value: this.t('common.followApp'), action: () => { this.terminalThemeMode = THEME_APP; AppSettingsRepository.setTerminalTheme(THEME_APP); } },
      { value: this.t('common.light'), action: () => { this.terminalThemeMode = THEME_LIGHT; AppSettingsRepository.setTerminalTheme(THEME_LIGHT); } },
      { value: this.t('common.dark'), action: () => { this.terminalThemeMode = THEME_DARK; AppSettingsRepository.setTerminalTheme(THEME_DARK); } }
    ];
  }

  private themeModeLabel(): string {
    if (this.terminalThemeMode === THEME_APP) return this.t('common.followApp');
    return this.terminalThemeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light');
  }

  private fontSizeMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    ['extraSmall', 'small', 'medium', 'large'].forEach((mode: string) => {
      const item: MenuElement = { value: mode === 'extraSmall' ? this.t('common.extraSmall') :
        (mode === 'small' ? this.t('common.small') :
          (mode === 'large' ? this.t('common.large') : this.t('common.medium'))),
        action: () => { this.fontSizeMode = mode; AppSettingsRepository.setTerminalFontSize(mode); } };
      items.push(item);
    });
    return items;
  }

  private fontColorLabel(): string {
    if (this.terminalFontColorMode === ICON_COLORFUL) return this.t('settings.iconColorful');
    if (this.terminalFontColorMode === '#38BDF8') return this.t('settings.iconCyan');
    if (this.terminalFontColorMode === '#34D399') return this.t('settings.iconGreen');
    if (this.terminalFontColorMode === '#A78BFA') return this.t('settings.iconPurple');
    if (this.terminalFontColorMode === '#FB923C') return this.t('settings.iconOrange');
    if (this.terminalFontColorMode === '#F472B6') return this.t('settings.iconRose');
    return this.t('settings.iconGray');
  }

  private fontColorMenu(): MenuElement[] {
    const modes: string[] = [ICON_COLORFUL, '#38BDF8', '#34D399', '#A78BFA', '#FB923C', '#F472B6', '#E5E7EB'];
    const items: MenuElement[] = [];
    modes.forEach((mode: string) => {
      const item: MenuElement = { value: mode === ICON_COLORFUL ? this.t('settings.iconColorful') :
        (mode === '#38BDF8' ? this.t('settings.iconCyan') : (mode === '#34D399' ? this.t('settings.iconGreen') :
          (mode === '#A78BFA' ? this.t('settings.iconPurple') : (mode === '#FB923C' ? this.t('settings.iconOrange') :
            (mode === '#F472B6' ? this.t('settings.iconRose') : this.t('settings.iconGray')))))), action: () => {
              this.terminalFontColorMode = mode; AppSettingsRepository.setTerminalFontColor(mode);
            } };
      items.push(item);
    });
    return items;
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

  @Builder
  ChoiceOptionRow(icon: Resource, title: string, value: string, color: string, items: MenuElement[]) {
    Column() {
      Row() {
        Row() { Image(icon).width(OptionLayout.ICON_SIZE).height(OptionLayout.ICON_SIZE)
          .colorFilter(createIconColorFilter(color)) }
          .width(OptionLayout.ICON_BOX_SIZE).height(OptionLayout.ICON_BOX_SIZE)
          .justifyContent(FlexAlign.Center).margin({ right: OptionLayout.ICON_GAP })
        Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary()).layoutWeight(1)
        Row({ space: 5 }) {
          Text(value).fontSize(13).fontColor(this.textSecond())
          Image($rawfile('ft_up.svg')).width(14).height(14).rotate({ angle: 180 })
            .colorFilter(createIconColorFilter('#94A3B8'))
        }.height(34).padding({ left: 10, right: 8 }).backgroundColor(AppTheme.chipBg(this.themeMode)).borderRadius(10)
          .bindMenu(items, { placement: Placement.BottomRight, showInSubWindow: false, backgroundColor: this.cardBg() })
      }.width('100%').height(OptionLayout.ROW_HEIGHT)
        .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
    }
  }

  @Builder
  ToggleOptionRow(icon: Resource, title: string, enabled: boolean, color: string) {
    Column() {
      Row() {
        Row() { Image(icon).width(OptionLayout.ICON_SIZE).height(OptionLayout.ICON_SIZE)
          .colorFilter(createIconColorFilter(color)) }
          .width(OptionLayout.ICON_BOX_SIZE).height(OptionLayout.ICON_BOX_SIZE)
          .justifyContent(FlexAlign.Center).margin({ right: OptionLayout.ICON_GAP })
        Column({ space: 1 }) {
          Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(enabled ? this.t('common.enabled') : this.t('common.disabled')).fontSize(12).fontColor(this.textSecond())
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: enabled }).selectedColor(AppTheme.switchOn(this.themeMode))
          .switchPointColor(Color.White).onChange((value: boolean) => {
            this.extraKeysEnabled = value; AppSettingsRepository.setTerminalExtraKeys(value);
          })
      }.width('100%').height(OptionLayout.ROW_HEIGHT)
        .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.TOGGLE_RIGHT_PADDING })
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
      .width('100%').height(50).padding({ left: 14, right: 14, top: 2 })
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })

      Scroll() { Column() { Column() {
        this.ChoiceOptionRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'),
          this.fontFamily, '#0A84FF', this.familyMenu())
        this.ChoiceOptionRow($rawfile('iconoir_half_moon.svg'), this.t('terminalSettings.theme'),
          this.themeModeLabel(), '#6554D9', this.themeMenu())
        this.ChoiceOptionRow($rawfile('iconoir_text_arrows_up_down.svg'), this.t('terminalSettings.fontSize'),
          this.fontSizeLabel(), '#20B8E6', this.fontSizeMenu())
        this.ChoiceOptionRow($rawfile('iconoir_color_filter.svg'), this.t('terminalSettings.fontColor'),
          this.fontColorLabel(), '#F472B6', this.fontColorMenu())
        this.ToggleOptionRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
          this.extraKeysEnabled, '#FF9F0A')
      }
      .width(OptionLayout.CARD_WIDTH)
      .backgroundColor(this.cardBg())
      .borderRadius(OptionLayout.CARD_RADIUS)
      .clip(true)
      .margin({ top: 10 })

      Text(this.t('terminalSettings.hint'))
        .fontSize(12).fontColor(this.textSecond()).width('88%').margin({ top: 10 })
      Blank().height(20)
      }.width('100%').alignItems(HorizontalAlign.Center) }
        .width('100%').layoutWeight(1).edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Start)
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.pageBg())
  }
}
