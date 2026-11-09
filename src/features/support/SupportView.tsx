import React, { useState } from 'react';
import { useDataStore } from '../../data/store';
import { SupportTicket } from '../../types';
import { MessageSquare, CheckCircle, Clock, Search, X, Send } from 'lucide-react';

export const SupportView: React.FC = () => {
  const store = useDataStore();
  const [selectedTicket, setSelectedTicket] = useState<SupportTicket | null>(null);
  const [replyText, setReplyText] = useState('');

  const handleSendReply = () => {
    if (!selectedTicket || !replyText.trim()) return;
    selectedTicket.messages.push({
      id: `m-${Date.now()}`,
      sender: 'admin',
      message: replyText,
      timestamp: new Date().toLocaleString(),
    });
    selectedTicket.status = 'in_progress';
    setReplyText('');
    alert('Support reply dispatched to customer!');
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Support & Complaints Inbox</h1>
        <p className="text-xs font-medium text-slate-500">
          Live customer inquiries, ticket resolutions, and timing support
        </p>
      </div>

      <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-4">Ticket No</th>
                <th className="p-4">Customer Name</th>
                <th className="p-4">Issue Category</th>
                <th className="p-4">Priority</th>
                <th className="p-4">Status</th>
                <th className="p-4">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
              {store.tickets.map((t) => (
                <tr key={t.id} className="hover:bg-slate-50/80 transition-colors">
                  <td className="p-4 font-black text-blue-600">{t.ticketNo}</td>
                  <td className="p-4 font-bold text-slate-900">{t.customerName} ({t.customerPhone})</td>
                  <td className="p-4 font-bold text-slate-700">{t.issueCategory}</td>
                  <td className="p-4">
                    <span className="uppercase font-extrabold text-[10px] bg-amber-100 text-amber-800 px-2.5 py-1 rounded-md">
                      {t.priority}
                    </span>
                  </td>
                  <td className="p-4">
                    <span className="capitalize font-bold text-[10px] bg-blue-100 text-blue-800 px-2.5 py-1 rounded-full">
                      {t.status}
                    </span>
                  </td>
                  <td className="p-4">
                    <button
                      onClick={() => setSelectedTicket(t)}
                      className="px-3.5 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white rounded-lg font-bold text-xs"
                    >
                      Open Ticket
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Ticket Side Drawer */}
      {selectedTicket && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-white w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6 flex flex-col justify-between">
            <div className="space-y-6">
              <div className="flex items-center justify-between border-b pb-4">
                <div>
                  <span className="text-[10px] font-extrabold text-blue-600 uppercase">Support Ticket</span>
                  <h2 className="text-xl font-black text-slate-900">{selectedTicket.ticketNo}</h2>
                </div>
                <button onClick={() => setSelectedTicket(null)} className="p-2 rounded-xl text-slate-400 hover:text-slate-600">
                  <X className="w-5 h-5" />
                </button>
              </div>

              <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 text-xs space-y-1.5">
                <p><strong className="text-slate-900">Customer:</strong> {selectedTicket.customerName} ({selectedTicket.customerPhone})</p>
                <p><strong className="text-slate-900">Issue Category:</strong> {selectedTicket.issueCategory}</p>
                <p><strong className="text-slate-900">Subject:</strong> {selectedTicket.subject}</p>
              </div>

              <div className="space-y-3">
                <h3 className="font-extrabold text-xs text-slate-900 uppercase">Conversation Thread</h3>
                <div className="space-y-2">
                  {selectedTicket.messages.map((m) => (
                    <div key={m.id} className={`p-3 rounded-xl text-xs ${m.sender === 'admin' ? 'bg-blue-50 border border-blue-200 text-blue-900 ml-6' : 'bg-slate-50 border border-slate-200 text-slate-900 mr-6'}`}>
                      <p className="font-bold uppercase text-[10px] text-slate-500 mb-1">{m.sender} • {m.timestamp}</p>
                      <p className="font-medium leading-relaxed">{m.message}</p>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <div className="pt-4 border-t space-y-3">
              <textarea
                value={replyText}
                onChange={(e) => setReplyText(e.target.value)}
                placeholder="Type admin response..."
                rows={2}
                className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
              />
              <button
                onClick={handleSendReply}
                className="w-full py-3 bg-blue-600 hover:bg-blue-700 text-white font-bold text-xs rounded-xl shadow-md flex items-center justify-center gap-2"
              >
                <Send className="w-4 h-4" />
                <span>Dispatch Support Reply</span>
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
