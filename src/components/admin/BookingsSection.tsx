import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { Search, Filter, Calendar, User, Phone, MapPin, CheckCircle, Clock, AlertCircle, Loader2 } from 'lucide-react';

export const BookingsSection: React.FC = () => {
  const [bookings, setBookings] = useState<any[]>([]);
  const [partners, setPartners] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [selectedBooking, setSelectedBooking] = useState<any | null>(null);
  const [assignPartnerId, setAssignPartnerId] = useState('');
  const [updating, setUpdating] = useState(false);

  useEffect(() => {
    fetchData();
  }, []);

  const fetchData = async () => {
    setLoading(true);
    try {
      // 1. Fetch Bookings
      const { data: bData } = await supabase
        .from('bookings')
        .select('*')
        .order('created_at', { ascending: false });

      setBookings(bData || []);

      // 2. Fetch Active/Verified Partners for Assignment
      const { data: pData } = await supabase
        .from('service_partners')
        .select('id, full_name, phone, category')
        .or('verification_status.eq.approved,is_verified.eq.true');

      setPartners(pData || []);
    } catch (e) {
      console.error('Error fetching bookings:', e);
    } finally {
      setLoading(false);
    }
  };

  const handleAssignPartner = async () => {
    if (!selectedBooking || !assignPartnerId) return;
    setUpdating(true);
    try {
      const selectedP = partners.find(p => String(p.id) === String(assignPartnerId));

      const { error } = await supabase
        .from('bookings')
        .update({
          assigned_partner_id: assignPartnerId,
          assigned_partner_name: selectedP?.full_name || 'Assigned Partner',
          assigned_partner_phone: selectedP?.phone || '',
          status: 'assigned',
        })
        .eq('id', selectedBooking.id);

      if (error) throw error;

      alert('Partner assigned successfully!');
      setSelectedBooking(null);
      fetchData();
    } catch (err: any) {
      alert(`Assignment failed: ${err.message}`);
    } finally {
      setUpdating(false);
    }
  };

  const filteredBookings = bookings.filter(b => {
    const q = search.toLowerCase();
    const matchesSearch =
      (b.service_title || b.service_name || '').toLowerCase().includes(q) ||
      (b.customer_name || '').toLowerCase().includes(q) ||
      (b.customer_phone || '').toLowerCase().includes(q) ||
      (String(b.id)).toLowerCase().includes(q);

    const matchesStatus = statusFilter === 'all' || b.status === statusFilter;
    return matchesSearch && matchesStatus;
  });

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h2 className="text-xl font-black text-slate-900">Service Bookings Management</h2>
          <p className="text-xs font-medium text-slate-500">Monitor and assign customer booking requests across Balrampur</p>
        </div>
      </div>

      {/* Filter Toolbar */}
      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[240px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search by ID, customer name, or service..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>

        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="px-3.5 py-2 rounded-xl border border-slate-200 text-xs font-bold text-slate-700 bg-white focus:outline-none focus:ring-2 focus:ring-blue-600"
        >
          <option value="all">All Booking Statuses</option>
          <option value="pending">Pending Approval</option>
          <option value="assigned">Assigned</option>
          <option value="in_progress">In Progress</option>
          <option value="completed">Completed</option>
          <option value="cancelled">Cancelled</option>
        </select>
      </div>

      {/* Bookings Data Table */}
      {loading ? (
        <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
          <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
          <span className="font-semibold text-sm">Loading Bookings...</span>
        </div>
      ) : filteredBookings.length === 0 ? (
        <div className="bg-white p-12 rounded-2xl border border-slate-200/80 text-center">
          <Clock className="w-12 h-12 text-slate-300 mx-auto mb-3" />
          <p className="text-sm font-bold text-slate-700">No bookings match your current filter.</p>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
                <tr>
                  <th className="p-4">Booking ID</th>
                  <th className="p-4">Service Details</th>
                  <th className="p-4">Customer</th>
                  <th className="p-4">Assigned Partner</th>
                  <th className="p-4">Status</th>
                  <th className="p-4">Amount</th>
                  <th className="p-4">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {filteredBookings.map((b) => (
                  <tr key={b.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-extrabold text-blue-600">#{String(b.id).slice(0, 8)}</td>
                    <td className="p-4 font-bold text-slate-900">{b.service_title || b.service_name || 'Home Repair Service'}</td>
                    <td className="p-4">
                      <div>
                        <p className="font-bold text-slate-900">{b.customer_name || 'Customer'}</p>
                        <p className="text-[11px] text-slate-500">{b.customer_phone || '-'}</p>
                      </div>
                    </td>
                    <td className="p-4">
                      {b.assigned_partner_name ? (
                        <span className="font-semibold text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-md">
                          {b.assigned_partner_name}
                        </span>
                      ) : (
                        <span className="text-amber-600 font-semibold bg-amber-50 px-2.5 py-1 rounded-md">
                          Unassigned
                        </span>
                      )}
                    </td>
                    <td className="p-4">
                      <span className="capitalize font-bold text-[11px] px-2.5 py-1 rounded-full bg-slate-100 text-slate-700">
                        {b.status || 'pending'}
                      </span>
                    </td>
                    <td className="p-4 font-extrabold text-slate-900">₹{b.total_amount || b.price || 0}</td>
                    <td className="p-4">
                      <button
                        onClick={() => {
                          setSelectedBooking(b);
                          setAssignPartnerId(b.assigned_partner_id || '');
                        }}
                        className="px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white rounded-lg font-bold transition-all text-xs"
                      >
                        Manage
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Assignment / Details Modal */}
      {selectedBooking && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-lg w-full p-6 space-y-5 shadow-2xl border border-slate-100">
            <h3 className="text-lg font-black text-slate-900">Manage Booking #{String(selectedBooking.id).slice(0, 8)}</h3>

            <div className="space-y-2 text-xs bg-slate-50 p-4 rounded-xl border border-slate-200">
              <p><strong className="text-slate-900">Service:</strong> {selectedBooking.service_title || selectedBooking.service_name}</p>
              <p><strong className="text-slate-900">Customer:</strong> {selectedBooking.customer_name} ({selectedBooking.customer_phone})</p>
              <p><strong className="text-slate-900">Address:</strong> {selectedBooking.address || selectedBooking.location || 'Balrampur Sadar'}</p>
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-700 mb-1.5 uppercase">
                Assign Verified Service Partner
              </label>
              <select
                value={assignPartnerId}
                onChange={(e) => setAssignPartnerId(e.target.value)}
                className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
              >
                <option value="">-- Select Approved Partner --</option>
                {partners.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.full_name} ({p.phone}) - {p.category}
                  </option>
                ))}
              </select>
            </div>

            <div className="flex items-center justify-end gap-3 pt-2">
              <button
                onClick={() => setSelectedBooking(null)}
                className="px-4 py-2.5 text-xs font-bold text-slate-600 hover:bg-slate-100 rounded-xl"
              >
                Cancel
              </button>
              <button
                onClick={handleAssignPartner}
                disabled={updating}
                className="px-5 py-2.5 text-xs font-bold bg-blue-600 hover:bg-blue-700 text-white rounded-xl shadow-md shadow-blue-600/20"
              >
                {updating ? 'Updating...' : 'Save Assignment'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
