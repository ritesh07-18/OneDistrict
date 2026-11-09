import React, { useState } from 'react';
import { useDataStore } from '../../data/store';
import { DollarSign, Wallet, ArrowDownRight, CheckCircle2, Search } from 'lucide-react';

export const PaymentsView: React.FC = () => {
  const store = useDataStore();
  const [activeTab, setActiveTab] = useState<'transactions' | 'payouts'>('transactions');

  const totalGross = store.payments.reduce((sum, p) => sum + (p.amount || 0), 0);
  const totalPlatformFee = store.payments.reduce((sum, p) => sum + (p.platformFee || 0), 0);
  const totalPartnerNet = store.payments.reduce((sum, p) => sum + (p.partnerPayout || 0), 0);

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Payments & Financial Ledger</h1>
        <p className="text-xs font-medium text-slate-500">
          Financial transactions, platform commission split, and partner payout settlement records
        </p>
      </div>

      {/* Summary KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <p className="text-xs font-bold text-slate-500 uppercase">Gross Booking Collections</p>
          <p className="text-2xl font-black text-slate-900 mt-1">₹{totalGross.toLocaleString()}</p>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <p className="text-xs font-bold text-emerald-600 uppercase">Platform Net Commission (15%)</p>
          <p className="text-2xl font-black text-emerald-600 mt-1">₹{totalPlatformFee.toLocaleString()}</p>
        </div>

        <div className="bg-white p-5 rounded-2xl border border-slate-200/80 shadow-sm">
          <p className="text-xs font-bold text-blue-600 uppercase">Partner Payable Net</p>
          <p className="text-2xl font-black text-blue-600 mt-1">₹{totalPartnerNet.toLocaleString()}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex gap-2">
        <button
          onClick={() => setActiveTab('transactions')}
          className={`flex-1 py-2.5 rounded-xl font-extrabold text-xs transition-all ${
            activeTab === 'transactions' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Customer Transactions ({store.payments.length})
        </button>
        <button
          onClick={() => setActiveTab('payouts')}
          className={`flex-1 py-2.5 rounded-xl font-extrabold text-xs transition-all ${
            activeTab === 'payouts' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Weekly Partner Payouts Ledger ({store.payouts.length})
        </button>
      </div>

      {activeTab === 'transactions' ? (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-4">Transaction No</th>
                  <th className="p-4">Customer Name</th>
                  <th className="p-4">Assigned Partner</th>
                  <th className="p-4">Gross Amount</th>
                  <th className="p-4">Platform Fee</th>
                  <th className="p-4">Partner Payable</th>
                  <th className="p-4">Method</th>
                  <th className="p-4">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {store.payments.map((p) => (
                  <tr key={p.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-black text-blue-600">{p.transactionNo}</td>
                    <td className="p-4 font-bold text-slate-900">{p.customerName}</td>
                    <td className="p-4 font-semibold text-slate-700">{p.partnerName}</td>
                    <td className="p-4 font-black text-slate-900">₹{p.amount}</td>
                    <td className="p-4 font-extrabold text-emerald-600">₹{p.platformFee}</td>
                    <td className="p-4 font-extrabold text-blue-600">₹{p.partnerPayout}</td>
                    <td className="p-4 font-bold text-slate-600">{p.paymentMethod}</td>
                    <td className="p-4">
                      <span className="uppercase font-extrabold text-[10px] bg-emerald-100 text-emerald-800 px-2.5 py-1 rounded-full">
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
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-4">Partner Name</th>
                  <th className="p-4">Settlement Period</th>
                  <th className="p-4">Gross Amount</th>
                  <th className="p-4">Platform Fee</th>
                  <th className="p-4">Net Payout</th>
                  <th className="p-4">Payout Date</th>
                  <th className="p-4">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {store.payouts.map((po) => (
                  <tr key={po.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-bold text-slate-900">{po.partnerName}</td>
                    <td className="p-4 font-medium text-slate-600">{po.period}</td>
                    <td className="p-4 font-bold text-slate-900">₹{po.grossAmount}</td>
                    <td className="p-4 font-bold text-emerald-600">₹{po.commission}</td>
                    <td className="p-4 font-black text-blue-600 text-sm">₹{po.netPayout}</td>
                    <td className="p-4 text-slate-500">{po.payoutDate}</td>
                    <td className="p-4">
                      <span className="uppercase font-extrabold text-[10px] bg-emerald-100 text-emerald-800 px-2.5 py-1 rounded-full">
                        {po.status}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
};
