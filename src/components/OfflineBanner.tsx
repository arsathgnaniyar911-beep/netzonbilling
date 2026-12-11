import { WifiOff, RefreshCw } from 'lucide-react';
import { useOnlineStatus } from '../hooks/useOnlineStatus';

interface OfflineBannerProps {
  firestoreOffline?: boolean;
  onRetryConnection?: () => void;
}

export function OfflineBanner({
  firestoreOffline = false,
  onRetryConnection,
}: OfflineBannerProps) {
  const isOnline = useOnlineStatus();

  if (isOnline && !firestoreOffline) {
    return null;
  }

  return (
    <div
      role="alert"
      className="no-print mb-4 sm:mb-5 p-3.5 sm:p-4 bg-[#D99722]/12 border border-[#D99722]/40 rounded-xl flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs sm:text-sm text-[#172338]"
    >
      <div className="flex items-start gap-2.5 min-w-0">
        <WifiOff className="w-4 h-4 text-[#D99722] shrink-0 mt-0.5" />
        <div className="min-w-0">
          <p className="font-semibold text-[#0B1F3A]">
            {!isOnline
              ? 'No internet connection'
              : 'Live cloud sync unavailable'}
          </p>
          <p className="text-xs text-[#64748B] mt-0.5 leading-relaxed">
            {!isOnline
              ? 'You are currently offline. Live billing sync, creating or saving invoices, and authentication require an active internet connection. Any figures on screen may not reflect the latest cloud updates.'
              : 'Unable to reach Firebase Cloud Firestore right now. Check your internet connection before relying on or saving billing records.'}
          </p>
        </div>
      </div>

      {onRetryConnection && (
        <button
          type="button"
          onClick={onRetryConnection}
          className="min-h-[38px] inline-flex items-center justify-center gap-1.5 px-3 py-1.5 bg-white border border-[#DCE4EF] hover:bg-[#E8EFF8] text-[#0B1F3A] text-xs font-medium rounded-lg shrink-0 cursor-pointer"
        >
          <RefreshCw className="w-3.5 h-3.5" />
          <span>Retry</span>
        </button>
      )}
    </div>
  );
}
