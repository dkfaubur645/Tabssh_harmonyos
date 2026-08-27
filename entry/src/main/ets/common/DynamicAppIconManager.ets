import { appInfoManager } from '@kit.AppGalleryKit';

const COLORFUL_MODE: string = 'colorful';
const DAY_MS: number = 24 * 60 * 60 * 1000;

export class DynamicAppIconManager {
  private static readonly colorTokens: Record<string, string[]> = {
    '#1976C9': ['blue', '1976c9'],
    '#0F9D8A': ['cyan', 'teal', '0f9d8a'],
    '#7C5CE5': ['purple', '7c5ce5'],
    '#2E9B58': ['green', '2e9b58'],
    '#E18428': ['orange', 'e18428'],
    '#D84E78': ['rose', 'pink', 'd84e78'],
    '#667085': ['gray', 'grey', '667085']
  };

  static async apply(mode: string): Promise<void> {
    try {
      const icons: appInfoManager.DynamicIconInfo[] = await appInfoManager.queryDynamicIcons();
      if (icons.length === 0) return;
      const selected: appInfoManager.DynamicIconInfo | undefined = mode === COLORFUL_MODE ?
        DynamicAppIconManager.dailyIcon(icons) : DynamicAppIconManager.fixedIcon(icons, mode);
      if (selected === undefined) {
        await appInfoManager.disableDynamicIcon();
        AppStorage.setOrCreate<string>('dynamicAppIconId', 'default');
        return;
      }
      if (!selected.enabled) await appInfoManager.selectDynamicIcon(selected.iconId);
      AppStorage.setOrCreate<string>('dynamicAppIconId', selected.iconId);
      AppStorage.setOrCreate<number>('dynamicAppIconDay', Math.floor(new Date().getTime() / DAY_MS));
    } catch (error) {
      // AppGallery dynamic icons are optional. USB builds and regions without icon data use the manifest icon.
      AppStorage.setOrCreate<string>('dynamicAppIconId', 'default');
    }
  }

  private static dailyIcon(icons: appInfoManager.DynamicIconInfo[]): appInfoManager.DynamicIconInfo {
    const day: number = Math.floor(new Date().getTime() / DAY_MS);
    return icons[Math.abs(day) % icons.length];
  }

  private static fixedIcon(icons: appInfoManager.DynamicIconInfo[], mode: string):
    appInfoManager.DynamicIconInfo | undefined {
    const tokens: string[] | undefined = DynamicAppIconManager.colorTokens[mode.toUpperCase()];
    if (tokens === undefined) return undefined;
    return icons.find((icon: appInfoManager.DynamicIconInfo) => {
      const searchable: string = (icon.iconId + ' ' + icon.iconUrl).toLowerCase();
      return tokens.some((token: string) => searchable.indexOf(token) >= 0);
    });
  }
}
