import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { ServiceCategory, SubService } from '../../types';
import { Tag, Plus, Edit, Check, X, Shield, DollarSign, ToggleLeft, ToggleRight, Search } from 'lucide-react';

export const ServicesView: React.FC = () => {
  const store = useDataStore();
  const [activeTab, setActiveTab] = useState<'categories' | 'pricing'>('categories');
  const [search, setSearch] = useState('');

  // Category Edit Modal State
  const [editingSubService, setEditingSubService] = useState<{ catId: string; sub: SubService } | null>(null);
  const [newPrice, setNewPrice] = useState<number>(0);

  // Add Category Modal
  const [showAddCat, setShowAddCat] = useState(false);
  const [catName, setCatName] = useState('');
  const [catDesc, setCatDesc] = useState('');

  const handleUpdatePrice = () => {
    if (!editingSubService) return;
    LocalStore.updateSubServicePrice(editingSubService.catId, editingSubService.sub.id, newPrice);
    alert('Sub-service rate card updated successfully!');
    setEditingSubService(null);
  };

  const handleToggleCategory = (catId: string) => {
    LocalStore.toggleCategoryActive(catId);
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
          <h1 className="text-2xl font-black text-slate-900 tracking-tight">Service Category & Pricing Management</h1>
          <p className="text-xs font-medium text-slate-500">
            Configure {store.categories.length} service categories and standardized sub-service rate cards
          </p>
        </div>

        <button
          onClick={() => setShowAddCat(true)}
          className="px-4 py-2.5 bg-[#2563EB] hover:bg-blue-700 text-white font-bold text-xs rounded-xl shadow-md flex items-center gap-2"
        >
          <Plus className="w-4 h-4" />
          <span>Add New Category</span>
        </button>
      </div>

      {/* Main Tabs (Tab A: Category Management, Tab B: Pricing Management) */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex gap-2">
        <button
          onClick={() => setActiveTab('categories')}
          className={`flex-1 py-2.5 rounded-xl font-extrabold text-xs transition-all ${
            activeTab === 'categories'
              ? 'bg-[#0B2463] text-white shadow-md'
              : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          TAB A: CATEGORY MANAGEMENT ({store.categories.length})
        </button>
        <button
          onClick={() => setActiveTab('pricing')}
          className={`flex-1 py-2.5 rounded-xl font-extrabold text-xs transition-all ${
            activeTab === 'pricing'
              ? 'bg-[#0B2463] text-white shadow-md'
              : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          TAB B: PRICING & RATE CARD MANAGER
        </button>
      </div>

      {/* TAB A: CATEGORY MANAGEMENT */}
      {activeTab === 'categories' && (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          {store.categories.map((cat) => (
            <div key={cat.id} className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-4">
              <div className="flex items-start justify-between">
                <div>
                  <div className="flex items-center gap-2">
                    <h3 className="font-extrabold text-slate-900 text-base">{cat.name}</h3>
                    <span className={`text-[10px] font-extrabold px-2 py-0.5 rounded-md uppercase ${
                      cat.isActive ? 'bg-emerald-100 text-emerald-800' : 'bg-slate-100 text-slate-600'
                    }`}>
                      {cat.isActive ? 'Active' : 'Inactive'}
                    </span>
                  </div>
                  <p className="text-slate-500 text-xs mt-1 font-medium">{cat.description}</p>
                </div>

                <button
                  onClick={() => handleToggleCategory(cat.id)}
                  className={`p-2 rounded-xl text-xs font-bold ${
                    cat.isActive ? 'text-emerald-600 hover:bg-emerald-50' : 'text-slate-400 hover:bg-slate-100'
                  }`}
                >
                  {cat.isActive ? <ToggleRight className="w-6 h-6" /> : <ToggleLeft className="w-6 h-6" />}
                </button>
              </div>

              {/* Sub-services list */}
              <div className="space-y-2 border-t pt-3">
                <p className="text-[10px] font-extrabold uppercase text-slate-400 tracking-wider">
                  Sub-Services ({cat.subServices.length})
                </p>
                <div className="space-y-1.5">
                  {cat.subServices.map((sub) => (
                    <div key={sub.id} className="p-3 bg-slate-50 rounded-xl flex items-center justify-between text-xs">
                      <div>
                        <span className="font-bold text-slate-900">{sub.title}</span>
                        <span className="text-slate-500 font-medium block text-[11px]">{sub.description}</span>
                      </div>
                      <div className="flex items-center gap-3">
                        <span className="font-black text-slate-900">₹{sub.price}</span>
                        <button
                          onClick={() => {
                            setEditingSubService({ catId: cat.id, sub });
                            setNewPrice(sub.price);
                          }}
                          className="p-1.5 text-blue-600 hover:bg-blue-50 rounded-lg"
                        >
                          <Edit className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* TAB B: PRICING & RATE CARD MANAGER */}
      {activeTab === 'pricing' && (
        <div className="space-y-4">
          <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
            <div className="relative">
              <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                placeholder="Search pricing rate card by category or sub-service..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
              />
            </div>
          </div>

          <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
                  <tr>
                    <th className="p-4">Category</th>
                    <th className="p-4">Sub-Service Title</th>
                    <th className="p-4">Pricing Type</th>
                    <th className="p-4">Standard Rate</th>
                    <th className="p-4">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                  {store.categories.flatMap(c =>
                    c.subServices
                      .filter(s => s.title.toLowerCase().includes(search.toLowerCase()) || c.name.toLowerCase().includes(search.toLowerCase()))
                      .map(s => (
                        <tr key={s.id} className="hover:bg-slate-50/80 transition-colors">
                          <td className="p-4 font-bold text-slate-900">{c.name}</td>
                          <td className="p-4 font-extrabold text-blue-600">{s.title}</td>
                          <td className="p-4">
                            <span className="uppercase font-bold text-[10px] bg-slate-100 text-slate-700 px-2.5 py-1 rounded-md">
                              {s.pricingType}
                            </span>
                          </td>
                          <td className="p-4 font-black text-slate-900 text-sm">₹{s.price}</td>
                          <td className="p-4">
                            <button
                              onClick={() => {
                                setEditingSubService({ catId: c.id, sub: s });
                                setNewPrice(s.price);
                              }}
                              className="px-3.5 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white rounded-lg font-bold text-xs"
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
        </div>
      )}

      {/* Edit Sub-Service Price Modal */}
      {editingSubService && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl border border-slate-100">
            <h3 className="text-lg font-black text-slate-900">Update Sub-Service Rate: {editingSubService.sub.title}</h3>

            <div>
              <label className="block text-xs font-bold text-slate-700 mb-1.5 uppercase">
                Standard Price (₹)
              </label>
              <input
                type="number"
                value={newPrice}
                onChange={(e) => setNewPrice(Number(e.target.value))}
                className="w-full p-3 rounded-xl border border-slate-200 text-sm font-bold focus:outline-none focus:ring-2 focus:ring-blue-600"
              />
            </div>

            <p className="text-[11px] text-slate-500 italic">
              Note: Changing current rate cards will apply to new customer bookings. Existing historical booking pricing remains preserved.
            </p>

            <div className="flex items-center justify-end gap-3 pt-2">
              <button onClick={() => setEditingSubService(null)} className="px-4 py-2 text-xs font-bold text-slate-600 hover:bg-slate-100 rounded-xl">
                Cancel
              </button>
              <button onClick={handleUpdatePrice} className="px-5 py-2 text-xs font-bold bg-blue-600 hover:bg-blue-700 text-white rounded-xl shadow-md">
                Save Price
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Add Category Modal */}
      {showAddCat && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl border border-slate-100">
            <h3 className="text-lg font-black text-slate-900">Add New Service Category</h3>

            <div className="space-y-3">
              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1 uppercase">Category Name</label>
                <input
                  type="text"
                  value={catName}
                  onChange={(e) => setCatName(e.target.value)}
                  placeholder="e.g. Solar & Energy Repair"
                  className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-700 mb-1 uppercase">Description</label>
                <textarea
                  value={catDesc}
                  onChange={(e) => setCatDesc(e.target.value)}
                  placeholder="Short service description..."
                  rows={2}
                  className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold"
                />
              </div>
            </div>

            <div className="flex items-center justify-end gap-3 pt-2">
              <button onClick={() => setShowAddCat(false)} className="px-4 py-2 text-xs font-bold text-slate-600 hover:bg-slate-100 rounded-xl">
                Cancel
              </button>
              <button onClick={handleAddCategory} className="px-5 py-2 text-xs font-bold bg-blue-600 hover:bg-blue-700 text-white rounded-xl shadow-md">
                Add Category
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
