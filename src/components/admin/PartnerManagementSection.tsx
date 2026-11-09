import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { Users, Search, Phone, ToggleLeft, ToggleRight, CheckCircle2, XCircle, ShieldCheck, Loader2 } from 'lucide-react';

export const PartnerManagementSection: React.FC = () => {
  const [partners, setPartners] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [updatingId, setUpdatingId] = useState<number | null>(null);

  useEffect(() => {
    fetchPartners();
  }, []);

  const fetchPartners = async () => {
    setLoading(true);
    try {
      const { data } = await supabase
        .from('service_partners')
        .select('*')
        .order('created_at', { ascending: false });

      setPartners(data || []);
    } catch (e) {
      console.error('Error fetching partners:', e);
    } finally {
      setLoading(false);
    }
  };

  const toggleActiveStatus = async (partnerId: number, currentActive: boolean) => {
    setUpdatingId(partnerId);
    try {
      const { error } = await supabase
        .from('service_partners')
        .update({ is_active: !currentActive })
        .eq('id', partnerId);

      if (error) throw error;
      fetchPartners();
    } catch (e: any) {
      alert(`Toggle failed: ${e.message}`);
    } finally {
      setUpdatingId(null);
    }
  };

  const filteredPartners = partners.filter(p => {
    const q = search.toLowerCase();
    return (
      (p.full_name || p.name || '').toLowerCase().includes(q) ||
      (p.phone || '').toLowerCase().includes(q) ||
      (p.category || '').toLowerCase().includes(q)
    );
  });

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-black text-slate-900">Partner Directory & Availability</h2>
        <p className="text-xs font-medium text-slate-500">Manage active service professionals, availability, and active status</p>
      </div>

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

      {loading ? (
        <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
          <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
          <span className="font-semibold text-sm">Loading Partner Directory...</span>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase">
                <tr>
                  <th className="p-4">Partner Name</th>
                  <th className="p-4">Phone</th>
                  <th className="p-4">Category</th>
                  <th className="p-4">District</th>
                  <th className="p-4">Verification</th>
                  <th className="p-4">Active / Online Access</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {filteredPartners.map((p) => {
                  const isVerified = p.verification_status === 'approved' || p.is_verified === true;
                  const isActive = p.is_active !== false;

                  return (
                    <tr key={p.id} className="hover:bg-slate-50/80 transition-colors">
                      <td className="p-4 font-bold text-slate-900">{p.full_name || p.name || 'Service Partner'}</td>
                      <td className="p-4">{p.phone || '-'}</td>
                      <td className="p-4">
                        <span className="uppercase font-extrabold text-[10px] bg-slate-100 text-slate-700 px-2.5 py-1 rounded-md">
                          {p.category || 'General'}
                        </span>
                      </td>
                      <td className="p-4">{p.district || p.city || 'Balrampur'}</td>
                      <td className="p-4">
                        {isVerified ? (
                          <span className="inline-flex items-center gap-1 font-bold text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-full text-[10px]">
                            <ShieldCheck className="w-3.5 h-3.5" />
                            <span>Verified</span>
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 font-bold text-amber-700 bg-amber-50 px-2.5 py-1 rounded-full text-[10px]">
                            <span>Pending</span>
                          </span>
                        )}
                      </td>
                      <td className="p-4">
                        <button
                          onClick={() => toggleActiveStatus(p.id, isActive)}
                          disabled={updatingId === p.id}
                          className={`inline-flex items-center gap-2 font-bold px-3 py-1.5 rounded-lg text-xs transition-all ${
                            isActive
                              ? 'bg-emerald-600 hover:bg-emerald-700 text-white'
                              : 'bg-slate-200 hover:bg-slate-300 text-slate-700'
                          }`}
                        >
                          {isActive ? <ToggleRight className="w-4 h-4" /> : <ToggleLeft className="w-4 h-4" />}
                          <span>{isActive ? 'Active' : 'Suspended'}</span>
                        </button>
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
