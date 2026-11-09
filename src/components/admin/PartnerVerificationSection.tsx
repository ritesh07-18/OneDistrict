import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { Search, ShieldCheck, CheckCircle, XCircle, AlertTriangle, FileText, User, Phone, MapPin, Eye, Loader2 } from 'lucide-react';

export const PartnerVerificationSection: React.FC = () => {
  const [applications, setApplications] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [tab, setTab] = useState<'pending' | 'approved' | 'rejected' | 'all'>('pending');
  const [search, setSearch] = useState('');
  const [selectedPartner, setSelectedPartner] = useState<any | null>(null);
  const [notes, setNotes] = useState('');
  const [updating, setUpdating] = useState(false);

  useEffect(() => {
    fetchApplications();
  }, []);

  const fetchApplications = async () => {
    setLoading(true);
    try {
      // 1. Try calling canonical RPC
      const { data: rpcData, error: rpcErr } = await supabase.rpc('admin_list_service_partner_applications', { p_filter: 'all' });

      if (!rpcErr && rpcData && Array.isArray(rpcData) && rpcData.length > 0) {
        setApplications(rpcData);
        return;
      }

      // 2. Direct fallback query on service_partners
      const { data: spData } = await supabase
        .from('service_partners')
        .select('*')
        .order('created_at', { ascending: false });

      setApplications(spData || []);
    } catch (e) {
      console.error('Failed to load applications:', e);
    } finally {
      setLoading(false);
    }
  };

  const reviewPartner = async (partnerId: number, action: 'approve' | 'reject' | 'request_changes') => {
    setUpdating(true);
    try {
      // Try RPC first
      const { error: rpcErr } = await supabase.rpc('admin_review_service_partner_application', {
        p_application_id: partnerId,
        p_action: action,
        p_notes: notes || 'Admin review completed.',
      });

      if (rpcErr) {
        // Fallback table update
        const statusVal = action === 'approve' ? 'approved' : action === 'reject' ? 'rejected' : 'changes_requested';
        await supabase
          .from('service_partners')
          .update({
            verification_status: statusVal,
            is_verified: action === 'approve',
            rejection_reason: action === 'reject' ? notes : null,
            reviewed_at: new Date().toISOString(),
          })
          .eq('id', partnerId);
      }

      alert(`Partner application successfully ${action.toUpperCase()}D.`);
      setSelectedPartner(null);
      setNotes('');
      fetchApplications();
    } catch (e: any) {
      alert(`Review action failed: ${e.message}`);
    } finally {
      setUpdating(false);
    }
  };

  const filteredApps = applications.filter(a => {
    const status = (a.verification_status || 'pending_review').toLowerCase();
    const isVerified = a.is_verified === true;

    if (tab === 'pending' && status !== 'pending_review' && status !== 'submitted' && status !== 'incomplete') return false;
    if (tab === 'approved' && status !== 'approved' && !isVerified) return false;
    if (tab === 'rejected' && status !== 'rejected') return false;

    const q = search.toLowerCase();
    const name = (a.full_name || a.name || '').toLowerCase();
    const phone = (a.phone || '').toLowerCase();
    return name.includes(q) || phone.includes(q);
  });

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-black text-slate-900">Partner Registration & Verification Portal</h2>
        <p className="text-xs font-medium text-slate-500">Review onboarding requests and manage service professional verification status</p>
      </div>

      {/* Tabs */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap gap-2">
        <button
          onClick={() => setTab('pending')}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all ${
            tab === 'pending' ? 'bg-amber-500 text-white shadow-md shadow-amber-500/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Pending Review ({applications.filter(a => (a.verification_status || 'pending_review') === 'pending_review').length})
        </button>
        <button
          onClick={() => setTab('approved')}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all ${
            tab === 'approved' ? 'bg-emerald-600 text-white shadow-md shadow-emerald-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Verified Partners ({applications.filter(a => a.verification_status === 'approved' || a.is_verified).length})
        </button>
        <button
          onClick={() => setTab('rejected')}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all ${
            tab === 'rejected' ? 'bg-red-600 text-white shadow-md shadow-red-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Rejected ({applications.filter(a => a.verification_status === 'rejected').length})
        </button>
        <button
          onClick={() => setTab('all')}
          className={`px-4 py-2 rounded-xl text-xs font-bold transition-all ${
            tab === 'all' ? 'bg-blue-600 text-white shadow-md shadow-blue-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          All Applications ({applications.length})
        </button>
      </div>

      {/* Search Bar */}
      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search partners by name or phone..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
      </div>

      {/* Applications List */}
      {loading ? (
        <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
          <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
          <span className="font-semibold text-sm">Fetching Applications...</span>
        </div>
      ) : filteredApps.length === 0 ? (
        <div className="bg-white p-12 rounded-2xl border border-slate-200/80 text-center">
          <ShieldCheck className="w-12 h-12 text-slate-300 mx-auto mb-3" />
          <p className="text-sm font-bold text-slate-700">No applications match your filter.</p>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase">
                <tr>
                  <th className="p-4">Partner Name</th>
                  <th className="p-4">Mobile</th>
                  <th className="p-4">Category</th>
                  <th className="p-4">District / City</th>
                  <th className="p-4">Verification Status</th>
                  <th className="p-4">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {filteredApps.map((a) => (
                  <tr key={a.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-bold text-slate-900">{a.full_name || a.name || 'Service Partner'}</td>
                    <td className="p-4">{a.phone || '-'}</td>
                    <td className="p-4">
                      <span className="uppercase font-extrabold text-[10px] bg-blue-50 text-blue-700 px-2.5 py-1 rounded-md">
                        {a.category || 'General'}
                      </span>
                    </td>
                    <td className="p-4">{a.district || a.city || 'Balrampur Sadar'}</td>
                    <td className="p-4">
                      <span className={`capitalize font-bold text-[10px] px-2.5 py-1 rounded-full ${
                        a.verification_status === 'approved' || a.is_verified
                          ? 'bg-emerald-100 text-emerald-800'
                          : a.verification_status === 'rejected'
                          ? 'bg-red-100 text-red-800'
                          : 'bg-amber-100 text-amber-800'
                      }`}>
                        {a.verification_status || 'Pending Review'}
                      </span>
                    </td>
                    <td className="p-4">
                      <button
                        onClick={() => setSelectedPartner(a)}
                        className="px-3.5 py-1.5 bg-blue-600 hover:bg-blue-700 text-white rounded-lg font-bold transition-all text-xs flex items-center gap-1.5"
                      >
                        <Eye className="w-3.5 h-3.5" />
                        <span>Review Documents</span>
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Review Modal */}
      {selectedPartner && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-xl w-full p-6 space-y-5 shadow-2xl border border-slate-100 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between border-b pb-3">
              <h3 className="text-lg font-black text-slate-900">Partner Details & Documents</h3>
              <button onClick={() => setSelectedPartner(null)} className="text-slate-400 hover:text-slate-600 font-bold">✕</button>
            </div>

            <div className="space-y-3 text-xs bg-slate-50 p-4 rounded-xl border border-slate-200">
              <p><strong className="text-slate-900">Full Name:</strong> {selectedPartner.full_name || selectedPartner.name}</p>
              <p><strong className="text-slate-900">Phone:</strong> {selectedPartner.phone}</p>
              <p><strong className="text-slate-900">Category:</strong> {selectedPartner.category}</p>
              <p><strong className="text-slate-900">Experience:</strong> {selectedPartner.experience_years || 1} Years</p>
              <p><strong className="text-slate-900">Address:</strong> {selectedPartner.address || selectedPartner.district || 'Balrampur'}</p>
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-700 mb-1.5 uppercase">
                Admin Feedback / Notes
              </label>
              <textarea
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
                placeholder="Enter feedback or reason for rejection..."
                rows={2}
                className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
              />
            </div>

            <div className="flex flex-wrap items-center justify-end gap-2 pt-2">
              <button
                onClick={() => reviewPartner(selectedPartner.id, 'reject')}
                disabled={updating}
                className="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-xl font-bold text-xs"
              >
                Reject
              </button>
              <button
                onClick={() => reviewPartner(selectedPartner.id, 'request_changes')}
                disabled={updating}
                className="px-4 py-2 bg-amber-600 hover:bg-amber-700 text-white rounded-xl font-bold text-xs"
              >
                Request Corrections
              </button>
              <button
                onClick={() => reviewPartner(selectedPartner.id, 'approve')}
                disabled={updating}
                className="px-5 py-2 bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl font-bold text-xs shadow-md shadow-emerald-600/20"
              >
                Approve & Verify
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
