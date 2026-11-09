import React from 'react';
import { useDataStore } from '../../data/store';
import { Users, UserCheck, Clock, CalendarCheck, DollarSign, TrendingUp, CheckCircle2, ArrowRight } from 'lucide-react';

interface OverviewViewProps {
  onNavigate: (tab: string) => void;
}

export const OverviewView: React.FC<OverviewViewProps> = ({ onNavigate }) => {
  const store = useDataStore();

  const totalCustomers = store.customers.length;
  const totalPartners = store.partners.length;
  const pendingApps = store.applications.filter(a => a.verificationStatus === 'pending_review').length;
  const approvedPartners = store.partners.filter(p => p.verificationStatus === 'approved' || p.isVerified).length;
  const totalBookings = store.bookings.length;
  const grossRevenue = store.bookings.reduce((sum, b) => sum + (b.amount || 0), 0);

  const pendingBookings = store.bookings.filter(b => b.status === 'pending').length;
  const assignedBookings = store.bookings.filter(b => b.status === 'assigned').length;
  const inProgressBookings = store.bookings.filter(b => b.status === 'in_progress').length;
  const completedBookings = store.bookings.filter(b => b.status === 'completed').length;
  const cancelledBookings = store.bookings.filter(b => b.status === 'cancelled').length;

  return (
    <div className="space-y-6">
      {/* Top Banner Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-slate-900 tracking-tight">Executive Dashboard Overview</h1>
          <p className="text-xs font-medium text-slate-500">Real-time operational metrics across Balrampur District</p>
        </div>

        <div className="flex items-center gap-2">
          <button
            onClick={() => onNavigate('verification')}
            className="px-4 py-2 bg-[#2563EB] hover:bg-blue-700 text-white font-bold text-xs rounded-xl shadow-md shadow-blue-600/20 transition-all flex items-center gap-2"
          >
            <span>Review Applications ({pendingApps})</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>

      {/* Top KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-4">
        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-blue-50 text-[#2563EB] flex items-center justify-center mb-3">
            <Users className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Customers</p>
          <p className="text-2xl font-black text-slate-900 mt-0.5">{totalCustomers}</p>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center mb-3">
            <UserCheck className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Partners</p>
          <p className="text-2xl font-black text-slate-900 mt-0.5">{totalPartners}</p>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center mb-3">
            <Clock className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Pending Apps</p>
          <p className="text-2xl font-black text-amber-600 mt-0.5">{pendingApps}</p>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center mb-3">
            <CheckCircle2 className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Approved Partners</p>
          <p className="text-2xl font-black text-emerald-600 mt-0.5">{approvedPartners}</p>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-purple-50 text-purple-600 flex items-center justify-center mb-3">
            <CalendarCheck className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Total Orders</p>
          <p className="text-2xl font-black text-slate-900 mt-0.5">{totalBookings}</p>
        </div>

        <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
          <div className="w-9 h-9 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center mb-3">
            <DollarSign className="w-5 h-5" />
          </div>
          <p className="text-[11px] font-extrabold text-slate-500 uppercase">Gross Revenue</p>
          <p className="text-2xl font-black text-slate-900 mt-0.5">₹{grossRevenue.toLocaleString()}</p>
        </div>
      </div>

      {/* Booking Summary Breakdown */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
        <h2 className="font-extrabold text-slate-900 text-sm uppercase tracking-wider">Booking Status Breakdown</h2>
        <div className="grid grid-cols-2 sm:grid-cols-5 gap-3 text-center">
          <div className="p-3.5 rounded-xl bg-amber-50 border border-amber-200/60">
            <span className="text-[10px] font-extrabold text-amber-700 uppercase block">Pending</span>
            <span className="text-xl font-black text-amber-700 mt-1 block">{pendingBookings}</span>
          </div>

          <div className="p-3.5 rounded-xl bg-blue-50 border border-blue-200/60">
            <span className="text-[10px] font-extrabold text-blue-700 uppercase block">Assigned</span>
            <span className="text-xl font-black text-blue-700 mt-1 block">{assignedBookings}</span>
          </div>

          <div className="p-3.5 rounded-xl bg-indigo-50 border border-indigo-200/60">
            <span className="text-[10px] font-extrabold text-indigo-700 uppercase block">In Progress</span>
            <span className="text-xl font-black text-indigo-700 mt-1 block">{inProgressBookings}</span>
          </div>

          <div className="p-3.5 rounded-xl bg-emerald-50 border border-emerald-200/60">
            <span className="text-[10px] font-extrabold text-emerald-700 uppercase block">Completed</span>
            <span className="text-xl font-black text-emerald-700 mt-1 block">{completedBookings}</span>
          </div>

          <div className="p-3.5 rounded-xl bg-rose-50 border border-rose-200/60">
            <span className="text-[10px] font-extrabold text-rose-700 uppercase block">Cancelled</span>
            <span className="text-xl font-black text-rose-700 mt-1 block">{cancelledBookings}</span>
          </div>
        </div>
      </div>

      {/* Recent Activity Section */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Recent Bookings */}
        <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="font-extrabold text-slate-900 text-sm">Recent Booking Activity</h3>
            <button onClick={() => onNavigate('bookings')} className="text-xs font-bold text-blue-600 hover:underline">
              View All
            </button>
          </div>

          <div className="space-y-3">
            {store.bookings.slice(0, 4).map(b => (
              <div key={b.id} className="p-3.5 rounded-xl bg-slate-50 border border-slate-200/60 flex items-center justify-between text-xs">
                <div>
                  <p className="font-bold text-slate-900">{b.serviceTitle}</p>
                  <p className="text-slate-500 font-medium">{b.customerName} • {b.district}</p>
                </div>
                <div className="text-right">
                  <p className="font-black text-slate-900">₹{b.amount}</p>
                  <span className="text-[10px] font-extrabold capitalize text-blue-600">{b.status}</span>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Pending Partner Onboarding Applications */}
        <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="font-extrabold text-slate-900 text-sm">Pending Verification Requests</h3>
            <button onClick={() => onNavigate('verification')} className="text-xs font-bold text-blue-600 hover:underline">
              View All
            </button>
          </div>

          <div className="space-y-3">
            {store.applications.slice(0, 3).map(a => (
              <div key={a.id} className="p-3.5 rounded-xl bg-slate-50 border border-slate-200/60 flex items-center justify-between text-xs">
                <div>
                  <p className="font-bold text-slate-900">{a.fullName}</p>
                  <p className="text-slate-500 font-medium">{a.category} • {a.phone}</p>
                </div>
                <button
                  onClick={() => onNavigate('verification')}
                  className="px-3 py-1.5 bg-amber-500 hover:bg-amber-600 text-white font-bold rounded-lg text-[11px]"
                >
                  Review Application
                </button>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};
