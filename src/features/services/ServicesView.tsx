import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { ServiceCategory, SubService } from '../../types';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { Tag, Plus, Edit, Check, X, Shield, DollarSign, ToggleLeft, ToggleRight, Search } from 'lucide-react';

export const ServicesView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [selectedCategoryFilter, setSelectedCategoryFilter] = useState('all');

  // Price Edit Modal
  const [editingSub, setEditingSub] = useState<{ catId: string; sub: SubService } | null>(null);
  const [newPrice, setNewPrice] = useState<number>(0);

  // Add Category Modal
  const [showAddCat, setShowAddCat] = useState(false);
  const [catName, setCatName] = useState('');
  const [catDesc, setCatDesc] = useState('');

  const handleUpdatePrice = () => {
    if (!editingSub) return;
    LocalStore.updateSubServicePrice(editingSub.catId, editingSub.sub.id, newPrice);
    alert('Service price updated successfully!');
    setEditingSub(null);
  };

  const handleAddCategory = () => {
    if (!catName.trim()) return;
    LocalStore.addCategory(catName, catDesc || 'District doorstep service', [
      { id: `sub-${Date.now()}-1`, title: `${catName} Standard Inspection`, description: 'General inspection & diagnosis', price: 199, pricingType: 'inspection', isActive: true }
    ]);
    alert('New service category added successfully!');
    setShowAddCat(false);
    setCatName('');
    setCatDesc('');
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-white tracking-tight">Service Category & Pricing Table</h1>
          <p className="text-xs font-medium text-slate-400">
            One searchable table for all 13 service categories & sub-service rate cards
          </p>
        </div>

        <button
          onClick={() => setShowAddCat(true)}
          className="px-4 py-2.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-xl shadow-lg shadow-blue-600/20 flex items-center gap-2"
        >
          <Plus className="w-4 h-4" />
          <span>Add New Category</span>
        </button>
      </div>

      {/* Toolbar Filters */}
      <div className="bg-[#111C30] p-4 rounded-2xl border border-[#26354B] flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-[240px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search pricing rate card by category or sub-service..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />
        </div>

        <select
          value={selectedCategoryFilter}
          onChange={(e) => setSelectedCategoryFilter(e.target.value)}
          className="px-3.5 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-bold text-slate-200 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
        >
          <option value="all">All Service Categories</option>
          {store.categories.map(c => (
            <option key={c.id} value={c.name}>{c.name}</option>
          ))}
        </select>
      </div>

      {/* One Searchable Table */}
      <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-3.5">Category</th>
                <th className="p-3.5">Sub-Service Title</th>
                <th className="p-3.5">Description</th>
                <th className="p-3.5">Pricing Type</th>
                <th className="p-3.5">Current Rate</th>
                <th className="p-3.5">Status</th>
                <th className="p-3.5">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
              {store.categories
                .filter(c => selectedCategoryFilter === 'all' || c.name === selectedCategoryFilter)
                .flatMap(c =>
                  c.subServices
                    .filter(s => s.title.toLowerCase().includes(search.toLowerCase()) || c.name.toLowerCase().includes(search.toLowerCase()))
                    .map(s => (
                      <tr key={s.id} className="hover:bg-[#17243A]/60 transition-colors">
                        <td className="p-3.5 font-bold text-slate-300">{c.name}</td>
                        <td className="p-3.5 font-extrabold text-[#3478F6]">{s.title}</td>
                        <td className="p-3.5 text-slate-400">{s.description}</td>
                        <td className="p-3.5">
                          <span className="uppercase font-extrabold text-[10px] bg-slate-800 text-slate-300 border border-[#26354B] px-2.5 py-1 rounded-md">
                            {s.pricingType}
                          </span>
                        </td>
                        <td className="p-3.5 font-black text-white text-sm">₹{s.price}</td>
                        <td className="p-3.5">
                          <span className="uppercase font-bold text-[10px] bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 px-2 py-0.5 rounded">
                            Active
                          </span>
                        </td>
                        <td className="p-3.5">
                          <button
                            onClick={() => {
                              setEditingSub({ catId: c.id, sub: s });
                              setNewPrice(s.price);
                            }}
                            className="px-3.5 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-lg"
                          >
                            Edit Price
                          </button>
                        </td>
                      </tr>
                    ))
                )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Edit Rate Card Modal */}
      {editingSub && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-[#111C30] border border-[#26354B] rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl text-white">
            <h3 className="text-lg font-black text-white">Edit Price: {editingSub.sub.title}</h3>

            <div>
              <label className="block text-xs font-bold text-slate-400 mb-1.5 uppercase">
                Standard Price Rate (₹)
              </label>
              <input
                type="number"
                value={newPrice}
                onChange={(e) => setNewPrice(Number(e.target.value))}
                className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] text-sm font-bold text-white focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
              />
            </div>

            <p className="text-[11px] text-slate-400 italic">
              Note: Updating rate cards will apply to new customer bookings. Existing historical booking totals remain preserved.
            </p>

            <div className="flex items-center justify-end gap-3 pt-2 border-t border-[#26354B]">
              <button onClick={() => setEditingSub(null)} className="px-4 py-2 text-xs font-bold text-slate-400 hover:text-white">
                Cancel
              </button>
              <button onClick={handleUpdatePrice} className="px-5 py-2 text-xs font-bold bg-[#245BDB] hover:bg-blue-600 text-white rounded-xl shadow-lg shadow-blue-600/20">
                Save Price Rate
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Add Category Modal */}
      {showAddCat && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-[#111C30] border border-[#26354B] rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl text-white">
            <h3 className="text-lg font-black text-white">Add New Service Category</h3>

            <div className="space-y-3">
              <div>
                <label className="block text-xs font-bold text-slate-400 mb-1 uppercase">Category Name</label>
                <input
                  type="text"
                  value={catName}
                  onChange={(e) => setCatName(e.target.value)}
                  placeholder="e.g. Solar & Energy Services"
                  className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-400 mb-1 uppercase">Description</label>
                <textarea
                  value={catDesc}
                  onChange={(e) => setCatDesc(e.target.value)}
                  placeholder="Short service description..."
                  rows={2}
                  className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white"
                />
              </div>
            </div>

            <div className="flex items-center justify-end gap-3 pt-2 border-t border-[#26354B]">
              <button onClick={() => setShowAddCat(false)} className="px-4 py-2 text-xs font-bold text-slate-400 hover:text-white">
                Cancel
              </button>
              <button onClick={handleAddCategory} className="px-5 py-2 text-xs font-bold bg-[#245BDB] hover:bg-blue-600 text-white rounded-xl shadow-lg">
                Add Category
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
