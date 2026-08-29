import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { AppTheme } from '../common/AppTheme';
import { LANG_ZH, THEME_LIGHT } from '../common/AppSettings';
import { I18n } from '../common/I18n';
import { createIconColorFilter } from '../common/IconUtils';

interface MonitorWebParams {
  url: string;
  title: string;
}

@Entry
@Component
struct MonitorWebPage {
  @State pageUrl: string = '';
  @State pageTitle: string = '';
  @State loading: boolean = true;
  @State errorText: string = '';
  private lastSuccessfulUrl: string = '';
  private mainFrameLoadFailed: boolean = false;
  @StorageProp('avoidStatusBarHeight') avoidStatusBarHeight: number = 0;
  @StorageProp('avoidNavigationBarHeight') avoidNavigationBarHeight: number = 0;
  @StorageLink('appThemeMode') themeMode: string = THEME_LIGHT;
  @StorageLink('appLanguage') language: string = LANG_ZH;
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    const params = router.getParams() as MonitorWebParams;
    const candidate: string = params === undefined || params.url === undefined ? '' : params.url;
    if (candidate.startsWith('http://') || candidate.startsWith('https://')) {
      this.pageUrl = candidate;
      this.pageTitle = params.title === undefined ? this.t('monitor.webTitle') : params.title;
    } else {
      this.errorText = this.t('monitor.webUnavailable');
      this.loading = false;
    }
  }

  onBackPress(): boolean {
    this.navigateBack();
    return true;
  }

  private navigateBack(): void {
    try {
      if (this.controller.accessBackward()) {
        this.errorText = '';
        this.loading = true;
        this.controller.backward();
        return;
      }
    } catch (error) {
    }
    router.back();
  }

  private t(key: string): string {
    return I18n.t(this.language, key);
  }

  private headerStatusInset(): number {
    return Math.max(24, this.avoidStatusBarHeight - 18);
  }

  private headerOverlayHeight(): number {
    return this.headerStatusInset() + 50;
  }

  private contentTopInset(): number {
    return Math.max(52, this.headerOverlayHeight() - 18);
  }

  private handleMainFrameError(errorInfo: string): void {
    this.mainFrameLoadFailed = true;
    if (errorInfo.indexOf('ERR_CONNECTION_CLOSED') >= 0 && this.lastSuccessfulUrl.length > 0) {
      // Service restart/reload actions often close their HTTP request without a response.
      // Keep the last working management page and reload it after the service has settled.
      this.loading = true;
      this.errorText = '';
      const restoreUrl: string = this.lastSuccessfulUrl;
      setTimeout((): void => {
        try {
          this.controller.loadUrl(restoreUrl);
        } catch (error) {
          this.loading = false;
          this.errorText = errorInfo;
        }
      }, 1500);
      return;
    }
    this.loading = false;
    this.errorText = errorInfo;
  }

  private installScrollableTopInset(): void {
    const inset: number = this.contentTopInset();
    const script: string = "(function(){var id='tabssh-scroll-top-inset';var old=document.getElementById(id);" +
      "if(old)old.remove();var glassId='tabssh-web-glass';var oldGlass=document.getElementById(glassId);" +
      "if(oldGlass)oldGlass.remove();var spacer=document.createElement('div');spacer.id=id;" +
      "spacer.style.cssText='display:block;width:100%;height:" + inset.toString() +
      "px;min-height:" + inset.toString() + "px;pointer-events:none;flex:none;';" +
      "if(document.body){document.body.insertBefore(spacer,document.body.firstChild);}})();";
    try {
      this.controller.runJavaScript(script).catch(() => {});
    } catch (error) {
    }
  }

  @Builder
  HeaderOverlay() {
    Column() {
      Blank().height(this.headerStatusInset())
      Row() {
        Image($rawfile('ft_back.svg')).width(24).height(24).margin({ left: 4, right: 12 })
          .colorFilter(createIconColorFilter(AppTheme.textPrimary(this.themeMode))).onClick(() => this.navigateBack())
        Column({ space: 2 }) {
          Text(this.pageTitle.length > 0 ? this.pageTitle : this.t('monitor.webTitle'))
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor(AppTheme.textPrimary(this.themeMode))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.t('monitor.webDetected')).fontSize(11).fontColor(AppTheme.textSecond(this.themeMode))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.loading) {
          LoadingProgress().width(22).height(22).color(AppTheme.infoText(this.themeMode))
        }
      }.width('100%').height(50).padding({ left: 12, right: 16 })
    }
    .width('100%').height(this.headerOverlayHeight())
    .linearGradient({ angle: 180, colors: AppTheme.headerGradient(this.themeMode) })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.pageUrl.length > 0) {
        Stack() {
          Web({ src: this.pageUrl, controller: this.controller, renderMode: RenderMode.SYNC_RENDER })
            .width('100%').height('100%').javaScriptAccess(true).domStorageAccess(true)
            .mixedMode(MixedMode.All).cacheMode(CacheMode.Default)
            .darkMode(AppTheme.isDark(this.themeMode) ? WebDarkMode.On : WebDarkMode.Off)
            .forceDarkAccess(AppTheme.isDark(this.themeMode))
            .opacity(this.loading || this.errorText.length > 0 ? 0 : 1)
            .onPageBegin(() => {
              this.mainFrameLoadFailed = false;
              this.loading = true;
              this.errorText = '';
            })
            .onPageEnd((event) => {
              this.loading = false;
              if (!this.mainFrameLoadFailed && event !== undefined && event.url !== undefined &&
                (event.url.startsWith('http://') || event.url.startsWith('https://'))) {
                this.lastSuccessfulUrl = event.url;
                this.installScrollableTopInset();
              }
            })
            .onSslErrorEventReceive((event) => {
              if (event !== undefined && event.handler !== undefined) event.handler.handleConfirm();
            })
            .onErrorReceive((event) => {
              if (event !== undefined && event.request !== undefined && event.request.isMainFrame() &&
                event.error !== undefined) {
                this.handleMainFrameError(event.error.getErrorInfo());
              }
            })
          if (this.loading) {
            Stack({ alignContent: Alignment.Center }) {
              Column({ space: 12 }) {
                LoadingProgress().width(32).height(32).color(AppTheme.infoText(this.themeMode))
                Text(this.t('monitor.webDetected')).fontSize(13).fontColor(AppTheme.textSecond(this.themeMode))
              }
            }.width('100%').height('100%').backgroundColor(AppTheme.pageBg(this.themeMode))
          }
          if (this.errorText.length > 0) {
            Text(this.errorText).fontSize(14).fontColor(AppTheme.textSecond(this.themeMode))
              .width('100%').height('100%').textAlign(TextAlign.Center)
              .backgroundColor(AppTheme.pageBg(this.themeMode))
          }
        }.width('100%').height('100%').backgroundColor(AppTheme.pageBg(this.themeMode))
      }
      this.HeaderOverlay()
    }
    .width('100%').height('100%')
    .padding({ bottom: this.avoidNavigationBarHeight })
    .backgroundColor(AppTheme.pageBg(this.themeMode))
  }
}
