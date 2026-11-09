import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../data/store';
import { Sidebar } from '../components/layout/Sidebar';
import { TopBar } from '../components/layout/TopBar';

import { OverviewView } from '../features/overview/OverviewView';
import { BookingsView } from '../features/bookings/BookingsView';
import { VerificationView } from '../features/verification/VerificationView';
import { PartnersView } from '../features/partners/PartnersView';
import { CustomersView } from '../features/customers/CustomersView';
import { ServicesView } from '../features/services/ServicesView';
import { PaymentsView } from '../features/payments/PaymentsView';
import { SupportView } from '../features/support/SupportView';
import { AnalyticsView } from '../features/analytics/AnalyticsView';
import { HeatmapView } from '../features/heatmap/HeatmapView';
import { SettingsView } from '../features/settings/SettingsView';

export const AdminDashboard: React.FC = () => {
  const store = useDataStore();
  const [currentTab, setCurrentTab] = useState('overview');
  const [collapsed, setCollapsed] = useState(false);
  const [mobileSidebarOpen, setMobileSidebarOpen] = useState(false);

  const getPageTitle = (tab: string) => {
    switch (tab) {
      case 'overview': return 'Overview Command Centre';
      case 'bookings': return 'Booking Management Workspace';
      case 'verification': return 'Partner Verification Workspace';
      case 'partners': return 'Active Partner Directory';
      case 'customers': return 'Customer Directory';
      case 'pricing': return 'Service Category & Pricing Table';
      case 'payments': return 'Payments & Earnings Ledger';
      case 'support': return 'Support & Complaints Inbox';
      case 'analytics': return 'Operations Analytics';
      case 'heatmap': return 'Locality Demand & App Heatmaps';
      case 'settings': return 'System Settings & Role Permissions';
      default: return 'Central Operations';
    }
  };

  const handleSignOut = () => {
    const confirm = window.confirm('Are you sure you want to sign out of the Admin Portal?');
    if (confirm) {
      alert('Signed out of Central Operations Admin Portal.');
      window.location.href = '/';
    }
  };

  return (
    <div className="min-h-screen bg-[#080E1B] text-white flex selection:bg-blue-500 selection:text-white">
      {/* Sidebar Navigation */}
      <Sidebar
        currentTab={currentTab}
        onSelectTab={setCurrentTab}
        onSignOut={handleSignOut}
        collapsed={collapsed}
        onToggleCollapse={() => setCollapsed(!collapsed)}
        isOpenMobile={mobileSidebarOpen}
        onCloseMobile={() => setMobileSidebarOpen(false)}
        currentRole={store.currentRole}
        onChangeRole={(role) => LocalStore.setAdminRole(role)}
      />

      {/* Main Content Area */}
      <div className="flex-1 flex flex-col min-w-0">
        <TopBar
          onOpenMobileSidebar={() => setMobileSidebarOpen(true)}
          pageTitle={getPageTitle(currentTab)}
          onNavigateTab={setCurrentTab}
        />

        <main className="flex-1 p-4 sm:p-8 max-w-7xl w-full mx-auto">
          {currentTab === 'overview' && <OverviewView onNavigate={setCurrentTab} />}
          {currentTab === 'bookings' && <BookingsView />}
          {currentTab === 'verification' && <VerificationView />}
          {currentTab === 'partners' && <PartnersView />}
          {currentTab === 'customers' && <CustomersView />}
          {currentTab === 'pricing' && <ServicesView />}
          {currentTab === 'payments' && <PaymentsView />}
          {currentTab === 'support' && <SupportView />}
          {currentTab === 'analytics' && <AnalyticsView />}
          {currentTab === 'heatmap' && <HeatmapView />}
          {currentTab === 'settings' && <SettingsView />}
        </main>
      </div>
    </div>
  );
};
