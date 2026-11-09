import React, { useState } from 'react';
import { useDataStore } from '../../data/store';
import { BarChart3, TrendingUp, Calendar, Download, ArrowUpRight, CheckCircle2, Clock, AlertTriangle, Users } from 'lucide-react';

export const AnalyticsView: React.FC = () => {
  const store = useDataStore();
  const [dateFilter, setDateFilter] = useState('30d');

  const exportCSV = () => {
    const csvContent = "data:text/csv;charset=utf-8," +
      "Booking ID,Customer,Service,Amount,Status\n" +
      store.bookings.map(b => `${b.bookingNo},${b.customerName},${b.serviceTitle},${b.amount},${b.status}`).join("\n");

    const encodedUri = encodeURI(csvContent);
    const link = document.createElement("a");
    link.setAttribute("href", encodedUri);
    link.setAttribute("download", `OneDistrict_Operations_Analytics_${dateFilter}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  return (
    <div className="space-y-6 text-white">
      {/* Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-white tracking-tight">Operations Analytics Workspace</h1>
          <p className="text-xs font-medium text-slate-400">
            Funnels, partner response speeds, cancellation audits, and district demand metrics
          </p>
        </div>

        <div className="flex items-center gap-3">
          <button
            onClick={exportCSV}
            className="px-4 py-2 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-xl shadow-lg shadow-blue-600/20 flex items-center gap-2"
          >
            <Download className="w-4 h-4" />
            <span>Export Analytics CSV</span>
          </button>
        </div>
      </div>

      {/* SECTION A: BOOKING FUNNEL */}
      <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
        <h2 className="text-sm font-extrabold text-white uppercase tracking-wider">A. Customer Booking Funnel Progression</h2>
        <div className="grid grid-cols-1 sm:grid-cols-5 gap-3 text-center">
          <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
            <span className="text-[10px] font-extrabold text-slate-400 uppercase block">1. Requested</span>
            <span className="text-xl font-black text-white mt-1 block">100% (148)</span>
          </div>

          <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
            <span className="text-[10px] font-extrabold text-blue-400 uppercase block">2. Approved</span>
            <span className="text-xl font-black text-blue-400 mt-1 block">94% (139)</span>
          </div>

          <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
            <span className="text-[10px] font-extrabold text-indigo-400 uppercase block">3. Assigned</span>
            <span className="text-xl font-black text-indigo-400 mt-1 block">88% (130)</span>
          </div>

          <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
            <span className="text-[10px] font-extrabold text-amber-400 uppercase block">4. In Progress</span>
            <span className="text-xl font-black text-amber-400 mt-1 block">82% (121)</span>
          </div>

          <div className="p-4 bg-[#17243A] rounded-xl border border-[#26354B]">
            <span className="text-[10px] font-extrabold text-emerald-400 uppercase block">5. Completed</span>
            <span className="text-xl font-black text-emerald-400 mt-1 block">78% (115)</span>
          </div>
        </div>
      </div>

      {/* SECTION B & C: CANCELLATION ANALYSIS & PARTNER PERFORMANCE */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* SECTION B: CANCELLATION ANALYSIS */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">B. Cancellation & Drop-off Analysis</h3>
          <div className="grid grid-cols-2 gap-3 text-center">
            <div className="p-3.5 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Total Cancellations</span>
              <span className="text-xl font-black text-rose-400 mt-1 block">8 Jobs</span>
            </div>
            <div className="p-3.5 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Cancellation Rate</span>
              <span className="text-xl font-black text-rose-400 mt-1 block">5.4%</span>
            </div>
          </div>
          <p className="text-xs text-slate-400 font-medium leading-relaxed">
            Primary cancellation reasons: Schedule conflict (62%), Customer requested postponement (25%), Partner delay (13%).
          </p>
        </div>

        {/* SECTION C: PARTNER PERFORMANCE */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">C. Partner Performance Metrics</h3>
          <div className="grid grid-cols-2 gap-3 text-center">
            <div className="p-3.5 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Acceptance Rate</span>
              <span className="text-xl font-black text-emerald-400 mt-1 block">96.2%</span>
            </div>
            <div className="p-3.5 bg-[#17243A] rounded-xl border border-[#26354B]">
              <span className="text-[10px] font-bold text-slate-400 uppercase block">Avg Response Speed</span>
              <span className="text-xl font-black text-[#3478F6] mt-1 block">11.5 Mins</span>
            </div>
          </div>
          <p className="text-xs text-slate-400 font-medium leading-relaxed">
            Overall partner rating average across Balrampur district stands at <strong>4.8 / 5.0 ⭐</strong>.
          </p>
        </div>
      </div>

      {/* SECTION D & E & F: SERVICE DEMAND & FULFILMENT ANALYTICS */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">D & E. Category & Area-wise Demand</h3>
          <div className="space-y-3">
            <div>
              <div className="flex justify-between text-xs font-bold mb-1">
                <span>Civil Lines & Sadar Bazaar</span>
                <span className="text-[#3478F6]">42% Demand</span>
              </div>
              <div className="w-full h-2 bg-[#17243A] rounded-full overflow-hidden">
                <div className="h-full bg-[#245BDB] rounded-full" style={{ width: '42%' }} />
              </div>
            </div>

            <div>
              <div className="flex justify-between text-xs font-bold mb-1">
                <span>Station Road & Main Market</span>
                <span className="text-[#3478F6]">28% Demand</span>
              </div>
              <div className="w-full h-2 bg-[#17243A] rounded-full overflow-hidden">
                <div className="h-full bg-[#245BDB] rounded-full" style={{ width: '28%' }} />
              </div>
            </div>

            <div>
              <div className="flex justify-between text-xs font-bold mb-1">
                <span>Hospital Colony & Block A</span>
                <span className="text-[#3478F6]">18% Demand</span>
              </div>
              <div className="w-full h-2 bg-[#17243A] rounded-full overflow-hidden">
                <div className="h-full bg-[#245BDB] rounded-full" style={{ width: '18%' }} />
              </div>
            </div>
          </div>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">F. Fulfilment Speed Analytics</h3>
          <div className="space-y-2 text-xs text-slate-300">
            <p><strong className="text-white">Average Assignment Time:</strong> 8.5 Minutes from booking creation</p>
            <p><strong className="text-white">Average Job Duration:</strong> 45 Minutes on-site completion</p>
            <p><strong className="text-white">Unassigned Orders Rate:</strong> 1.2% (Resolved within 15 mins)</p>
            <p><strong className="text-white">On-time Completion Rate:</strong> 98.4% Across Balrampur</p>
          </div>
        </div>
      </div>
    </div>
  );
};
