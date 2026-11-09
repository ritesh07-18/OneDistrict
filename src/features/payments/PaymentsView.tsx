import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { DollarSign, Wallet, ArrowDownRight, CheckCircle2, Search, Check } from 'lucide-react';

export const PaymentsView: React.FC = () => {
  const store = useDataStore();
  const [activeTab, setActiveTab] = useState<'transactions' | 'payouts'>('transactions');

  // Confirmation modal state for Mark as Paid
  const [confirmPaidPayoutId, setConfirmPaidPayoutId] = useState<string | null>(null);

  const totalGross = store.payments.reduce((sum, p) => sum + (p.amount || 0), 0);
  const totalPlatformFee = store.payments.reduce((sum, p) => sum + (p.platformFee || 0), 0);
  const totalPartnerNet = store.payments.reduce((sum, p) => sum + (p.partnerPayout || 0), 0);
  const pendingPayoutsTotal = store.payouts.filter(po => po.status === 'pending').reduce((sum, po) => sum + po.netPayout, 0);

  const handleConfirmPaid = () => {
    if (!confirmPaidPayoutId) return;
    const po = store.payouts.find(p => p.id === confirmPaidPayoutId);
    if (po) {
      po.status = 'paid';
      alert(`Settlement payout marked as PAID for ${po.partnerName}`);
    }
    setConfirmPaidPayoutId(null);
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">Payments & Financial Operations</h1>
        <p className="text-xs font-medium text-slate-400">
          Financial transactions, platform commission split (15%), and weekly partner payouts
        </p>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl shadow-xl">
          <span className="text-xs font-bold text-slate-400 uppercase">Gross Booking Revenue</span>
          <p className="text-2xl font-black text-white mt-1">₹{totalGross.toLocaleString()}</p>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl shadow-xl">
          <span className="text-xs font-bold text-emerald-400 uppercase">Platform Commission (15%)</span>
          <p className="text-2xl font-black text-emerald-400 mt-1">₹{totalPlatformFee.toLocaleString()}</p>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl shadow-xl">
          <span className="text-xs font-bold text-blue-400 uppercase">Partner Net Payable</span>
          <p className="text-2xl font-black text-blue-400 mt-1">₹{totalPartnerNet.toLocaleString()}</p>
        </div>

        <div className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl shadow-xl">
          <span className="text-xs font-bold text-[#FF7900] uppercase">Pending Settlements</span>
          <p className="text-2xl font-black text-[#FF7900] mt-1">₹{pendingPayoutsTotal.toLocaleString()}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="bg-[#111C30] p-2 rounded-2xl border border-[#26354B] flex gap-2 text-xs font-bold">
        <button
          onClick={() => setActiveTab('transactions')}
          className={`flex-1 py-2.5 rounded-xl transition-all ${
            activeTab === 'transactions' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Customer Transactions ({store.payments.length})
        </button>
        <button
          onClick={() => setActiveTab('payouts')}
          className={`flex-1 py-2.5 rounded-xl transition-all ${
            activeTab === 'payouts' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Pending Settlements & Partner Payouts ({store.payouts.length})
        </button>
      </div>

      {activeTab === 'transactions' ? (
        <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-3.5">Transaction ID</th>
                  <th className="p-3.5">Customer Name</th>
                  <th className="p-3.5">Partner Name</th>
                  <th className="p-3.5">Gross Amount</th>
                  <th className="p-3.5">Platform Fee</th>
                  <th className="p-3.5">Partner Net</th>
                  <th className="p-3.5">Payment Method</th>
                  <th className="p-3.5">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
                {store.payments.map((p) => (
                  <tr key={p.id} className="hover:bg-[#17243A]/60 transition-colors">
                    <td className="p-3.5 font-black text-[#3478F6]">{p.transactionNo}</td>
                    <td className="p-3.5 font-bold text-white">{p.customerName}</td>
                    <td className="p-3.5 text-slate-300">{p.partnerName}</td>
                    <td className="p-3.5 font-black text-white">₹{p.amount}</td>
                    <td className="p-3.5 font-extrabold text-emerald-400">₹{p.platformFee}</td>
                    <td className="p-3.5 font-extrabold text-blue-400">₹{p.partnerPayout}</td>
                    <td className="p-3.5 text-slate-400">{p.paymentMethod}</td>
                    <td className="p-3.5">
                      <span className="uppercase font-extrabold text-[10px] bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 px-2.5 py-1 rounded-full">
                        {p.status}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      ) : (
        <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-3.5">Partner Name</th>
                  <th className="p-3.5">Settlement Period</th>
                  <th className="p-3.5">Completed Bookings</th>
                  <th className="p-3.5">Gross Amount</th>
                  <th className="p-3.5">Platform Fee</th>
                  <th className="p-3.5">Net Payout</th>
                  <th className="p-3.5">Status</th>
                  <th className="p-3.5">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
                {store.payouts.map((po) => (
                  <tr key={po.id} className="hover:bg-[#17243A]/60 transition-colors">
                    <td className="p-3.5 font-bold text-white">{po.partnerName}</td>
                    <td className="p-3.5 text-slate-400">{po.period}</td>
                    <td className="p-3.5 font-bold text-blue-400">{po.completedBookings} Jobs</td>
                    <td className="p-3.5 font-bold text-white">₹{po.grossAmount}</td>
                    <td className="p-3.5 font-extrabold text-emerald-400">₹{po.commission}</td>
                    <td className="p-3.5 font-black text-white text-sm">₹{po.netPayout}</td>
                    <td className="p-3.5">
                      <span className={`uppercase font-extrabold text-[10px] px-2.5 py-1 rounded-full ${
                        po.status === 'paid' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' : 'bg-amber-500/20 text-amber-400 border border-amber-500/30'
                      }`}>
                        {po.status}
                      </span>
                    </td>
                    <td className="p-3.5">
                      {po.status === 'pending' ? (
                        <button
                          onClick={() => setConfirmPaidPayoutId(po.id)}
                          className="px-3.5 py-1.5 bg-emerald-600 hover:bg-emerald-700 text-white font-bold rounded-lg text-xs"
                        >
                          Mark as Paid
                        </button>
                      ) : (
                        <span className="text-[11px] text-slate-500 font-bold">Settled {po.payoutDate}</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Confirmation Modal */}
      <ConfirmationDialog
        isOpen={confirmPaidPayoutId !== null}
        title="Confirm Settlement Payout"
        message="Are you sure you want to mark this weekly payout as PAID? This action acknowledges bank settlement."
        confirmLabel="Confirm Mark Paid"
        onConfirm={handleConfirmPaid}
        onCancel={() => setConfirmPaidPayoutId(null)}
      />
    </div>
  );
};
