import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { MapPin, RefreshCw, AlertTriangle, ShieldCheck, CheckCircle2, MousePointer, Layers } from 'lucide-react';

export const HeatmapView: React.FC = () => {
  const store = useDataStore();
  const [activeTab, setActiveTab] = useState<'geo' | 'app'>('geo');
  const [confirmResetOpen, setConfirmResetOpen] = useState(false);

  const handleConfirmReset = () => {
    LocalStore.resetAnalytics();
    setConfirmResetOpen(false);
    alert('Analytics event logs reset successfully.');
  };

  return (
    <div className="space-y-6 text-white">
      {/* Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-white tracking-tight">Locality Demand & App Interaction Heatmaps</h1>
          <p className="text-xs font-medium text-slate-400">
            Spatial demand density across Balrampur and mobile app interaction heatmaps
          </p>
        </div>

        <button
          onClick={() => setConfirmResetOpen(true)}
          className="px-4 py-2 bg-rose-600 hover:bg-rose-700 text-white font-bold text-xs rounded-xl flex items-center gap-2 shadow-lg shadow-rose-600/20"
        >
          <RefreshCw className="w-3.5 h-3.5" />
          <span>Reset Analytics Logs</span>
        </button>
      </div>

      {/* Two Separate Tabs */}
      <div className="bg-[#111C30] p-2 rounded-2xl border border-[#26354B] flex gap-2 text-xs font-bold">
        <button
          onClick={() => setActiveTab('geo')}
          className={`flex-1 py-2.5 rounded-xl transition-all flex items-center justify-center gap-2 ${
            activeTab === 'geo' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          <MapPin className="w-4 h-4" />
          <span>Tab 1: Geographic Demand Heatmap (Balrampur)</span>
        </button>
        <button
          onClick={() => setActiveTab('app')}
          className={`flex-1 py-2.5 rounded-xl transition-all flex items-center justify-center gap-2 ${
            activeTab === 'app' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          <MousePointer className="w-4 h-4" />
          <span>Tab 2: App Interaction Heatmap</span>
        </button>
      </div>

      {/* TAB 1: GEOGRAPHIC DEMAND HEATMAP */}
      {activeTab === 'geo' ? (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
          <div className="lg:col-span-7 bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
            <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">Balrampur Spatial Demand Intensity</h3>

            {/* Dark Styled District Map Graphic */}
            <div className="relative w-full h-80 bg-[#080E1B] rounded-2xl border border-[#26354B] p-6 flex flex-col justify-between overflow-hidden">
              <div className="flex items-center justify-between text-xs">
                <span className="font-extrabold text-slate-400 uppercase">Balrampur District Map</span>
                <span className="px-2.5 py-1 rounded bg-blue-500/20 text-[#3478F6] font-bold text-[10px] uppercase">Interactive Map View</span>
              </div>

              {/* Locality Heat Dots */}
              <div className="absolute top-16 left-20 bg-rose-500/30 border border-rose-500 text-rose-400 p-2.5 rounded-xl text-[10px] font-black animate-pulse">
                📍 Civil Lines (High Density 42%)
              </div>

              <div className="absolute top-36 right-24 bg-amber-500/30 border border-amber-500 text-amber-400 p-2.5 rounded-xl text-[10px] font-black">
                📍 Station Road (Medium Density 28%)
              </div>

              <div className="absolute bottom-16 left-32 bg-blue-500/30 border border-blue-500 text-blue-400 p-2.5 rounded-xl text-[10px] font-black">
                📍 Tulsipur Road (18%)
              </div>

              <div className="text-[10px] text-slate-500 font-semibold text-right">
                High Activity: Red/Amber | Low Activity: Blue
              </div>
            </div>
          </div>

          <div className="lg:col-span-5 bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
            <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">Demand Distribution by Locality</h3>
            <div className="space-y-3">
              <div>
                <div className="flex justify-between text-xs font-bold mb-1">
                  <span>Civil Lines & Sadar Bazaar</span>
                  <span className="text-[#3478F6]">42% Demand</span>
                </div>
                <div className="w-full h-2.5 bg-[#17243A] rounded-full overflow-hidden">
                  <div className="h-full bg-rose-500 rounded-full" style={{ width: '42%' }} />
                </div>
              </div>

              <div>
                <div className="flex justify-between text-xs font-bold mb-1">
                  <span>Station Road & Main Market</span>
                  <span className="text-[#3478F6]">28% Demand</span>
                </div>
                <div className="w-full h-2.5 bg-[#17243A] rounded-full overflow-hidden">
                  <div className="h-full bg-amber-500 rounded-full" style={{ width: '28%' }} />
                </div>
              </div>

              <div>
                <div className="flex justify-between text-xs font-bold mb-1">
                  <span>Hospital Colony & Block A</span>
                  <span className="text-[#3478F6]">18% Demand</span>
                </div>
                <div className="w-full h-2.5 bg-[#17243A] rounded-full overflow-hidden">
                  <div className="h-full bg-blue-500 rounded-full" style={{ width: '18%' }} />
                </div>
              </div>
            </div>
          </div>
        </div>
      ) : (
        /* TAB 2: APP INTERACTION HEATMAP */
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-6">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">Mobile App Screen Interactions & Button Clicks</h3>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Most Clicked Button</span>
              <span className="text-lg font-black text-emerald-400 mt-1 block">"Download App" / "Confirm Booking"</span>
              <span className="text-[10px] text-slate-500 font-semibold block mt-1">142 Clicks Today</span>
            </div>

            <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Most Visited Screen</span>
              <span className="text-lg font-black text-[#3478F6] mt-1 block">Home Dashboard & Electrician</span>
              <span className="text-[10px] text-slate-500 font-semibold block mt-1">420 Screen Visits</span>
            </div>

            <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Feature Interaction</span>
              <span className="text-lg font-black text-purple-400 mt-1 block">Rate Card Check & Category Search</span>
              <span className="text-[10px] text-slate-500 font-semibold block mt-1">High User Engagement</span>
            </div>
          </div>
        </div>
      )}

      {/* Confirmation Dialog for Reset */}
      <ConfirmationDialog
        isOpen={confirmResetOpen}
        title="Reset Analytics Event Logs"
        message="Are you sure you want to reset temporary event logs? This clears mock interaction heatmaps only and will NEVER affect customer accounts, partners, bookings, or payment records."
        confirmLabel="Confirm Reset Events"
        isDangerous={true}
        onConfirm={handleConfirmReset}
        onCancel={() => setConfirmResetOpen(false)}
      />
    </div>
  );
};
