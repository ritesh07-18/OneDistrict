import React from 'react';
import { BarChart3, TrendingUp, Users, Calendar, ArrowUpRight } from 'lucide-react';

export const AnalyticsSection: React.FC = () => {
  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-black text-slate-900">District Service Analytics</h2>
        <p className="text-xs font-medium text-slate-500">Booking trends, conversion funnels, and category performance reports</p>
      </div>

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
          <p className="text-2xl font-black text-slate-900 mt-1">Electrician</p>
          <span className="text-[11px] font-semibold text-slate-500 mt-1 block">
            42% of total booking volume
          </span>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-slate-500 uppercase">Avg Response Time</span>
          <p className="text-2xl font-black text-blue-600 mt-1">12 Mins</p>
          <span className="text-[11px] font-semibold text-blue-600 mt-1 block">
            Partner acceptance speed
          </span>
        </div>
      </div>

      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
        <h3 className="font-extrabold text-slate-900 text-sm">Key Service Demand Insights</h3>
        <p className="text-xs text-slate-600 leading-relaxed">
          Analytics show highest service requests originating from Civil Lines, Hospital Colony, and Station Road areas in Balrampur. Peak booking hours are 9:00 AM – 11:30 AM and 4:00 PM – 6:30 PM.
        </p>
      </div>
    </div>
  );
};
