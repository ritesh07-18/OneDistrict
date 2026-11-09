import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { DollarSign, CreditCard, ArrowDownRight, ArrowUpRight, CheckCircle2, Loader2 } from 'lucide-react';

export const PaymentsEarningsSection: React.FC = () => {
  const [payments, setPayments] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchPayments();
  }, []);

  const fetchPayments = async () => {
    setLoading(true);
    try {
      const { data } = await supabase
        .from('bookings')
        .select('*')
        .not('total_amount', 'is', null)
        .order('created_at', { ascending: false });

      setPayments(data || []);
    } catch (e) {
      console.error('Error fetching payments:', e);
    } finally {
      setLoading(false);
    }
  };

  const totalGross = payments.reduce((sum, p) => sum + (Number(p.total_amount) || 0), 0);
  const totalPlatformFee = Math.round(totalGross * 0.15); // 15% platform commission

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-black text-slate-900">Payments & Platform Revenue</h2>
        <p className="text-xs font-medium text-slate-500">Transaction audit records, customer payments, and partner commission split</p>
      </div>

      {/* Summary Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-slate-500 uppercase">Gross Booking Collections</span>
          <p className="text-2xl font-black text-slate-900 mt-1">₹{totalGross.toLocaleString()}</p>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-emerald-600 uppercase">Platform Net Commission (15%)</span>
          <p className="text-2xl font-black text-emerald-600 mt-1">₹{totalPlatformFee.toLocaleString()}</p>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <span className="text-xs font-bold text-blue-600 uppercase">Partner Payable Net</span>
          <p className="text-2xl font-black text-blue-600 mt-1">₹{(totalGross - totalPlatformFee).toLocaleString()}</p>
        </div>
      </div>

      {/* Ledger Table */}
      {loading ? (
        <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
          <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
          <span className="font-semibold text-sm">Loading Financial Ledger...</span>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase">
                <tr>
                  <th className="p-4">Transaction ID</th>
                  <th className="p-4">Customer</th>
                  <th className="p-4">Service</th>
                  <th className="p-4">Gross Amount</th>
                  <th className="p-4">Platform Fee (15%)</th>
                  <th className="p-4">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {payments.map((p) => {
                  const amt = Number(p.total_amount) || 0;
                  const fee = Math.round(amt * 0.15);

                  return (
                    <tr key={p.id} className="hover:bg-slate-50/80 transition-colors">
                      <td className="p-4 font-bold text-blue-600">#TXN-{String(p.id).slice(0, 8)}</td>
                      <td className="p-4 font-bold text-slate-900">{p.customer_name || 'Customer'}</td>
                      <td className="p-4">{p.service_title || p.service_name || 'Service Repair'}</td>
                      <td className="p-4 font-black text-slate-900">₹{amt}</td>
                      <td className="p-4 font-bold text-emerald-600">₹{fee}</td>
                      <td className="p-4">
                        <span className="capitalize font-bold text-[10px] bg-emerald-100 text-emerald-800 px-2.5 py-1 rounded-full">
                          Paid
                        </span>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
};
