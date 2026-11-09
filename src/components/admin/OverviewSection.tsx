import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { Users, UserCheck, Clock, Calendar, CheckCircle2, TrendingUp, DollarSign, ShieldAlert, Loader2 } from 'lucide-react';

export const OverviewSection: React.FC = () => {
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState({
    totalCustomers: 0,
    totalPartners: 0,
    pendingPartners: 0,
    approvedPartners: 0,
    totalBookings: 0,
    pendingBookings: 0,
    completedBookings: 0,
    totalRevenue: 0,
  });

  useEffect(() => {
    fetchMetrics();
  }, []);

  const fetchMetrics = async () => {
    setLoading(true);
    try {
      // 1. Fetch Customers count
      const { count: customerCount } = await supabase
        .from('profiles')
        .select('*', { count: 'exact', head: true });

      // 2. Fetch Service Partners
      const { data: partners } = await supabase
        .from('service_partners')
        .select('verification_status, is_verified');

      const partnerList = partners || [];
      const approvedCount = partnerList.filter(p => p.verification_status === 'approved' || p.is_verified).length;
      const pendingCount = partnerList.filter(p => p.verification_status === 'pending_review' || p.verification_status === 'submitted').length;

      // 3. Fetch Bookings
      const { data: bookings } = await supabase
        .from('bookings')
        .select('status, total_amount');

      const bookingList = bookings || [];
      const pendingBookingsCount = bookingList.filter(b => b.status !== 'completed' && b.status !== 'cancelled').length;
      const completedBookingsCount = bookingList.filter(b => b.status === 'completed').length;
      const revenueTotal = bookingList.reduce((sum, b) => sum + (Number(b.total_amount) || 0), 0);

      setStats({
        totalCustomers: customerCount || 0,
        totalPartners: partnerList.length,
        pendingPartners: pendingCount,
        approvedPartners: approvedCount,
        totalBookings: bookingList.length,
        pendingBookings: pendingBookingsCount,
        completedBookings: completedBookingsCount,
        totalRevenue: revenueTotal,
      });
    } catch (e) {
      console.error('Failed to load overview metrics:', e);
    } finally {
      setLoading(false);
    }
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
        <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
        <span className="font-semibold text-sm">Loading Live Dashboard Metrics...</span>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* Title */}
      <div>
        <h2 className="text-xl font-black text-slate-900">Executive Operations Overview</h2>
        <p className="text-xs font-medium text-slate-500">Live aggregated metrics across Balrampur district</p>
      </div>

      {/* KPI Cards Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm flex items-center gap-4">
          <div className="w-12 h-12 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
            <Users className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-wider">Total Customers</p>
            <p className="text-2xl font-black text-slate-900 mt-0.5">{stats.totalCustomers}</p>
          </div>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm flex items-center gap-4">
          <div className="w-12 h-12 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center">
            <Clock className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-wider">Pending Applications</p>
            <p className="text-2xl font-black text-amber-600 mt-0.5">{stats.pendingPartners}</p>
          </div>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm flex items-center gap-4">
          <div className="w-12 h-12 rounded-xl bg-emerald-50 text-emerald-600 flex items-center justify-center">
            <UserCheck className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-wider">Approved Partners</p>
            <p className="text-2xl font-black text-emerald-600 mt-0.5">{stats.approvedPartners}</p>
          </div>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm flex items-center gap-4">
          <div className="w-12 h-12 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
            <DollarSign className="w-6 h-6" />
          </div>
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-wider">Gross Booking Value</p>
            <p className="text-2xl font-black text-slate-900 mt-0.5">₹{stats.totalRevenue.toLocaleString()}</p>
          </div>
        </div>
      </div>

      {/* Bookings Status Breakdown */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm">
        <h3 className="font-extrabold text-slate-900 text-sm mb-4">Service Booking Summary</h3>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div className="p-4 rounded-xl bg-slate-50 border border-slate-200/60">
            <span className="text-xs font-bold text-slate-500 uppercase">Total Orders</span>
            <p className="text-2xl font-extrabold text-slate-900 mt-1">{stats.totalBookings}</p>
          </div>

          <div className="p-4 rounded-xl bg-amber-50/50 border border-amber-200/60">
            <span className="text-xs font-bold text-amber-700 uppercase">In Progress / Pending</span>
            <p className="text-2xl font-extrabold text-amber-700 mt-1">{stats.pendingBookings}</p>
          </div>

          <div className="p-4 rounded-xl bg-emerald-50/50 border border-emerald-200/60">
            <span className="text-xs font-bold text-emerald-700 uppercase">Completed Jobs</span>
            <p className="text-2xl font-extrabold text-emerald-700 mt-1">{stats.completedBookings}</p>
          </div>
        </div>
      </div>
    </div>
  );
};
