import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { MapPin, RefreshCw, AlertTriangle, ShieldCheck, CheckCircle2 } from 'lucide-react';

export const HeatmapView: React.FC = () => {
  const store = useDataStore();
  const [resetting, setResetting] = useState(false);
  const [showModal, setShowModal] = useState(false);

  const handleConfirmReset = () => {
    setResetting(true);
    setTimeout(() => {
      LocalStore.resetAnalytics();
      setResetting(false);
      setShowModal(false);
      alert('Analytics event logs reset successfully.');
    }, 800);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-slate-900 tracking-tight">Locality Spatial Demand & Heatmaps</h1>
          <p className="text-xs font-medium text-slate-500">Spatial locality demand distribution and screen interaction heatmaps</p>
        </div>

        <button
          onClick={() => setShowModal(true)}
          className="px-4 py-2 bg-slate-900 hover:bg-slate-800 text-white font-bold text-xs rounded-xl flex items-center gap-2 shadow-md transition-all"
        >
          <RefreshCw className="w-3.5 h-3.5" />
          <span>Reset Analytics Logs</span>
        </button>
      </div>

      {/* Locality Demand Density */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
        <h3 className="font-extrabold text-slate-900 text-sm">Balrampur District Locality Demand Breakdown</h3>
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
              <span className="text-slate-900">Tulsipur & Surrounding Localities</span>
              <span className="text-blue-600">12% Demand Density</span>
            </div>
            <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
              <div className="h-full bg-blue-600 rounded-full" style={{ width: '12%' }}></div>
            </div>
          </div>
        </div>
      </div>

      {store.lastResetAt && (
        <div className="bg-emerald-50 border border-emerald-200 p-4 rounded-2xl text-xs font-semibold text-emerald-800 flex items-center gap-2">
          <CheckCircle2 className="w-4 h-4 text-emerald-600" />
          <span>Last analytics reset timestamp: {store.lastResetAt}</span>
        </div>
      )}

      {/* Admin Reset Modal */}
      {showModal && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl border border-slate-100">
            <div className="flex items-center gap-3 text-amber-600">
              <AlertTriangle className="w-6 h-6 shrink-0" />
              <h3 className="text-lg font-black text-slate-900">Reset Analytics Event Logs</h3>
            </div>

            <p className="text-xs text-slate-600 font-medium leading-relaxed">
              This action will reset temporary analytics event logs and screen tap heatmaps. Core database records (customers, partners, bookings, payments) will <strong className="text-slate-900">never</strong> be affected.
            </p>

            <div className="flex items-center justify-end gap-3 pt-2">
              <button onClick={() => setShowModal(false)} className="px-4 py-2 text-xs font-bold text-slate-600 hover:bg-slate-100 rounded-xl">
                Cancel
              </button>
              <button
                onClick={handleConfirmReset}
                disabled={resetting}
                className="px-5 py-2 text-xs font-bold bg-slate-900 hover:bg-slate-800 text-white rounded-xl shadow-md"
              >
                {resetting ? 'Resetting Logs...' : 'Confirm Reset Analytics'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
