import { EFFECTIVE_THEME_KEY, THEME_DARK, THEME_SYSTEM } from './AppSettings';

export class AppTheme {
  static isDark(mode: string): boolean {
    if (mode === THEME_SYSTEM) return AppStorage.get<string>(EFFECTIVE_THEME_KEY) === THEME_DARK;
    return mode === THEME_DARK;
  }

  static pageBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#171A1E' : '#F0F4FA';
  }

  static cardBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#20242B' : '#FFFFFF';
  }

  static elevatedBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#252A33' : '#F7FAFF';
  }

  static textPrimary(mode: string): string {
    return AppTheme.isDark(mode) ? '#F8FAFC' : '#171A1E';
  }

  static textSecond(mode: string): string {
    return AppTheme.isDark(mode) ? '#AAB2C5' : '#5C6675';
  }

  static textMuted(mode: string): string {
    return AppTheme.isDark(mode) ? '#7E879A' : '#7B8491';
  }

  static line(mode: string): string {
    return AppTheme.isDark(mode) ? '#303642' : '#DDE4EF';
  }

  static chipBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#252A33' : '#E9EEF7';
  }

  static iconSoftBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#22334A' : '#E1F0FF';
  }

  static controlBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#294463' : '#D9ECFF';
  }

  static controlText(mode: string): string {
    return AppTheme.isDark(mode) ? '#A9D5FF' : '#1976C9';
  }

  static dangerText(mode: string): string {
    return AppTheme.isDark(mode) ? '#FF9B95' : '#B42318';
  }

  static warningText(mode: string): string {
    return AppTheme.isDark(mode) ? '#FBCB74' : '#92400E';
  }

  static successText(mode: string): string {
    return AppTheme.isDark(mode) ? '#86EFAC' : '#166534';
  }

  static infoText(mode: string): string {
    return AppTheme.isDark(mode) ? '#7CC4FF' : '#075985';
  }

  static purpleText(mode: string): string {
    return AppTheme.isDark(mode) ? '#C4B5FD' : '#6D28D9';
  }

  static cyanText(mode: string): string {
    return AppTheme.isDark(mode) ? '#67E8F9' : '#0E7490';
  }

  static roseText(mode: string): string {
    return AppTheme.isDark(mode) ? '#F9A8D4' : '#BE185D';
  }

  static switchOn(mode: string): string {
    return AppTheme.isDark(mode) ? '#5B9ED6' : '#78B9ED';
  }

  static bottomNavBg(mode: string): string {
    return AppTheme.isDark(mode) ? '#20000000' : '#30FFFFFF';
  }

  static headerStrong(mode: string): string {
    return AppTheme.isDark(mode) ? '#E6171A1E' : '#ECF0F4FA';
  }

  static headerSoft(mode: string): string {
    return AppTheme.isDark(mode) ? '#78171A1E' : '#88F0F4FA';
  }

  static headerClear(mode: string): string {
    return AppTheme.isDark(mode) ? '#00171A1E' : '#00F0F4FA';
  }

  static headerGradient(mode: string): Array<[string, number]> {
    return AppTheme.isDark(mode) ?
      [['#BB171A1E', 0.0], ['#AA171A1E', 0.05], ['#99171A1E', 0.12], ['#88171A1E', 0.22],
        ['#77171A1E', 0.35], ['#66171A1E', 0.52], ['#55171A1E', 0.72], ['#33171A1E', 0.88],
        ['#00171A1E', 1.0]] :
      [['#C0F0F4FA', 0.0], ['#B0F0F4FA', 0.05], ['#A0F0F4FA', 0.12], ['#90F0F4FA', 0.22],
        ['#80F0F4FA', 0.35], ['#70F0F4FA', 0.52], ['#50F0F4FA', 0.72], ['#30F0F4FA', 0.88],
        ['#00F0F4FA', 1.0]];
  }

  static bottomNavBorder(mode: string): string {
    return AppTheme.isDark(mode) ? '#18FFFFFF' : '#28FFFFFF';
  }

  static bottomNavInactive(mode: string): string {
    return AppTheme.isDark(mode) ? '#AAB2C5' : '#5C6675';
  }

  static shadow(mode: string): string {
    return AppTheme.isDark(mode) ? '#30000000' : '#10000000';
  }

  static bottomNavShadow(mode: string): string {
    return '#18000000';
  }
}
