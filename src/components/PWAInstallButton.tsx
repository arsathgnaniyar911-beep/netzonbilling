import { useState } from 'react';
import { Download, Smartphone, X } from 'lucide-react';
import { usePWAInstall } from '../hooks/usePWAInstall';

interface PWAInstallButtonProps {
  variant?: 'header' | 'auth' | 'settings';
}

export function PWAInstallButton({ variant = 'header' }: PWAInstallButtonProps) {
  const {
    isInstallable,
    isInstalled,
    isNativeApp,
    isIOS,
    isAndroidBrowser,
    install,
  } = usePWAInstall();
  const [showGuide, setShowGuide] = useState(false);

  // Never show browser install button inside an already-installed PWA or Android APK
  if (isInstalled || isNativeApp) {
    if (variant === 'settings') {
      return (
        <div className="inline-flex items-center gap-2 px-3 py-2 rounded-lg bg-[#16805D]/10 border border-[#16805D]/25 text-xs font-medium text-[#16805D]">
          <Smartphone className="w-4 h-4 shrink-0" />
          <span>
            {isNativeApp
              ? 'Running inside Netzone Business Manager Android App'
              : 'Installed as Standalone App'}
          </span>
        </div>
      );
    }
    return null;
  }

  const handleAction = async () => {
    if (isInstallable) {
      await install();
      return;
    }
    setShowGuide(true);
  };

  // In header and auth screen, only display when Chromium install prompt is ready or on iOS/Android
  if (variant !== 'settings' && !isInstallable && !isIOS && !isAndroidBrowser) {
    return null;
  }

  const buttonClass =
    variant === 'auth'
      ? 'w-full min-h-[42px] flex items-center justify-center gap-2 px-4 py-2.5 bg-[#E8EFF8] hover:bg-[#DCE4EF] text-[#0B1F3A] border border-[#DCE4EF] text-sm font-medium rounded-lg transition-colors cursor-pointer'
      : variant === 'settings'
      ? 'min-h-[44px] inline-flex items-center justify-center gap-2 px-4 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] text-white text-sm font-medium rounded-lg transition-colors cursor-pointer'
      : 'min-h-[40px] inline-flex items-center justify-center gap-1.5 px-2.5 sm:px-3 py-2 bg-[#E8EFF8] hover:bg-[#DCE4EF] text-[#0B1F3A] border border-[#DCE4EF] text-xs font-medium rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer';

  const label = isInstallable
    ? variant === 'header'
      ? 'Install App'
      : 'Install Netzone App'
    : isIOS
    ? 'Install on iOS'
    : 'Install App';

  return (
    <>
      <button
        type="button"
        onClick={handleAction}
        className={buttonClass}
        title="Install Netzone Business Manager on your device"
      >
        <Download className="w-4 h-4 shrink-0" />
        <span>{label}</span>
      </button>

      {showGuide && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="Install Netzone Business Manager"
          className="fixed inset-0 z-50 flex items-center justify-center bg-[#071629]/60 p-3 sm:p-4"
          onClick={() => setShowGuide(false)}
        >
          <div
            className="w-full max-w-sm bg-white border border-[#DCE4EF] rounded-xl p-5 sm:p-6 shadow-xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-start justify-between gap-3">
              <div className="flex items-center gap-2.5">
                <div className="w-9 h-9 rounded-lg bg-[#0B1F3A] text-white flex items-center justify-center shrink-0">
                  <Smartphone className="w-4 h-4" />
                </div>
                <div>
                  <h3 className="text-base font-semibold text-[#0B1F3A]">
                    Install Netzone Manager
                  </h3>
                  <p className="text-xs text-[#64748B]">Add to your home screen</p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setShowGuide(false)}
                aria-label="Close"
                className="min-h-[36px] min-w-[36px] inline-flex items-center justify-center rounded-md text-[#64748B] hover:text-[#0B1F3A] hover:bg-[#E8EFF8] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {isIOS ? (
              <ol className="mt-4 space-y-2 text-sm text-[#172338] list-decimal list-inside">
                <li>
                  Tap the <strong>Share</strong> button in Safari&apos;s toolbar.
                </li>
                <li>
                  Scroll down and select <strong>Add to Home Screen</strong>.
                </li>
                <li>
                  Tap <strong>Add</strong> to launch Netzone as a standalone app.
                </li>
              </ol>
            ) : (
              <ol className="mt-4 space-y-2 text-sm text-[#172338] list-decimal list-inside">
                <li>
                  Open the browser menu (<strong>⋮</strong> in Chrome or Edge).
                </li>
                <li>
                  Tap <strong>Install app</strong> or <strong>Add to Home screen</strong>.
                </li>
                <li>
                  Confirm <strong>Install</strong> to add Netzone Manager to your phone.
                </li>
              </ol>
            )}

            <button
              type="button"
              onClick={() => setShowGuide(false)}
              className="mt-5 w-full min-h-[42px] rounded-lg bg-[#0B1F3A] hover:bg-[#163A63] text-white text-sm font-medium transition-colors cursor-pointer"
            >
              Got it
            </button>
          </div>
        </div>
      )}
    </>
  );
}
