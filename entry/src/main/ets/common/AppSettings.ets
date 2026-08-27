import common from '@ohos.app.ability.common';
import dataPreferences from '@ohos.data.preferences';
import i18n from '@ohos.i18n';
import { DynamicAppIconManager } from './DynamicAppIconManager';

export const APP_THEME_KEY: string = 'appThemeMode';
export const APP_LANGUAGE_KEY: string = 'appLanguage';
export const DEBUG_KEEP_SCREEN_ON_KEY: string = 'debugKeepScreenOn';
export const TERMINAL_FONT_SIZE_KEY: string = 'terminalFontSizeMode';
export const TERMINAL_FONT_FAMILY_KEY: string = 'terminalFontFamily';
export const AUTO_SAVE_KEY: string = 'autoSaveFiles';
export const AUTO_COMPRESS_KEY: string = 'autoCompressFiles';
export const MAX_FILE_SIZE_KEY: string = 'maxFileSizeMb';
export const TERMINAL_EXTRA_KEYS_KEY: string = 'terminalExtraKeysEnabled';
export const ICON_COLOR_MODE_KEY: string = 'iconColorMode';
export const ICON_COLORFUL: string = 'colorful';
export const THEME_LIGHT: string = 'light';
export const THEME_DARK: string = 'dark';
export const LANG_SYSTEM: string = 'system';
export const LANG_ZH: string = 'zh';
export const LANG_EN: string = 'en';

const PREFERENCES_NAME: string = 'opentabssh_app_settings';

class AppSettingsStore {
  private store: dataPreferences.Preferences | undefined = undefined;
  private initialized: boolean = false;

  initialize(context: common.Context): void {
    this.ensureStorageDefaults();
    if (this.initialized) {
      return;
    }
    try {
      this.store = dataPreferences.getPreferencesSync(context, { name: PREFERENCES_NAME });
      const themeValue: string = this.normalizeTheme(this.store.getSync(APP_THEME_KEY, THEME_LIGHT) as string);
      const languageValue: string = this.normalizeLanguage(this.store.getSync(APP_LANGUAGE_KEY, LANG_SYSTEM) as string);
      const keepScreenOn: boolean = this.store.getSync(DEBUG_KEEP_SCREEN_ON_KEY, true) as boolean;
      const terminalFontSize: string = this.normalizeTerminalFontSize(
        this.store.getSync(TERMINAL_FONT_SIZE_KEY, 'medium') as string);
      const terminalFontFamily: string = this.normalizeTerminalFontFamily(
        this.store.getSync(TERMINAL_FONT_FAMILY_KEY, 'monospace') as string);
      const autoSave: boolean = this.store.getSync(AUTO_SAVE_KEY, true) as boolean;
      const autoCompress: boolean = this.store.getSync(AUTO_COMPRESS_KEY, false) as boolean;
      const maxFileSize: number = this.store.getSync(MAX_FILE_SIZE_KEY, 100) as number;
      const terminalExtraKeys: boolean = this.store.getSync(TERMINAL_EXTRA_KEYS_KEY, true) as boolean;
      const iconColorMode: string = this.normalizeIconColorMode(
        this.store.getSync(ICON_COLOR_MODE_KEY, ICON_COLORFUL) as string);
      AppStorage.setOrCreate<string>(APP_THEME_KEY, themeValue);
      AppStorage.setOrCreate<string>(APP_LANGUAGE_KEY, languageValue);
      AppStorage.setOrCreate<boolean>(DEBUG_KEEP_SCREEN_ON_KEY, keepScreenOn);
      AppStorage.setOrCreate<string>(TERMINAL_FONT_SIZE_KEY, terminalFontSize);
      AppStorage.setOrCreate<string>(TERMINAL_FONT_FAMILY_KEY, terminalFontFamily);
      AppStorage.setOrCreate<boolean>(AUTO_SAVE_KEY, autoSave);
      AppStorage.setOrCreate<boolean>(AUTO_COMPRESS_KEY, autoCompress);
      AppStorage.setOrCreate<number>(MAX_FILE_SIZE_KEY, this.normalizeMaxFileSize(maxFileSize));
      AppStorage.setOrCreate<boolean>(TERMINAL_EXTRA_KEYS_KEY, terminalExtraKeys);
      AppStorage.setOrCreate<string>(ICON_COLOR_MODE_KEY, iconColorMode);
      this.initialized = true;
    } catch (error) {
      this.store = undefined;
      this.initialized = true;
    }
  }

  currentThemeMode(): string {
    return this.normalizeTheme(AppStorage.get<string>(APP_THEME_KEY) || THEME_LIGHT);
  }

  currentLanguage(): string {
    return this.normalizeLanguage(AppStorage.get<string>(APP_LANGUAGE_KEY) || LANG_SYSTEM);
  }

  effectiveLanguage(language: string = this.currentLanguage()): string {
    return resolveEffectiveLanguage(language);
  }

  setThemeMode(mode: string): void {
    const nextMode: string = this.normalizeTheme(mode);
    AppStorage.setOrCreate<string>(APP_THEME_KEY, nextMode);
    this.persist(APP_THEME_KEY, nextMode);
  }

  setLanguage(language: string): void {
    const nextLanguage: string = this.normalizeLanguage(language);
    AppStorage.setOrCreate<string>(APP_LANGUAGE_KEY, nextLanguage);
    this.persist(APP_LANGUAGE_KEY, nextLanguage);
  }

  currentIconColorMode(): string {
    return this.normalizeIconColorMode(AppStorage.get<string>(ICON_COLOR_MODE_KEY) || ICON_COLORFUL);
  }

  isDebugKeepScreenOn(): boolean {
    const stored: boolean | undefined = AppStorage.get<boolean>(DEBUG_KEEP_SCREEN_ON_KEY);
    return stored === undefined ? true : stored;
  }

  setDebugKeepScreenOn(enabled: boolean): void {
    AppStorage.setOrCreate<boolean>(DEBUG_KEEP_SCREEN_ON_KEY, enabled);
    this.persist(DEBUG_KEEP_SCREEN_ON_KEY, enabled);
  }

  setTerminalFontSize(mode: string): void {
    const next: string = this.normalizeTerminalFontSize(mode);
    AppStorage.setOrCreate<string>(TERMINAL_FONT_SIZE_KEY, next);
    this.persist(TERMINAL_FONT_SIZE_KEY, next);
  }

  setTerminalFontFamily(family: string): void {
    const next: string = this.normalizeTerminalFontFamily(family);
    AppStorage.setOrCreate<string>(TERMINAL_FONT_FAMILY_KEY, next);
    this.persist(TERMINAL_FONT_FAMILY_KEY, next);
  }

  setAutoSave(enabled: boolean): void {
    AppStorage.setOrCreate<boolean>(AUTO_SAVE_KEY, enabled);
    this.persist(AUTO_SAVE_KEY, enabled);
  }

  setAutoCompress(enabled: boolean): void {
    AppStorage.setOrCreate<boolean>(AUTO_COMPRESS_KEY, enabled);
    this.persist(AUTO_COMPRESS_KEY, enabled);
  }

  setMaxFileSize(sizeMb: number): void {
    const next: number = this.normalizeMaxFileSize(sizeMb);
    AppStorage.setOrCreate<number>(MAX_FILE_SIZE_KEY, next);
    this.persist(MAX_FILE_SIZE_KEY, next);
  }

  setTerminalExtraKeys(enabled: boolean): void {
    AppStorage.setOrCreate<boolean>(TERMINAL_EXTRA_KEYS_KEY, enabled);
    this.persist(TERMINAL_EXTRA_KEYS_KEY, enabled);
  }

  setIconColorMode(mode: string): void {
    const next: string = this.normalizeIconColorMode(mode);
    AppStorage.setOrCreate<string>(ICON_COLOR_MODE_KEY, next);
    this.persist(ICON_COLOR_MODE_KEY, next);
    DynamicAppIconManager.apply(next);
  }

  private ensureStorageDefaults(): void {
    AppStorage.setOrCreate<string>(APP_THEME_KEY, THEME_LIGHT);
    AppStorage.setOrCreate<string>(APP_LANGUAGE_KEY, LANG_SYSTEM);
    AppStorage.setOrCreate<boolean>(DEBUG_KEEP_SCREEN_ON_KEY, true);
    AppStorage.setOrCreate<string>(TERMINAL_FONT_SIZE_KEY, 'medium');
    AppStorage.setOrCreate<string>(TERMINAL_FONT_FAMILY_KEY, 'monospace');
    AppStorage.setOrCreate<boolean>(AUTO_SAVE_KEY, true);
    AppStorage.setOrCreate<boolean>(AUTO_COMPRESS_KEY, false);
    AppStorage.setOrCreate<number>(MAX_FILE_SIZE_KEY, 100);
    AppStorage.setOrCreate<boolean>(TERMINAL_EXTRA_KEYS_KEY, true);
    AppStorage.setOrCreate<string>(ICON_COLOR_MODE_KEY, ICON_COLORFUL);
  }

  private normalizeTheme(mode: string): string {
    return mode === THEME_DARK ? THEME_DARK : THEME_LIGHT;
  }

  private normalizeLanguage(language: string): string {
    if (language === LANG_SYSTEM || language === LANG_EN) {
      return language;
    }
    return LANG_ZH;
  }

  private normalizeTerminalFontSize(mode: string): string {
    if (mode === 'small' || mode === 'large') return mode;
    return 'medium';
  }

  private normalizeTerminalFontFamily(family: string): string {
    if (family === 'serif' || family === 'sans-serif') return family;
    return 'monospace';
  }

  private normalizeMaxFileSize(sizeMb: number): number {
    if (sizeMb === 50 || sizeMb === 200 || sizeMb === 500) return sizeMb;
    return 100;
  }

  private normalizeIconColorMode(mode: string): string {
    const supported: string[] = [ICON_COLORFUL, '#1976C9', '#0F9D8A', '#7C5CE5', '#2E9B58', '#E18428', '#D84E78', '#667085'];
    return supported.indexOf(mode) >= 0 ? mode : ICON_COLORFUL;
  }

  private persist(key: string, value: string | boolean | number): void {
    const store: dataPreferences.Preferences | undefined = this.store;
    if (store === undefined) {
      return;
    }
    try {
      store.putSync(key, value);
      store.flushSync();
    } catch (error) {
    }
  }
}

export const AppSettingsRepository: AppSettingsStore = new AppSettingsStore();

export function resolveEffectiveLanguage(language: string): string {
  if (language === LANG_SYSTEM) {
    const systemLanguage: string = currentSystemSupportedLanguage();
    return systemLanguage.length > 0 ? systemLanguage : LANG_ZH;
  }
  return language === LANG_EN ? LANG_EN : LANG_ZH;
}

function currentSystemSupportedLanguage(): string {
  try {
    const firstPreferred: string = i18n.System.getFirstPreferredLanguage();
    const matched: string = matchSupportedLanguage(firstPreferred);
    if (matched.length > 0) {
      return matched;
    }
  } catch (error) {
  }
  try {
    const preferredLanguages: string[] = i18n.System.getPreferredLanguageList();
    for (let i = 0; i < preferredLanguages.length; i++) {
      const matched: string = matchSupportedLanguage(preferredLanguages[i]);
      if (matched.length > 0) {
        return matched;
      }
    }
  } catch (error) {
  }
  try {
    const matched: string = matchSupportedLanguage(i18n.System.getSystemLanguage());
    if (matched.length > 0) {
      return matched;
    }
  } catch (error) {
  }
  try {
    return matchSupportedLanguage(i18n.System.getSystemLocale());
  } catch (error) {
  }
  return '';
}

function matchSupportedLanguage(languageTag: string): string {
  const tag: string = languageTag.toLowerCase().replace('_', '-');
  if (tag === LANG_EN || tag.startsWith('en-')) {
    return LANG_EN;
  }
  if (tag === LANG_ZH || tag.startsWith('zh-')) {
    return LANG_ZH;
  }
  return '';
}
