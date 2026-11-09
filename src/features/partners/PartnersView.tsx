import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { Partner } from '../../types';
import { Search, ShieldCheck, User, Phone, MapPin, ToggleLeft, ToggleRight, Eye, X } from 'lucide-react';

export const PartnersView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [selectedPartner, setSelectedPartner] = useState<Partner | null>(null);

  const filteredPartners = store.partners.filter(p => {
    const q = search.toLowerCase();
    return (
      p.fullName.toLowerCase().includes(q) ||
      p.phone.includes(q) ||
      p.category.toLowerCase().includes(q)
    );
  });

  const handleToggleActive = (id: string) => {
    LocalStore.togglePartnerActive(id);
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Active Partner Directory</h1>
        <p className="text-xs font-medium text-slate-500">
          Manage {store.partners.length} verified service professionals across Balrampur
        </p>
      </div>

      {/* Search */}
      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search partners by name, phone, or category..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
      </div>

      {/* Table */}
      <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-4">Partner Name</th>
                <th className="p-4">Phone</th>
                <th className="p-4">Category</th>
                <th className="p-4">City / Area</th>
                <th className="p-4">Rating</th>
                <th className="p-4">Completed Jobs</th>
                <th className="p-4">Availability</th>
                <th className="p-4">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
              {filteredPartners.map((p) => (
                <tr key={p.id} className="hover:bg-slate-50/80 transition-colors">
                  <td className="p-4 font-bold text-slate-900">{p.fullName}</td>
                  <td className="p-4">{p.phone}</td>
                  <td className="p-4">
                    <span className="uppercase font-extrabold text-[10px] bg-slate-100 text-slate-700 px-2.5 py-1 rounded-md">
                      {p.category}
                    </span>
                  </td>
                  <td className="p-4">{p.city}</td>
                  <td className="p-4 font-extrabold text-amber-600">⭐ {p.rating}</td>
                  <td className="p-4 font-bold">{p.completedJobs} Jobs</td>
                  <td className="p-4">
                    <button
                      onClick={() => handleToggleActive(p.id)}
                      className={`inline-flex items-center gap-1.5 font-extrabold px-3 py-1 rounded-lg text-[11px] ${
                        p.isActive ? 'bg-emerald-600 text-white' : 'bg-slate-200 text-slate-600'
                      }`}
                    >
                      {p.isActive ? <ToggleRight className="w-4 h-4" /> : <ToggleLeft className="w-4 h-4" />}
                      <span>{p.isActive ? 'Active' : 'Suspended'}</span>
                    </button>
                  </td>
                  <td className="p-4">
                    <button
                      onClick={() => setSelectedPartner(p)}
                      className="px-3 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white rounded-lg font-bold text-xs"
                    >
                      View Profile
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Details Side Drawer */}
      {selectedPartner && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-white w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6">
            <div className="flex items-center justify-between border-b pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-blue-600 uppercase">Verified Partner Profile</span>
                <h2 className="text-xl font-black text-slate-900">{selectedPartner.fullName}</h2>
              </div>
              <button onClick={() => setSelectedPartner(null)} className="p-2 rounded-xl text-slate-400 hover:text-slate-600">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 space-y-2 text-xs">
              <p><strong className="text-slate-900">Category:</strong> {selectedPartner.category}</p>
              <p><strong className="text-slate-900">Phone:</strong> {selectedPartner.phone}</p>
              <p><strong className="text-slate-900">Email:</strong> {selectedPartner.email}</p>
              <p><strong className="text-slate-900">Rating & Jobs:</strong> ⭐ {selectedPartner.rating} ({selectedPartner.completedJobs} completed jobs)</p>
              <p><strong className="text-slate-900">Service Area:</strong> {selectedPartner.serviceArea}</p>
              <p><strong className="text-slate-900">Bank Account:</strong> {selectedPartner.bankAccount.bankName} (A/C: {selectedPartner.bankAccount.accountNo})</p>
            </div>

            <button
              onClick={() => {
                handleToggleActive(selectedPartner.id);
                setSelectedPartner(null);
              }}
              className="w-full py-3 bg-slate-900 text-white font-bold text-xs rounded-xl"
            >
              {selectedPartner.isActive ? 'Suspend Partner' : 'Reactivate Partner'}
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
