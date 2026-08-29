import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import drawing from '@ohos.graphics.drawing';
import { createIconColorFilter } from '../common/IconUtils';
import { AppTheme } from '../common/AppTheme';
import {
  AppSettingsRepository,
  APP_FONT_SIZE_KEY,
  EFFECTIVE_THEME_KEY,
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
  TERMINAL_THEME_KEY,
  TERMINAL_EXTRA_KEYS_KEY,
  THEME_DARK,
  THEME_APP,
  THEME_LIGHT,
  THEME_SYSTEM
} from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { OptionLayout } from '../common/OptionLayout';

@Entry
@Component
struct SettingsPage {
  @State storageSummary: string = '';
  @State showIconColorPicker: boolean = false;
  @State showChoicePicker: boolean = false;
  @State choicePickerId: string = '';
  @State choicePickerValue: string = '';
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink(EFFECTIVE_THEME_KEY) effectiveThemeMode: string = THEME_LIGHT;
  @State settingsRevision: number = 0;
  @StorageLink(ICON_COLOR_MODE_KEY) iconColorMode: string = ICON_COLORFUL;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  @StorageLink(AUTO_SAVE_KEY) autoSave: boolean = true;
  @StorageLink(AUTO_COMPRESS_KEY) autoCompress: boolean = false;
  @StorageLink(MAX_FILE_SIZE_KEY) maxFileSizeMb: number = 100;
  @StorageLink(APP_FONT_SIZE_KEY) appFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_SIZE_KEY) terminalFontSizeMode: string = 'medium';
  @StorageLink(TERMINAL_FONT_FAMILY_KEY) terminalFontFamily: string = 'monospace';
  @StorageLink(TERMINAL_THEME_KEY) terminalThemeMode: string = THEME_APP;
  @StorageLink(TERMINAL_EXTRA_KEYS_KEY) terminalExtraKeysEnabled: boolean = true;

  private readonly accentColor: string = '#0A84FF';
  private readonly iconColorOptions: string[] = [ICON_COLORFUL, '#1976C9', '#0F9D8A', '#7C5CE5', '#2E9B58', '#E18428', '#D84E78', '#667085'];
  private choicePickerItems: MenuElement[] = [];

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private refreshSettingsView(): void {
    setTimeout((): void => { this.settingsRevision = this.settingsRevision + 1; }, 0);
  }

  aboutToAppear(): void {
    this.refreshStorageSummary();
  }

  private sizeLabel(mode: string): string {
    if (mode === 'extraSmall') return this.t('common.extraSmall');
    if (mode === 'small') return this.t('common.small');
    if (mode === 'large') return this.t('common.large');
    return this.t('common.medium');
  }

  private setAppFontSize(mode: string): void {
    this.appFontSizeMode = mode;
    AppSettingsRepository.setAppFontSize(mode);
    this.refreshSettingsView();
  }

  private setTerminalFontSize(mode: string): void {
    this.terminalFontSizeMode = mode;
    AppSettingsRepository.setTerminalFontSize(mode);
    this.refreshSettingsView();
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

  private languageMenu(): MenuElement[] {
    return [
      { value: this.t('common.system'), action: () => this.setLanguage(LANG_SYSTEM) },
      { value: this.t('common.chinese'), action: () => this.setLanguage(LANG_ZH) },
      { value: this.t('common.english'), action: () => this.setLanguage(LANG_EN) }
    ];
  }

  private themeMenu(): MenuElement[] {
    return [
      { value: this.t('common.system'), action: () => this.setThemeMode(THEME_SYSTEM) },
      { value: this.t('common.light'), action: () => this.setThemeMode(THEME_LIGHT) },
      { value: this.t('common.dark'), action: () => this.setThemeMode(THEME_DARK) }
    ];
  }

  private terminalThemeMenu(): MenuElement[] {
    return [
      { value: this.t('common.followApp'), action: () => this.setTerminalTheme(THEME_APP) },
      { value: this.t('common.light'), action: () => this.setTerminalTheme(THEME_LIGHT) },
      { value: this.t('common.dark'), action: () => this.setTerminalTheme(THEME_DARK) }
    ];
  }

  private terminalThemeLabel(): string {
    if (this.terminalThemeMode === THEME_APP) return this.t('common.followApp');
    return this.terminalThemeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light');
  }

  private setTerminalTheme(mode: string): void {
    this.terminalThemeMode = mode;
    AppSettingsRepository.setTerminalTheme(mode);
    this.refreshSettingsView();
  }

  private themeModeLabel(): string {
    if (this.themeMode === THEME_SYSTEM) return this.t('common.system');
    return this.themeMode === THEME_DARK ? this.t('common.dark') : this.t('common.light');
  }

  private sizeMenu(terminal: boolean): MenuElement[] {
    const items: MenuElement[] = [];
    const modes: string[] = terminal ? ['extraSmall', 'small', 'medium', 'large'] : ['small', 'medium', 'large'];
    modes.forEach((mode: string) => {
      const item: MenuElement = { value: this.sizeLabel(mode), action: () =>
        terminal ? this.setTerminalFontSize(mode) : this.setAppFontSize(mode) };
      items.push(item);
    });
    return items;
  }

  private terminalFamilyMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    ['monospace', 'sans-serif', 'serif'].forEach((family: string) => {
      const item: MenuElement = { value: family, action: () => {
        this.terminalFontFamily = family; AppSettingsRepository.setTerminalFontFamily(family); this.refreshSettingsView(); } };
      items.push(item);
    });
    return items;
  }

  private maxFileMenu(): MenuElement[] {
    const items: MenuElement[] = [];
    [50, 100, 200, 500].forEach((size: number) => {
      const item: MenuElement = { value: size.toString() + ' MB', action: () => {
        this.maxFileSizeMb = size; AppSettingsRepository.setMaxFileSize(size); this.refreshSettingsView(); } };
      items.push(item);
    });
    return items;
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
    this.refreshSettingsView();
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
    this.refreshSettingsView();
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
    this.refreshSettingsView();
    this.toast(I18n.t(language, 'settings.languageToast'));
  }

  private languageSummaryText(): string {
    if (this.language === LANG_SYSTEM) return this.t('common.system');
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
    .height(50)
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })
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
  ChoicePickerPopup() {
    Column() {
      ForEach(this.choicePickerItems, (item: MenuElement) => {
        Row() {
          Text(item.value).fontSize(14).fontColor(this.textPrimary()).layoutWeight(1)
          if (item.value === this.choicePickerValue) {
            Circle().width(6).height(6).fill(this.accentColor)
          }
        }
        .width('100%').height(40).padding({ left: 12, right: 12 })
        .backgroundColor(item.value === this.choicePickerValue ? this.iconSoftBg() : Color.Transparent)
        .borderRadius(9)
        .onClick(() => {
          item.action();
          this.showChoicePicker = false;
        })
      })
    }.width(178).padding(6).backgroundColor(this.cardBg()).borderRadius(12)
      .border({ width: 1, color: this.lineColor() })
  }

  private openChoicePicker(id: string, value: string, items: MenuElement[]): void {
    this.choicePickerId = id;
    this.choicePickerValue = value;
    this.choicePickerItems = items;
    this.showChoicePicker = true;
  }

  @Builder
  ChoiceControl(id: string, value: string, items: MenuElement[]) {
    Row({ space: 5 }) {
      Text(value).fontSize(13).fontColor(this.textPrimary()).maxLines(1)
      Image($rawfile('ft_up.svg')).width(14).height(14).rotate({ angle: 180 })
        .colorFilter(this.iconFilter(AppTheme.textMuted(this.themeMode)))
    }
    .height(34)
    .padding({ left: 10, right: 8 })
    .backgroundColor(this.chipBg())
    .borderRadius(10)
    .onClick(() => this.openChoicePicker(id, value, items))
    .bindPopup(this.showChoicePicker && this.choicePickerId === id, {
      builder: this.ChoicePickerPopup.bind(this), placement: Placement.BottomRight,
      popupColor: Color.Transparent, enableArrow: false,
      onStateChange: (event) => {
        if (!event.isVisible && this.choicePickerId === id) this.showChoicePicker = false;
      }
    })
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
          Text(this.themeModeLabel())
            .fontSize(12)
            .fontColor(this.textSecond())
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        this.ChoiceControl('theme', this.themeModeLabel(),
          this.themeMenu())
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
      this.IconBox($rawfile('iconoir_color_filter.svg'), '#D84E78')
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
        this.ChoiceControl('language', this.languageSummaryText(), this.languageMenu())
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
  ChoiceValueRow(icon: Resource, title: string, value: string, color: string, items: MenuElement[],
    showDivider: boolean = true) {
    Column() {
      Row() {
        this.IconBox(icon, color)
        Column({ space: 1 }) {
          Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.textPrimary())
          Text(value).fontSize(12).fontColor(this.textSecond())
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        this.ChoiceControl(title, value, items)
      }
      .width('100%').height(OptionLayout.ROW_HEIGHT)
      .padding({ left: OptionLayout.HORIZONTAL_PADDING, right: OptionLayout.HORIZONTAL_PADDING })
      if (showDivider) Divider().color(this.lineColor()).margin({ left: OptionLayout.DIVIDER_START })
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
          this.ChoiceValueRow($rawfile('iconoir_text_size.svg'), this.t('settings.fontSize'),
              this.sizeLabel(this.appFontSizeMode), '#7356E8', this.sizeMenu(false), false)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(18)
          .clip(true)

          this.SectionTitle(this.t('settings.files'))
          Column() {
          this.ToggleRow($rawfile('iconoir_floppy_disk.svg'), this.t('settings.autoSave'), this.autoSave, '#6554D9',
              (value: boolean) => { this.autoSave = value; AppSettingsRepository.setAutoSave(value); })
          this.ToggleRow($rawfile('iconoir_compress.svg'), this.t('settings.autoCompress'), this.autoCompress, '#FF9F0A',
              (value: boolean) => { this.autoCompress = value; AppSettingsRepository.setAutoCompress(value); })
            this.ChoiceValueRow($rawfile('ft_file.svg'), this.t('settings.maxFile'),
              this.maxFileSizeMb.toString() + ' MB', '#0A84FF', this.maxFileMenu(), false)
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
          this.ValueRow($rawfile('iconoir_upload_data_window.svg'), this.t('settings.importExport'), this.t('settings.importExportSub'), '#22C55E',
              () => router.pushUrl({ url: 'pages/ConnectionImportExportPage' }))
          this.ValueRow($rawfile('iconoir_trash.svg'), this.t('settings.clearCache'), this.t('settings.clearCacheSub'), '#FF2965',
              () => this.clearCache())
          this.ValueRow($rawfile('iconoir_hard_drive.svg'), this.t('settings.storageSpace'),
              this.storageSummary.length > 0 ? this.storageSummary : this.t('settings.storageSpaceSub'), '#32B4DE',
              () => this.refreshStorageSummary(), false)
          }
          .width('92%')
          .backgroundColor(this.cardBg())
          .borderRadius(18)
          .clip(true)

          this.SectionTitle(this.t('mine.terminal'))
          Column() {
            this.ChoiceValueRow($rawfile('settings_display.svg'), this.t('terminalSettings.font'),
              this.terminalFontFamily, '#0A84FF', this.terminalFamilyMenu())
          this.ChoiceValueRow($rawfile('iconoir_half_moon.svg'), this.t('terminalSettings.theme'),
              this.terminalThemeLabel(),
              '#6554D9', this.terminalThemeMenu())
          this.ChoiceValueRow($rawfile('iconoir_text_arrows_up_down.svg'), this.t('terminalSettings.fontSize'),
              this.sizeLabel(this.terminalFontSizeMode), '#20B8E6', this.sizeMenu(true))
            this.ToggleRow($rawfile('settings_terminal.svg'), this.t('terminalSettings.keyboard'),
              this.terminalExtraKeysEnabled, '#FF9F0A', (value: boolean) => {
                this.terminalExtraKeysEnabled = value; AppSettingsRepository.setTerminalExtraKeys(value);
              }, false)
          }
          .width(OptionLayout.CARD_WIDTH)
          .backgroundColor(this.cardBg())
          .borderRadius(OptionLayout.CARD_RADIUS)
          .clip(true)
          .margin({ bottom: 24 })
        }
        .id('settings-page-content-' + this.settingsRevision.toString() + '-' + this.effectiveThemeMode)
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .backgroundColor(this.pageBg())
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Start)
    .padding({ top: this.avoidStatusBarHeight, bottom: this.avoidNavigationBarHeight })
    .backgroundColor(this.pageBg())
  }
}
