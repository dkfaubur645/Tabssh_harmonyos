import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import drawing from '@ohos.graphics.drawing';
import { createIconColorFilter } from '../common/IconUtils';
import { AppTheme } from '../common/AppTheme';
import {
  AppSettingsRepository,
  AUTO_COMPRESS_KEY,
  AUTO_SAVE_KEY,
  ICON_COLORFUL,
  ICON_COLOR_MODE_KEY,
  LANG_EN,
  LANG_SYSTEM,
  LANG_ZH,
  MAX_FILE_SIZE_KEY,
  TERMINAL_FONT_FAMILY_KEY,
  TERMINAL_FONT_SIZE_KEY,
  TERMINAL_EXTRA_KEYS_KEY,
  THEME_DARK,
  THEME_LIGHT
} from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { OptionLayout } from '../common/OptionLayout';

@Entry
@Component
struct SettingsPage {
  @State storageSummary: string = '';
  @State showIconColorPicker: boolean = false;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink(ICON_COLOR_MODE_KEY) iconColorMode: string = ICON_COLORFUL;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  @StorageLink(AUTO_SAVE_KEY) autoSave: boolean = true;
  @StorageLink(AUTO_COMPRESS_KEY) autoCompress: boolean = false;
  @StorageLink(MAX_FILE_SIZE_KEY) maxFileSizeMb: number = 100;
  @StorageLink(TERMINAL_FONT_SIZE_KEY) terminalFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_FAMILY_KEY) terminalFontFamily: string = 'monospace';
  @StorageLink(TERMINAL_EXTRA_KEYS_KEY) terminalExtraKeysEnabled: boolean = true;

  private readonly accentColor: string = '#0A84FF';
  private readonly iconColorOptions: string[] = [ICON_COLORFUL, '#1976C9', '#0F9D8A', '#7C5CE5', '#2E9B58', '#E18428', '#D84E78', '#667085'];

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  aboutToAppear(): void {
    this.refreshStorageSummary();
  }

  private fontSizeLabel(): string {
    if (this.terminalFontSizeMode === 'small') return this.t('common.small');
    if (this.terminalFontSizeMode === 'large') return this.t('common.large');
    return this.t('common.medium');
  }

  private cycleFontSize(): void {
    const next: string = this.terminalFontSizeMode === 'small' ? 'medium' :
      (this.terminalFontSizeMode === 'medium' ? 'large' : 'small');
    this.terminalFontSizeMode = next;
    AppSettingsRepository.setTerminalFontSize(next);
  }

  private cycleFontFamily(): void {
    const next: string = this.terminalFontFamily === 'monospace' ? 'sans-serif' :
      (this.terminalFontFamily === 'sans-serif' ? 'serif' : 'monospace');
    this.terminalFontFamily = next;
    AppSettingsRepository.setTerminalFontFamily(next);
  }

  private toggleExtraKeys(): void {
    this.terminalExtraKeysEnabled = !this.terminalExtraKeysEnabled;
    AppSettingsRepository.setTerminalExtraKeys(this.terminalExtraKeysEnabled);
  }

  private cycleMaxFileSize(): void {
    let next: number = 50;
    if (this.maxFileSizeMb === 50) next = 100;
    else if (this.maxFileSizeMb === 100) next = 200;
    else if (this.maxFileSizeMb === 200) next = 500;
    this.maxFileSizeMb = next;
    AppSettingsRepository.setMaxFileSize(next);
  }

  private directorySize(path: string): number {
    let total: number = 0;
    try {
      fs.listFileSync(path).forEach((name: string) => {
        const child: string = path + '/' + name;
        try {
          const stat: fs.Stat = fs.statSync(child);
          total += stat.isDirectory() ? this.directorySize(child) : stat.size;
        } catch (error) {
        }
      });
    } catch (error) {
    }
    return total;
  }

  private formatBytes(bytes: number): string {
    if (bytes >= 1048576) return (bytes / 1048576).toFixed(2) + ' MB';
    if (bytes >= 1024) return (bytes / 1024).toFixed(1) + ' KB';
    return bytes.toString() + ' B';
  }

  private refreshStorageSummary(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.storageSummary = this.t('settings.cacheUsed') + this.formatBytes(this.directorySize(context.cacheDir)) +
      ' · ' + this.t('settings.filesUsed') + this.formatBytes(this.directorySize(context.filesDir));
  }

  private clearCache(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      fs.listFileSync(context.cacheDir).forEach((name: string) => {
        const path: string = context.cacheDir + '/' + name;
        try {
          const stat: fs.Stat = fs.statSync(path);
          if (!stat.isDirectory()) fs.unlinkSync(path);
        } catch (error) {
        }
      });
    } catch (error) {
    }
    this.refreshStorageSummary();
    this.toast(this.t('settings.cacheCleared'));
  }

  private textPrimary(): string {
    return AppTheme.textPrimary(this.themeMode);
  }

  private textSecond(): string {
    return AppTheme.textSecond(this.themeMode);
  }

  private pageBg(): string {
    return AppTheme.pageBg(this.themeMode);
  }

  private cardBg(): string {
    return AppTheme.cardBg(this.themeMode);
  }

  private elevatedBg(): string {
    return AppTheme.elevatedBg(this.themeMode);
  }

  private lineColor(): string {
    return AppTheme.line(this.themeMode);
  }

  private chipBg(): string {
    return AppTheme.chipBg(this.themeMode);
  }

  private iconSoftBg(): string {
    return AppTheme.iconSoftBg(this.themeMode);
  }

  private controlBg(): string {
    return AppTheme.controlBg(this.themeMode);
  }

  private controlText(): string {
    return AppTheme.controlText(this.themeMode);
  }

  private toast(message: string): void {
    promptAction.showToast({ message: message, duration: 1800 });
  }

  private setThemeMode(mode: string): void {
    this.themeMode = mode;
    AppSettingsRepository.setThemeMode(mode);
    this.toast(this.t('settings.themeToast'));
  }

  private iconColorLabel(mode: string): string {
    const keys: string[] = ['settings.iconColorful', 'settings.iconBlue', 'settings.iconCyan', 'settings.iconPurple',
      'settings.iconGreen', 'settings.iconOrange', 'settings.iconRose', 'settings.iconGray'];
    const index: number = this.iconColorOptions.indexOf(mode);
    return this.t(keys[index < 0 ? 0 : index]);
  }

  private iconColorSelectedIndex(): number {
    const index: number = this.iconColorOptions.indexOf(this.iconColorMode);
    return index < 0 ? 0 : index;
  }

  private setIconColorMode(mode: string): void {
    this.iconColorMode = mode;
    AppSettingsRepository.setIconColorMode(mode);
  }

  private iconFilter(color: string): drawing.ColorFilter {
    return createIconColorFilter(color, this.iconColorMode);
  }

  @Builder
  IconColorLegend(mode: string) {
    Row({ space: 2 }) {
      if (mode === ICON_COLORFUL) {
        ForEach(['#1976C9', '#0F9D8A', '#7C5CE5', '#D84E78'], (color: string) => {
          Circle().width(5).height(5).fill(color)
        })
      } else {
        Circle().width(12).height(12).fill(mode)
      }
    }.width(24).justifyContent(FlexAlign.Center)
  }

  @Builder
  IconColorPickerPopup() {
    Column() {
      ForEach(this.iconColorOptions, (mode: string) => {
        Row({ space: 8 }) {
          this.IconColorLegend(mode)
          Text(this.iconColorLabel(mode)).fontSize(14).fontColor(this.textPrimary()).layoutWeight(1)
          if (mode === this.iconColorMode) {
            Circle().width(6).height(6).fill(this.accentColor)
          }
        }.width('100%').height(40).padding({ left: 10, right: 10 })
          .backgroundColor(mode === this.iconColorMode ? this.iconSoftBg() : Color.Transparent).borderRadius(9)
          .onClick(() => {
            this.setIconColorMode(mode);
            this.showIconColorPicker = false;
          })
      })
    }.width(178).padding(6).backgroundColor(this.cardBg()).borderRadius(12)
      .border({ width: 1, color: this.lineColor() })
  }

  private setLanguage(language: string): void {
    this.language = language;
    AppSettingsRepository.setLanguage(language);
    this.toast(I18n.t(language, 'settings.languageToast'));
  }

  private languageSummaryText(): string {
    const effectiveLanguage: string = AppSettingsRepository.effectiveLanguage(this.language);
    const effectiveName: string = I18n.t(effectiveLanguage,
      effectiveLanguage === LANG_EN ? 'common.english' : 'common.chinese');
    if (this.language === LANG_SYSTEM) {
      return this.t('settings.languageSystemSub') + effectiveName;
    }
    return effectiveName;
  }

  @Builder
  Header() {
    Row() {
      Image($rawfile('ft_back.svg'))
        .width(24)
        .height(24)
        .colorFilter(this.iconFilter(this.textPrimary()))
        .margin({ left: 10, right: 10 })
        .onClick(() => router.back())
      Text(this.t('settings.title'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.textPrimary())
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Blank().width(44)
    }
    .width('100%')
    .height(64)
    .padding({ left: 14, right: 14, top: 8 })
  }

  @Builder
  SectionTitle(title: string) {
    Text(title)
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .fontColor(AppTheme.textMuted(this.themeMode))
      .width('92%')
      .margin({ top: 16, bottom: 8 })
  }

  @Builder
  IconBox(icon: Resource, color: string) {
    Row() {
      Image(icon)
        .width(OptionLayout.ICON_SIZE)
        .height(OptionLayout.ICON_SIZE)
        .colorFilter(this.iconFilter(color))
    }
    .width(OptionLayout.ICON_BOX_SIZE)
    .height(OptionLayout.ICON_BOX_SIZE)
    .justifyContent(FlexAlign.Center)
    .margin({ right: OptionLayout.ICON_GAP })
  }

  @Builder
  SegmentButton(title: string, selected: boolean, width: number, action: () => void) {
    Text(title)
      .fontSize(12)
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(selected ? this.controlText() : this.textSecond())
      .width(width)
      .height(32)
      .textAlign(TextAlign.Center)
      .backgroundColor(selected ? this.controlBg() : this.chipBg())
      .borderRadius(10)
      .onClick(action)
  }

  @Builder
  ThemeModeRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox($rawfile('settings_palette.svg'), '#20B8E6')
        Column({ space: 1 }) {
          Text(this.t('settings.theme'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light'))
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Row({ space: 8 }) {
          this.SegmentButton(this.t('common.light'), this.themeMode !== THEME_DARK, 64,
            () => this.setThemeMode(THEME_LIGHT))
          this.SegmentButton(this.t('common.dark'), this.themeMode === THEME_DARK, 64,
            () => this.setThemeMode(THEME_DARK))
        }
      }
      .width('100%')
      .height(OptionLayout.SEGMENT_ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: 12 })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  IconColorRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox($rawfile('settings_palette.svg'), '#D84E78')
        Column({ space: 1 }) {
          Text(this.t('settings.iconColor')).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(this.t('settings.iconColorSub')).fontSize(12).fontColor(this.textSecond()).maxLines(1)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Row({ space: 5 }) {
          this.IconColorLegend(this.iconColorMode)
          Text(this.iconColorLabel(this.iconColorMode)).fontSize(13).fontColor(this.textPrimary())
          Image($rawfile('ft_up.svg')).width(14).height(14).rotate({ angle: 180 })
            .colorFilter(this.iconFilter(AppTheme.textMuted(this.themeMode)))
        }.height(34).padding({ left: 8, right: 8 }).backgroundColor(this.chipBg()).borderRadius(10)
          .onClick(() => this.showIconColorPicker = !this.showIconColorPicker)
          .bindPopup(this.showIconColorPicker, {
            builder: this.IconColorPickerPopup.bind(this), placement: Placement.BottomRight,
            popupColor: Color.Transparent, enableArrow: false,
            onStateChange: (event) => this.showIconColorPicker = event.isVisible
          })
      }.width('100%').height(OptionLayout.SEGMENT_ROW_HEIGHT)
        .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: 12 })
      if (showDivider) Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
    }
  }

  @Builder
  LanguageRow(showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox($rawfile('settings_language.svg'), '#1598E8')
        Column({ space: 1 }) {
          Text(this.t('settings.language'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(this.languageSummaryText())
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Row({ space: 6 }) {
          this.SegmentButton(this.t('common.system'), this.language === LANG_SYSTEM, 60,
            () => this.setLanguage(LANG_SYSTEM))
          this.SegmentButton(this.t('common.zhShort'), this.language === LANG_ZH, 44,
            () => this.setLanguage(LANG_ZH))
          this.SegmentButton('EN', this.language === LANG_EN, 44, () => this.setLanguage(LANG_EN))
        }
      }
      .width('100%')
      .height(OptionLayout.SEGMENT_ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: 12 })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  ValueRow(icon: Resource, title: string, value: string, color: string, action: () => void,
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox(icon, color)
        Column({ space: 1 }) {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          if (value.length > 0) {
            Text(value)
              .fontSize(12)
              .fontColor(this.textSecond())
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Image($rawfile('ft_up.svg'))
          .width(18)
          .height(18)
          .rotate({ angle: 90 })
          .colorFilter(this.iconFilter(AppTheme.textMuted(this.themeMode)))
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      .onClick(action)
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  @Builder
  ToggleRow(icon: Resource, title: string, enabled: boolean, color: string, action: (value: boolean) => void,
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox(icon, color)
        Column({ space: 1 }) {
          Text(title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.textPrimary())
          Text(enabled ? this.t('common.enabled') : this.t('common.disabled'))
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: enabled })
          .selectedColor(AppTheme.switchOn(this.themeMode))
          .switchPointColor(Color.White)
          .onChange(action)
      }
      .width('100%')
      .height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.TOGGLE_RIGHT_PADDING })
      if (showDivider) {
        Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
      }
    }
  }

  build() {
    Column() {
      this.Header()
      Scroll() {
        Column() {
          this.SectionTitle(this.t('settings.appearance'))
          Column() {
            this.LanguageRow()
            this.ThemeModeRow()
            this.IconColorRow()
            this.ValueRow($rawfile('settings_display.svg'), this.t('settings.fontSize'), this.fontSizeLabel(), '#7356E8',
              () => this.cycleFontSize(), false)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(18)
          .clip(true)

          this.SectionTitle(this.t('settings.files'))
          Column() {
            this.ToggleRow($rawfile('settings_folder.svg'), this.t('settings.autoSave'), this.autoSave, '#6554D9',
              (value: boolean) => { this.autoSave = value; AppSettingsRepository.setAutoSave(value); })
            this.ToggleRow($rawfile('settings_update.svg'), this.t('settings.autoCompress'), this.autoCompress, '#FF9F0A',
              (value: boolean) => { this.autoCompress = value; AppSettingsRepository.setAutoCompress(value); })
            this.ValueRow($rawfile('ft_file.svg'), this.t('settings.maxFile'), this.maxFileSizeMb.toString() + ' MB', '#0A84FF',
              () => this.cycleMaxFileSize(), false)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(18)
          .clip(true)

          Text(this.t('settings.filesHint'))
            .fontSize(12)
            .fontColor(this.textSecond())
            .width('88%')
            .margin({ top: 8 })

          this.SectionTitle(this.t('settings.storage'))
          Column() {
            this.ValueRow($rawfile('settings_update.svg'), this.t('settings.importExport'), this.t('settings.importExportSub'), '#22C55E',
              () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
            this.ValueRow($rawfile('ft_delete.svg'), this.t('settings.clearCache'), this.t('settings.clearCacheSub'), '#FF2965',
              () => this.clearCache())
            this.ValueRow($rawfile('settings_server.svg'), this.t('settings.storageSpace'),
              this.storageSummary.length > 0 ? this.storageSummary : this.t('settings.storageSpaceSub'), '#32B4DE',
              () => this.refreshStorageSummary(), false)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(18)
          .clip(true)

          this.SectionTitle(this.t('mine.terminal'))
          Column() {
            this.ValueRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'), this.terminalFontFamily, '#0A84FF',
              () => this.cycleFontFamily())
            this.ValueRow($rawfile('settings_palette.svg'), this.t('terminalSettings.theme'),
              this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light'), '#6554D9',
              () => this.setThemeMode(this.themeMode === THEME_DARK ? THEME_LIGHT : THEME_DARK))
            this.ValueRow($rawfile('settings_tune.svg'), this.t('terminalSettings.fontSize'),
              this.fontSizeLabel(), '#20B8E6', () => this.cycleFontSize())
            this.ValueRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
              this.terminalExtraKeysEnabled ? this.t('common.enabled') : this.t('common.disabled'), '#FF9F0A',
              () => this.toggleExtraKeys(), false)
          }
          .width(OptionLayout.CARD_WIDTH)
          .backgroundColor(this.cardBg())
          .borderRadius(OptionLayout.CARD_RADIUS)
          .clip(true)
          .margin({ bottom: 24 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .backgroundColor(this.pageBg())
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .backgroundColor(this.pageBg())
  }
}
