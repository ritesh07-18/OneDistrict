import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { Partner } from '../../types';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { Search, ShieldCheck, User, Phone, MapPin, ToggleLeft, ToggleRight, Eye, X, Star, AlertTriangle } from 'lucide-react';

export const PartnersView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [categoryFilter, setCategoryFilter] = useState('all');
  const [selectedPartner, setSelectedPartner] = useState<Partner | null>(null);

  // Confirmation modal
  const [confirmTogglePartner, setConfirmTogglePartner] = useState<Partner | null>(null);

  const filteredPartners = store.partners.filter(p => {
    if (categoryFilter !== 'all' && p.category !== categoryFilter) return false;

    const q = search.toLowerCase();
    return (
      p.fullName.toLowerCase().includes(q) ||
      p.phone.includes(q) ||
      p.category.toLowerCase().includes(q)
    );
  });

  const handleToggleConfirm = () => {
    if (!confirmTogglePartner) return;
    LocalStore.togglePartnerActive(confirmTogglePartner.id);
    setConfirmTogglePartner(null);
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">Verified Partner Directory</h1>
        <p className="text-xs font-medium text-slate-400">
          Visual partner cards & profiles for {store.partners.length} verified service professionals
        </p>
      </div>

      {/* Toolbar Filters */}
      <div className="bg-[#111C30] p-4 rounded-2xl border border-[#26354B] flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-[240px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search partners by name, phone, or category..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />
        </div>

        <select
          value={categoryFilter}
          onChange={(e) => setCategoryFilter(e.target.value)}
          className="px-3.5 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-bold text-slate-200 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
        >
          <option value="all">All Service Categories</option>
          {store.categories.map(c => (
            <option key={c.id} value={c.name}>{c.name}</option>
          ))}
        </select>
      </div>

      {/* Visual Partner Cards Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {filteredPartners.map((p) => (
          <div key={p.id} className="bg-[#111C30] border border-[#26354B] p-5 rounded-2xl space-y-4 shadow-xl flex flex-col justify-between">
            <div className="space-y-3">
              <div className="flex items-start justify-between">
                <div className="flex items-center gap-3">
                  <img src={p.photoUrl} alt={p.fullName} className="w-12 h-12 rounded-xl object-cover border-2 border-[#245BDB]" />
                  <div>
                    <h3 className="font-extrabold text-white text-base">{p.fullName}</h3>
                    <p className="text-xs text-slate-400 font-semibold">{p.phone}</p>
                  </div>
                </div>

                <span className={`px-2.5 py-0.5 rounded-full text-[10px] font-extrabold capitalize ${
                  p.isActive ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' : 'bg-rose-500/20 text-rose-400 border border-rose-500/30'
                }`}>
                  {p.isActive ? 'Active' : 'Suspended'}
                </span>
              </div>

              <div className="p-3 bg-[#17243A] rounded-xl border border-[#26354B] space-y-1.5 text-xs">
                <p className="font-bold text-[#3478F6]">{p.category}</p>
                <p className="text-slate-400 font-medium">{p.serviceArea}</p>
                <div className="flex items-center justify-between pt-1 text-[11px] font-bold">
                  <span className="text-amber-400">⭐ {p.rating} Rating</span>
                  <span className="text-emerald-400">{p.completedJobs} Jobs Completed</span>
                </div>
              </div>
            </div>

            <div className="flex items-center gap-2 pt-2 border-t border-[#26354B]">
              <button
                onClick={() => setConfirmTogglePartner(p)}
                className={`flex-1 py-2 rounded-xl font-extrabold text-xs transition-colors ${
                  p.isActive ? 'bg-rose-600/20 text-rose-400 hover:bg-rose-600 hover:text-white border border-rose-600/30' : 'bg-emerald-600/20 text-emerald-400 hover:bg-emerald-600 hover:text-white border border-emerald-600/30'
                }`}
              >
                {p.isActive ? 'Suspend' : 'Reactivate'}
              </button>
              <button
                onClick={() => setSelectedPartner(p)}
                className="flex-1 py-2 bg-[#245BDB] hover:bg-blue-600 text-white font-extrabold text-xs rounded-xl shadow-md"
              >
                View Profile
              </button>
            </div>
          </div>
        ))}
      </div>

      {/* Partner Details Drawer */}
      {selectedPartner && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-[#111C30] border-l border-[#26354B] w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6 text-white">
            <div className="flex items-center justify-between border-b border-[#26354B] pb-4">
              <div className="flex items-center gap-3">
                <img src={selectedPartner.photoUrl} alt={selectedPartner.fullName} className="w-12 h-12 rounded-xl object-cover border-2 border-[#245BDB]" />
                <div>
                  <span className="text-[10px] font-extrabold text-blue-400 uppercase">Partner Profile</span>
                  <h2 className="text-xl font-black text-white">{selectedPartner.fullName}</h2>
                </div>
              </div>
              <button onClick={() => setSelectedPartner(null)} className="p-2 rounded-xl text-slate-400 hover:text-white">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-4 rounded-2xl bg-[#17243A] border border-[#26354B] space-y-2 text-xs">
              <p><strong className="text-white">Category:</strong> {selectedPartner.category}</p>
              <p><strong className="text-white">Phone:</strong> {selectedPartner.phone}</p>
              <p><strong className="text-white">Email:</strong> {selectedPartner.email}</p>
              <p><strong className="text-white">Rating & Jobs:</strong> ⭐ {selectedPartner.rating} ({selectedPartner.completedJobs} completed jobs)</p>
              <p><strong className="text-white">Service Area:</strong> {selectedPartner.serviceArea}</p>
              <p><strong className="text-white">Bank Account:</strong> {selectedPartner.bankAccount.bankName} (A/C: {selectedPartner.bankAccount.accountNo})</p>
            </div>
          </div>
        </div>
      )}

      {/* Confirmation Dialog */}
      <ConfirmationDialog
        isOpen={confirmTogglePartner !== null}
        title={confirmTogglePartner?.isActive ? "Suspend Partner Account" : "Reactivate Partner Account"}
        message={`Are you sure you want to ${confirmTogglePartner?.isActive ? 'suspend' : 'reactivate'} ${confirmTogglePartner?.fullName}?`}
        confirmLabel={confirmTogglePartner?.isActive ? "Confirm Suspend" : "Confirm Reactivate"}
        isDangerous={confirmTogglePartner?.isActive}
        onConfirm={handleToggleConfirm}
        onCancel={() => setConfirmTogglePartner(null)}
      />
    </div>
  );
};
