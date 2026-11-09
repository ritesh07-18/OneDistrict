import React, { useState } from 'react';
import { MapPin, RefreshCw, AlertTriangle, ShieldCheck } from 'lucide-react';

export const HeatmapSection: React.FC = () => {
  const [resetting, setResetting] = useState(false);
  const [log, setLog] = useState<string[]>([]);

  const handleResetAnalytics = () => {
    const confirm = window.confirm(
      'Are you sure you want to reset analytics event logs? This will ONLY clear temporary event heatmaps and will NEVER delete customers, partners, bookings, or payment records.'
    );

    if (!confirm) return;

    setResetting(true);
    setTimeout(() => {
      setResetting(false);
      const timestamp = new Date().toLocaleString();
      setLog(prev => [`[${timestamp}] Admin reset analytics event heatmaps safely. (0 customers, 0 partners, 0 bookings affected).`, ...prev]);
      alert('Analytics event logs reset successfully.');
    }, 1000);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h2 className="text-xl font-black text-slate-900">District Demand Heatmaps</h2>
          <p className="text-xs font-medium text-slate-500">Spatial locality demand distribution and interaction intensity</p>
        </div>

        <button
          onClick={handleResetAnalytics}
          disabled={resetting}
          className="px-4 py-2 bg-slate-900 hover:bg-slate-800 text-white font-bold text-xs rounded-xl flex items-center gap-2 shadow-md transition-all"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${resetting ? 'animate-spin' : ''}`} />
          <span>Reset Analytics Logs</span>
        </button>
      </div>

      {/* Demand Heatmap Breakdown */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
        <h3 className="font-extrabold text-slate-900 text-sm">Locality Service Demand Density</h3>
        <div className="space-y-3">
          <div>
            <div className="flex justify-between text-xs font-bold mb-1">
              <span className="text-slate-900">Civil Lines & Sadar Bazaar</span>
              <span className="text-blue-600">42% Demand Density</span>
            </div>
            <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
              <div className="h-full bg-blue-600 rounded-full" style={{ width: '42%' }}></div>
            </div>
          </div>

          <div>
            <div className="flex justify-between text-xs font-bold mb-1">
              <span className="text-slate-900">Station Road & Main Market</span>
              <span className="text-blue-600">28% Demand Density</span>
            </div>
            <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
              <div className="h-full bg-blue-600 rounded-full" style={{ width: '28%' }}></div>
            </div>
          </div>

          <div>
            <div className="flex justify-between text-xs font-bold mb-1">
              <span className="text-slate-900">Hospital Colony & Block A</span>
              <span className="text-blue-600">18% Demand Density</span>
            </div>
            <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
              <div className="h-full bg-blue-600 rounded-full" style={{ width: '18%' }}></div>
            </div>
          </div>

          <div>
            <div className="flex justify-between text-xs font-bold mb-1">
              <span className="text-slate-900">Outskirts & Tulsipur Road</span>
              <span className="text-blue-600">12% Demand Density</span>
            </div>
            <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
              <div className="h-full bg-blue-600 rounded-full" style={{ width: '12%' }}></div>
            </div>
          </div>
        </div>
      </div>

      {/* Admin Audit Log */}
      {log.length > 0 && (
        <div className="bg-slate-900 text-slate-200 p-4 rounded-2xl font-mono text-xs space-y-2">
          <p className="font-bold text-amber-400">Admin Audit Action Log:</p>
          {log.map((entry, index) => (
            <p key={index}>{entry}</p>
          ))}
        </div>
      )}
    </div>
  );
};
