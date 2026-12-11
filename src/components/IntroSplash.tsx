import { useEffect, useState } from 'react';
import { DEFAULT_BRAND_LOGO_PATH } from '../utils/logo';

interface IntroSplashProps {
  ready: boolean;
  logoSrc?: string;
  onFinished: () => void;
}

const MIN_VISIBLE_MS = 1550;
const FADE_OUT_MS = 280;

export function IntroSplash({ ready, logoSrc, onFinished }: IntroSplashProps) {
  const [minElapsed, setMinElapsed] = useState(false);
  const [exiting, setExiting] = useState(false);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setMinElapsed(true);
    }, MIN_VISIBLE_MS);
    return () => window.clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (!minElapsed || !ready || exiting) return;
    setExiting(true);
    const doneTimer = window.setTimeout(() => {
      onFinished();
    }, FADE_OUT_MS);
    return () => window.clearTimeout(doneTimer);
  }, [minElapsed, ready, exiting, onFinished]);

  const activeLogoSrc = logoSrc?.trim() || DEFAULT_BRAND_LOGO_PATH;
  const usesRawDefaultDarkLogo = !logoSrc?.trim();

  return (
    <div
      role="status"
      aria-live="polite"
      aria-label="Netzone Business Manager"
      className={`no-print nz-splash-container fixed inset-0 z-[100] flex flex-col items-center justify-center px-6 bg-gradient-to-b from-[#0B1F3A] via-[#0B1F3A] to-[#071629] text-white select-none transition-opacity duration-[280ms] ease-out ${
        exiting ? 'opacity-0 pointer-events-none' : 'opacity-100'
      }`}
    >
      <div className="flex flex-col items-center text-center max-w-sm">
        <div className="nz-splash-logo flex items-center justify-center mb-6">
          <img
            src={activeLogoSrc}
            alt="Netzone Logo"
            className={`h-20 sm:h-24 w-auto max-w-[220px] object-contain ${
              usesRawDefaultDarkLogo ? 'brightness-0 invert' : ''
            }`}
          />
        </div>

        <div className="nz-splash-text space-y-1.5">
          <h1 className="text-xl sm:text-2xl font-semibold tracking-tight text-white">
            Netzone Business Manager
          </h1>
          <p className="text-xs sm:text-sm font-normal tracking-wide text-[#B8CAE0]">
            Billing &amp; Invoice Management
          </p>
        </div>
      </div>
    </div>
  );
}
