import React from 'react';
import { useDataStore } from '../../data/store';
import { Users, UserCheck, CalendarCheck, DollarSign, Clock, CheckCircle2, ArrowRight, ShieldAlert, Sparkles, Activity } from 'lucide-react';

interface OverviewViewProps {
  onNavigate: (tab: string) => void;
}

export const OverviewView: React.FC<OverviewViewProps> = ({ onNavigate }) => {
  const store = useDataStore();

  const totalCustomers = store.customers.length;
  const totalPartners = store.partners.length;
  const totalBookings = store.bookings.length;
  const totalRevenue = store.bookings.reduce((sum, b) => sum + (b.amount || 0), 0);

  const pendingQueue = store.bookings.filter(b => b.status === 'pending');
  const pendingApps = store.applications.filter(a => a.verificationStatus === 'pending_review');

  const todayBookings = store.bookings.filter(b => b.scheduledDate === '2026-11-09');
  const todayCounts = {
    new: todayBookings.filter(b => b.status === 'new' || b.status === 'pending').length,
    assigned: todayBookings.filter(b => b.status === 'assigned').length,
    inProgress: todayBookings.filter(b => b.status === 'in_progress').length,
    completed: todayBookings.filter(b => b.status === 'completed').length,
    cancelled: todayBookings.filter(b => b.status === 'cancelled').length,
  };

  const role = store.currentRole;

  return (
    <div className="space-y-6">
      {/* 4 Simple KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl flex items-center justify-between shadow-lg">
          <div>
            <p className="text-xs font-extrabold text-slate-400 uppercase tracking-wider">Total Customers</p>
            <p className="text-2xl font-black text-white mt-1">{totalCustomers}</p>
          </div>
          <div className="w-12 h-12 rounded-xl bg-blue-500/10 border border-blue-500/20 text-[#3478F6] flex items-center justify-center">
            <Users className="w-6 h-6" />
          </div>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl flex items-center justify-between shadow-lg">
          <div>
            <p className="text-xs font-extrabold text-slate-400 uppercase tracking-wider">Total Partners</p>
            <p className="text-2xl font-black text-white mt-1">{totalPartners}</p>
          </div>
          <div className="w-12 h-12 rounded-xl bg-emerald-500/10 border border-emerald-500/20 text-emerald-400 flex items-center justify-center">
            <UserCheck className="w-6 h-6" />
          </div>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl flex items-center justify-between shadow-lg">
          <div>
            <p className="text-xs font-extrabold text-slate-400 uppercase tracking-wider">Total Bookings</p>
            <p className="text-2xl font-black text-white mt-1">{totalBookings}</p>
          </div>
          <div className="w-12 h-12 rounded-xl bg-purple-500/10 border border-purple-500/20 text-purple-400 flex items-center justify-center">
            <CalendarCheck className="w-6 h-6" />
          </div>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl flex items-center justify-between shadow-lg">
          <div>
            <p className="text-xs font-extrabold text-slate-400 uppercase tracking-wider">Total Revenue</p>
            <p className="text-2xl font-black text-white mt-1">₹{totalRevenue.toLocaleString()}</p>
          </div>
          <div className="w-12 h-12 rounded-xl bg-amber-500/10 border border-amber-500/20 text-[#FF7900] flex items-center justify-center">
            <DollarSign className="w-6 h-6" />
          </div>
        </div>
      </div>

      {/* Role Notice Banner */}
      <div className="p-3.5 rounded-xl bg-[#17243A] border border-[#26354B] flex items-center justify-between text-xs text-slate-300">
        <div className="flex items-center gap-2">
          <Activity className="w-4 h-4 text-[#3478F6]" />
          <span>Showing Command Centre perspective for: <strong className="text-white uppercase">{role.replace('_', ' ')}</strong></span>
        </div>
        <button onClick={() => onNavigate('settings')} className="text-[#3478F6] font-bold hover:underline">
          Change Role Settings
        </button>
      </div>

      {/* Pending Booking Queue (Prominent Section) */}
      {(role === 'super_admin' || role === 'ops_admin') && (
        <div className="bg-[#111C30] border border-[#26354B] rounded-2xl p-6 shadow-xl space-y-4">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              <span className="w-3 h-3 rounded-full bg-[#FF7900] animate-pulse" />
              <h2 className="text-base font-black text-white tracking-tight">Pending Booking Queue ({pendingQueue.length})</h2>
            </div>
            <button onClick={() => onNavigate('bookings')} className="text-xs font-bold text-[#3478F6] hover:underline flex items-center gap-1">
              <span>View All Bookings</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </button>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-3">Booking ID</th>
                  <th className="p-3">Customer</th>
                  <th className="p-3">Service</th>
                  <th className="p-3">Preferred Slot</th>
                  <th className="p-3">Payment</th>
                  <th className="p-3">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#26354B] text-slate-200">
                {pendingQueue.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="p-6 text-center text-slate-500 font-semibold">
                      No unassigned pending bookings requiring action.
                    </td>
                  </tr>
                ) : (
                  pendingQueue.map((b) => (
                    <tr key={b.id} className="hover:bg-[#17243A]/60">
                      <td className="p-3 font-black text-[#3478F6]">{b.bookingNo}</td>
                      <td className="p-3 font-bold text-white">{b.customerName}</td>
                      <td className="p-3 font-semibold">{b.serviceTitle}</td>
                      <td className="p-3 text-slate-400">{b.scheduledDate} ({b.scheduledTime})</td>
                      <td className="p-3 font-bold uppercase text-emerald-400">{b.paymentStatus}</td>
                      <td className="p-3">
                        <button
                          onClick={() => onNavigate('bookings')}
                          className="px-3 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold rounded-lg text-xs"
                        >
                          Assign Partner
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Partner Applications Queue & Today's Breakdown */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Partner Applications Waiting Approval */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">Partner Onboarding Applications</h3>
            <button onClick={() => onNavigate('verification')} className="text-xs font-bold text-[#3478F6] hover:underline">
              Open Verification Workspace
            </button>
          </div>

          <div className="space-y-3">
            {pendingApps.length === 0 ? (
              <p className="text-xs text-slate-500 font-semibold py-4 text-center">No pending partner applications.</p>
            ) : (
              pendingApps.map((a) => (
                <div key={a.id} className="p-3.5 rounded-xl bg-[#17243A] border border-[#26354B] flex items-center justify-between text-xs">
                  <div className="flex items-center gap-3">
                    <img src={a.photoUrl} alt={a.fullName} className="w-10 h-10 rounded-xl object-cover border border-[#26354B]" />
                    <div>
                      <p className="font-bold text-white">{a.fullName}</p>
                      <p className="text-slate-400 font-medium">{a.category} • {a.phone}</p>
                    </div>
                  </div>
                  <button
                    onClick={() => onNavigate('verification')}
                    className="px-3.5 py-1.5 bg-[#FF7900] hover:bg-amber-600 text-white font-bold rounded-xl text-xs"
                  >
                    Review
                  </button>
                </div>
              ))
            )}
          </div>
        </div>

        {/* Today's Bookings Breakdown */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl shadow-xl space-y-4">
          <h3 className="text-sm font-extrabold text-white uppercase tracking-wider">Today's Booking Status Summary</h3>

          <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 text-center">
            <div className="p-3 rounded-xl bg-[#17243A] border border-[#26354B]">
              <span className="text-[10px] font-extrabold text-amber-400 uppercase block">Pending</span>
              <span className="text-xl font-black text-amber-400 mt-1 block">{todayCounts.new}</span>
            </div>

            <div className="p-3 rounded-xl bg-[#17243A] border border-[#26354B]">
              <span className="text-[10px] font-extrabold text-blue-400 uppercase block">Assigned</span>
              <span className="text-xl font-black text-blue-400 mt-1 block">{todayCounts.assigned}</span>
            </div>

            <div className="p-3 rounded-xl bg-[#17243A] border border-[#26354B]">
              <span className="text-[10px] font-extrabold text-indigo-400 uppercase block">In Progress</span>
              <span className="text-xl font-black text-indigo-400 mt-1 block">{todayCounts.inProgress}</span>
            </div>

            <div className="p-3 rounded-xl bg-[#17243A] border border-[#26354B]">
              <span className="text-[10px] font-extrabold text-emerald-400 uppercase block">Completed</span>
              <span className="text-xl font-black text-emerald-400 mt-1 block">{todayCounts.completed}</span>
            </div>

            <div className="p-3 rounded-xl bg-[#17243A] border border-[#26354B]">
              <span className="text-[10px] font-extrabold text-rose-400 uppercase block">Cancelled</span>
              <span className="text-xl font-black text-rose-400 mt-1 block">{todayCounts.cancelled}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
