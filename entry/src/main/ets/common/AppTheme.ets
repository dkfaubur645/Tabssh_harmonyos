import { THEME_DARK } from './AppSettings';

export class AppTheme {
  static isDark(mode: string): boolean {
    return mode === THEME_DARK;
  }

  static pageBg(mode: string): string {
    return mode === THEME_DARK ? '#171A1E' : '#F0F4FA';
  }

  static cardBg(mode: string): string {
    return mode === THEME_DARK ? '#20242B' : '#FFFFFF';
  }

  static elevatedBg(mode: string): string {
    return mode === THEME_DARK ? '#252A33' : '#F7FAFF';
  }

  static textPrimary(mode: string): string {
    return mode === THEME_DARK ? '#F8FAFC' : '#171A1E';
  }

  static textSecond(mode: string): string {
    return mode === THEME_DARK ? '#AAB2C5' : '#5C6675';
  }

  static textMuted(mode: string): string {
    return mode === THEME_DARK ? '#7E879A' : '#7B8491';
  }

  static line(mode: string): string {
    return mode === THEME_DARK ? '#303642' : '#DDE4EF';
  }

  static chipBg(mode: string): string {
    return mode === THEME_DARK ? '#252A33' : '#E9EEF7';
  }

  static iconSoftBg(mode: string): string {
    return mode === THEME_DARK ? '#22334A' : '#E1F0FF';
  }

  static controlBg(mode: string): string {
    return mode === THEME_DARK ? '#294463' : '#D9ECFF';
  }

  static controlText(mode: string): string {
    return mode === THEME_DARK ? '#A9D5FF' : '#1976C9';
  }

  static dangerText(mode: string): string {
    return mode === THEME_DARK ? '#FF9B95' : '#B42318';
  }

  static warningText(mode: string): string {
    return mode === THEME_DARK ? '#FBCB74' : '#92400E';
  }

  static successText(mode: string): string {
    return mode === THEME_DARK ? '#86EFAC' : '#166534';
  }

  static infoText(mode: string): string {
    return mode === THEME_DARK ? '#7CC4FF' : '#075985';
  }

  static purpleText(mode: string): string {
    return mode === THEME_DARK ? '#C4B5FD' : '#6D28D9';
  }

  static cyanText(mode: string): string {
    return mode === THEME_DARK ? '#67E8F9' : '#0E7490';
  }

  static roseText(mode: string): string {
    return mode === THEME_DARK ? '#F9A8D4' : '#BE185D';
  }

  static switchOn(mode: string): string {
    return mode === THEME_DARK ? '#5B9ED6' : '#78B9ED';
  }

  static bottomNavBg(mode: string): string {
    return mode === THEME_DARK ? '#20000000' : '#30FFFFFF';
  }

  static bottomNavBorder(mode: string): string {
    return mode === THEME_DARK ? '#18FFFFFF' : '#28FFFFFF';
  }

  static bottomNavInactive(mode: string): string {
    return mode === THEME_DARK ? '#AAB2C5' : '#5C6675';
  }

  static shadow(mode: string): string {
    return mode === THEME_DARK ? '#30000000' : '#10000000';
  }

  static bottomNavShadow(mode: string): string {
    return '#18000000';
  }
}
