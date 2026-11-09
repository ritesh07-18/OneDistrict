import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { SupportTicket } from '../../types';
import { MessageSquare, CheckCircle, Clock, Search, X, Send, AlertTriangle } from 'lucide-react';

export const SupportView: React.FC = () => {
  const store = useDataStore();
  const [selectedTicket, setSelectedTicket] = useState<SupportTicket | null>(null);
  const [replyText, setReplyText] = useState('');
  const [internalNote, setInternalNote] = useState('');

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
    alert('Support reply sent to customer!');
  };

  const handleResolve = () => {
    if (!selectedTicket) return;
    selectedTicket.status = 'resolved';
    alert(`Ticket #${selectedTicket.ticketNo} marked as RESOLVED`);
    setSelectedTicket(null);
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">Support & Grievance Inbox</h1>
        <p className="text-xs font-medium text-slate-400">
          Customer support tickets, call requests, and issue resolution thread
        </p>
      </div>

      <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-3.5">Ticket No</th>
                <th className="p-3.5">Customer Name</th>
                <th className="p-3.5">Issue Category</th>
                <th className="p-3.5">Priority</th>
                <th className="p-3.5">Assigned Admin</th>
                <th className="p-3.5">Status</th>
                <th className="p-3.5">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
              {store.tickets.map((t) => (
                <tr key={t.id} className="hover:bg-[#17243A]/60 transition-colors">
                  <td className="p-3.5 font-black text-[#3478F6]">{t.ticketNo}</td>
                  <td className="p-3.5 font-bold text-white">{t.customerName} ({t.customerPhone})</td>
                  <td className="p-3.5 font-semibold text-slate-300">{t.issueCategory}</td>
                  <td className="p-3.5">
                    <span className="uppercase font-extrabold text-[10px] bg-amber-500/20 text-amber-400 border border-amber-500/30 px-2.5 py-1 rounded-md">
                      {t.priority}
                    </span>
                  </td>
                  <td className="p-3.5 text-slate-400">{t.assignedAdmin || 'Neha Support'}</td>
                  <td className="p-3.5">
                    <span className="capitalize font-bold text-[10px] bg-blue-500/20 text-blue-400 border border-blue-500/30 px-2.5 py-1 rounded-full">
                      {t.status}
                    </span>
                  </td>
                  <td className="p-3.5">
                    <button
                      onClick={() => setSelectedTicket(t)}
                      className="px-3.5 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold rounded-lg text-xs"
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

      {/* Ticket Detail Side Drawer */}
      {selectedTicket && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-[#111C30] border-l border-[#26354B] w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6 flex flex-col justify-between text-white">
            <div className="space-y-6">
              <div className="flex items-center justify-between border-b border-[#26354B] pb-4">
                <div>
                  <span className="text-[10px] font-extrabold text-[#3478F6] uppercase">Support Inbox</span>
                  <h2 className="text-xl font-black text-white">{selectedTicket.ticketNo}</h2>
                </div>
                <button onClick={() => setSelectedTicket(null)} className="p-2 rounded-xl text-slate-400 hover:text-white">
                  <X className="w-5 h-5" />
                </button>
              </div>

              <div className="p-4 rounded-2xl bg-[#17243A] border border-[#26354B] space-y-2 text-xs">
                <p><strong className="text-white">Customer:</strong> {selectedTicket.customerName} ({selectedTicket.customerPhone})</p>
                <p><strong className="text-white">Issue Category:</strong> {selectedTicket.issueCategory}</p>
                <p><strong className="text-white">Subject:</strong> {selectedTicket.subject}</p>
              </div>

              <div className="space-y-3">
                <h3 className="font-extrabold text-xs text-white uppercase">Conversation Thread</h3>
                <div className="space-y-2">
                  {selectedTicket.messages.map((m) => (
                    <div key={m.id} className={`p-3 rounded-xl text-xs ${m.sender === 'admin' ? 'bg-blue-500/10 border border-blue-500/20 text-blue-200 ml-6' : 'bg-[#17243A] border border-[#26354B] text-slate-200 mr-6'}`}>
                      <p className="font-bold uppercase text-[10px] text-slate-400 mb-1">{m.sender} • {m.timestamp}</p>
                      <p className="font-medium leading-relaxed">{m.message}</p>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <div className="pt-4 border-t border-[#26354B] space-y-3">
              <textarea
                value={replyText}
                onChange={(e) => setReplyText(e.target.value)}
                placeholder="Type admin response..."
                rows={2}
                className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
              />
              <div className="flex items-center gap-2">
                <button
                  onClick={handleSendReply}
                  className="flex-1 py-3 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-xl shadow-lg shadow-blue-600/20 flex items-center justify-center gap-2"
                >
                  <Send className="w-4 h-4" />
                  <span>Send Response</span>
                </button>
                <button
                  onClick={handleResolve}
                  className="px-4 py-3 bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-xs rounded-xl"
                >
                  Mark Resolved
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
