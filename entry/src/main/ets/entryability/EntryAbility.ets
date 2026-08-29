import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import display from '@ohos.display';
import { TerminalSessionManager } from '../common/services/TerminalSessionManager';
import { ProfileRepository } from '../common/storage/ProfileRepository';
import { AppSettingsRepository, THEME_DARK } from '../common/AppSettings';
import { DynamicAppIconManager } from '../common/DynamicAppIconManager';

export default class EntryAbility extends UIAbility {
  onForeground(): void {
    DynamicAppIconManager.apply(AppSettingsRepository.currentIconColorMode());
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    AppSettingsRepository.initialize(this.context);
    this.refreshSystemTheme();
    DynamicAppIconManager.apply(AppSettingsRepository.currentIconColorMode());
    AppStorage.setOrCreate<number>('profileRefreshToken', new Date().getTime());
    AppStorage.setOrCreate<number>('avoidKeyboardHeight', 0);
    windowStage.getMainWindow()
      .then((mainWindow: window.Window) => this.configureMainWindow(mainWindow))
      .catch(() => {});
    ProfileRepository.initialize(this.context)
      .then(() => windowStage.loadContent('pages/Index'))
      .catch(() => windowStage.loadContent('pages/Index'));
  }

  onConfigurationUpdate(): void {
    this.refreshSystemTheme();
  }

  onBackground(): void {
    TerminalSessionManager.closeAll();
    ProfileRepository.clearSensitiveFields();
  }

  private configureMainWindow(mainWindow: window.Window): void {
    const isDark: boolean = AppSettingsRepository.effectiveThemeMode() === THEME_DARK;
    const barContentColor: string = isDark ? '#F8FAFC' : '#111827';
    mainWindow.setWindowPrivacyMode(true).catch(() => {});
    mainWindow.setWindowKeepScreenOn(AppSettingsRepository.isDebugKeepScreenOn()).catch(() => {});
    mainWindow.setWindowLayoutFullScreen(true).catch(() => {});
    mainWindow.setWindowSystemBarEnable(['status', 'navigation']).catch(() => {});
    mainWindow.setWindowSystemBarProperties({
      statusBarColor: '#00000000',
      navigationBarColor: '#00000000',
      statusBarContentColor: barContentColor,
      navigationBarContentColor: barContentColor,
      isStatusBarLightIcon: isDark,
      isNavigationBarLightIcon: isDark
    }).catch(() => {});
    this.updateAvoidAreas(mainWindow);
    mainWindow.on('windowRectChange', () => this.updateAvoidAreas(mainWindow));
    mainWindow.on('keyboardHeightChange', (height: number) => {
      const keyboardHeightVp: number = Math.ceil(height / this.displayDensity());
      AppStorage.setOrCreate<number>('avoidKeyboardHeight', keyboardHeightVp > 0 ? keyboardHeightVp : 0);
    });
  }

  private updateAvoidAreas(mainWindow: window.Window): void {
    try {
      const systemArea: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const cutoutArea: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const gestureArea: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM_GESTURE);
      const density: number = this.displayDensity();
      const topPx: number = Math.max(systemArea.topRect.height, cutoutArea.topRect.height);
      const bottomPx: number = Math.max(systemArea.bottomRect.height, gestureArea.bottomRect.height);
      AppStorage.setOrCreate<number>('avoidStatusBarHeight', Math.ceil(topPx / density));
      AppStorage.setOrCreate<number>('avoidNavigationBarHeight', Math.ceil(bottomPx / density));
    } catch (error) {
      AppStorage.setOrCreate<number>('avoidStatusBarHeight', 0);
      AppStorage.setOrCreate<number>('avoidNavigationBarHeight', 0);
    }
  }

  private displayDensity(): number {
    try {
      const currentDisplay: display.Display = display.getDefaultDisplaySync();
      if (currentDisplay.densityPixels > 0) {
        return currentDisplay.densityPixels;
      }
    } catch (error) {
    }
    return 1;
  }

  private refreshSystemTheme(): void {
    try {
      const colorMode: number = this.context.resourceManager.getConfigurationSync().colorMode;
      if (colorMode === 0) AppSettingsRepository.updateSystemTheme(true);
      else if (colorMode === 1) AppSettingsRepository.updateSystemTheme(false);
    } catch (error) {
    }
  }
}
