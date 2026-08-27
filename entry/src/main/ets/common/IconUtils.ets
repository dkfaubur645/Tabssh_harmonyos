import drawing from '@ohos.graphics.drawing';
import { ICON_COLORFUL, ICON_COLOR_MODE_KEY } from './AppSettings';

export const ICON_DEFAULT_COLORS: string[] = ['#1976C9', '#0F9D8A', '#7C5CE5', '#E18428', '#D84E78', '#2E9B58', '#5570C8'];

export function resolveIconColor(defaultColor: string, selectedMode: string = ''): string {
  const selected: string = selectedMode.length > 0 ? selectedMode :
    (AppStorage.get<string>(ICON_COLOR_MODE_KEY) || ICON_COLORFUL);
  return selected === ICON_COLORFUL ? defaultColor : selected;
}

export function iconDefaultColor(index: number): string {
  return ICON_DEFAULT_COLORS[Math.abs(index) % ICON_DEFAULT_COLORS.length];
}

function toArgbColor(color: string): number {
  const normalized: string = color.trim().startsWith('#') ? color.trim().substring(1) : color.trim();
  if (normalized.length === 8) {
    return parseInt(normalized, 16);
  }
  return 0xFF000000 + parseInt(normalized, 16);
}

export function createIconColorFilter(color: string, selectedMode: string = ''): drawing.ColorFilter {
  return drawing.ColorFilter.createBlendModeColorFilter(
    toArgbColor(resolveIconColor(color, selectedMode)), drawing.BlendMode.SRC_IN);
}
