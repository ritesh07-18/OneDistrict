import React, { useEffect, useState } from 'react';
import { supabase } from '../../lib/supabaseClient';
import { MessageSquare, PhoneCall, CheckCircle, Clock, Search, Loader2 } from 'lucide-react';

export const SupportComplaintsSection: React.FC = () => {
  const [tickets, setTickets] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchTickets();
  }, []);

  const fetchTickets = async () => {
    setLoading(true);
    try {
      // Query support_tickets or contact_events
      const { data } = await supabase
        .from('contact_events')
        .select('*')
        .order('created_at', { ascending: false });

      setTickets(data || []);
    } catch (e) {
      console.error('Error fetching support tickets:', e);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-black text-slate-900">Support & Customer Service Inbox</h2>
        <p className="text-xs font-medium text-slate-500">Customer inquiries, call requests, and grievance resolutions</p>
      </div>

      {loading ? (
        <div className="flex items-center justify-center p-12 text-slate-500 gap-3">
          <Loader2 className="w-6 h-6 animate-spin text-blue-600" />
          <span className="font-semibold text-sm">Loading Live Support Requests...</span>
        </div>
      ) : tickets.length === 0 ? (
        <div className="bg-white p-12 rounded-2xl border border-slate-200/80 text-center">
          <MessageSquare className="w-12 h-12 text-slate-300 mx-auto mb-3" />
          <p className="text-sm font-bold text-slate-700">No active support tickets or complaints recorded.</p>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase">
                <tr>
                  <th className="p-4">Event ID</th>
                  <th className="p-4">Customer</th>
                  <th className="p-4">Action Type</th>
                  <th className="p-4">Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
                {tickets.map((t) => (
                  <tr key={t.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-bold text-blue-600">#SUP-{String(t.id).slice(0, 8)}</td>
                    <td className="p-4 font-bold text-slate-900">{t.user_id || 'App Resident'}</td>
                    <td className="p-4">
                      <span className="uppercase font-bold text-[10px] bg-blue-50 text-blue-700 px-2.5 py-1 rounded-md">
                        {t.event_type || 'Call Request'}
                      </span>
                    </td>
                    <td className="p-4 text-slate-500">
                      {t.created_at ? new Date(t.created_at).toLocaleString() : 'Recent'}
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
