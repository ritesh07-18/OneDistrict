import React, { useState } from 'react';
import { useDataStore } from '../../data/store';
import { BarChart3, TrendingUp, Calendar, Download, ArrowUpRight } from 'lucide-react';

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
    link.setAttribute("download", `OneDistrict_Analytics_${dateFilter}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-slate-900 tracking-tight">District Operations Analytics</h1>
          <p className="text-xs font-medium text-slate-500">Booking conversion rates, category demand trends, and performance reports</p>
        </div>

        <div className="flex items-center gap-3">
          <select
            value={dateFilter}
            onChange={(e) => setDateFilter(e.target.value)}
            className="px-3.5 py-2 rounded-xl border border-slate-200 text-xs font-bold text-slate-700 bg-white"
          >
            <option value="today">Today</option>
            <option value="7d">Last 7 Days</option>
            <option value="30d">Last 30 Days</option>
            <option value="90d">Last 90 Days</option>
          </select>

          <button
            onClick={exportCSV}
            className="px-4 py-2 bg-[#2563EB] hover:bg-blue-700 text-white font-bold text-xs rounded-xl shadow-md flex items-center gap-2"
          >
            <Download className="w-4 h-4" />
            <span>Export CSV</span>
          </button>
        </div>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-slate-500 uppercase">Monthly Conversion Rate</span>
          <p className="text-2xl font-black text-emerald-600 mt-1">68.4%</p>
          <span className="text-[11px] font-semibold text-emerald-600 flex items-center gap-1 mt-1">
            <ArrowUpRight className="w-3.5 h-3.5" />
            +4.2% from last month
          </span>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-slate-500 uppercase">Top Category</span>
          <p className="text-2xl font-black text-slate-900 mt-1">Electrician Services</p>
          <span className="text-[11px] font-semibold text-slate-500 mt-1 block">
            42% of total booking volume
          </span>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-slate-500 uppercase">Avg Response Speed</span>
          <p className="text-2xl font-black text-blue-600 mt-1">12 Mins</p>
          <span className="text-[11px] font-semibold text-blue-600 mt-1 block">
            Partner acceptance speed
          </span>
        </div>
      </div>

      {/* Category Performance Breakdown */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
        <h3 className="font-extrabold text-slate-900 text-sm">Category Performance Volume</h3>
        <div className="space-y-3">
          {store.categories.slice(0, 5).map((cat, idx) => (
            <div key={cat.id}>
              <div className="flex justify-between text-xs font-bold mb-1">
                <span className="text-slate-900">{cat.name}</span>
                <span className="text-blue-600">{78 - idx * 12}% Demand Index</span>
              </div>
              <div className="w-full h-2.5 bg-slate-100 rounded-full overflow-hidden">
                <div className="h-full bg-blue-600 rounded-full" style={{ width: `${78 - idx * 12}%` }}></div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};
