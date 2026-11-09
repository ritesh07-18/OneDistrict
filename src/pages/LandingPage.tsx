import React from 'react';
import {
  Smartphone,
  ShieldCheck,
  Clock,
  MapPin,
  CheckCircle2,
  Star,
  ArrowRight,
  Zap,
  Droplet,
  Hammer,
  Shield,
  Sparkles,
  Camera,
  Wind,
  Palette,
  Home,
  User,
  Heart,
  ChevronDown
} from 'lucide-react';

export const LandingPage: React.FC = () => {
  const PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=com.onedistrict.india";

  const categories = [
    { name: 'Electrician Services', icon: Zap, desc: 'Switchboard, wiring, fans, inverters & MCB repairs' },
    { name: 'Plumbing Services', icon: Droplet, desc: 'Tap leak repair, pipe fitting & water tank cleaning' },
    { name: 'Carpentry Services', icon: Hammer, desc: 'Door locks, furniture repair & cabinet fitting' },
    { name: 'RO & Water Purifier', icon: Shield, desc: 'RO servicing, filter replacement & wall mounting' },
    { name: "Women's Salon & Beauty", icon: Sparkles, desc: 'Facial, waxing, manicure & hair spa at home' },
    { name: 'Makeup Services', icon: Sparkles, desc: 'Party glam, bridal & engagement makeup experts' },
    { name: 'CCTV & Security', icon: Camera, desc: 'CCTV installation, DVR setup & wiring repair' },
    { name: 'AC & Appliance Repair', icon: Wind, desc: 'AC jet service, gas refill, fridge & washing machine' },
    { name: 'Home Cleaning', icon: Sparkles, desc: 'Deep house cleaning, sofa shampooing & bathroom sanitization' },
    { name: 'Home Painting', icon: Palette, desc: 'Interior wall painting, accent texture & waterproofing' },
    { name: 'Home Improvement', icon: Home, desc: 'Tile grouting, kitchen cabinets & ceiling repairs' },
    { name: "Men's Grooming", icon: User, desc: 'Haircut, beard styling & de-tan facials at home' },
    { name: 'Massage & Spa', icon: Heart, desc: 'Aroma oil massage & deep tissue stress therapy' },
  ];

  const benefits = [
    { title: 'Verified Professionals', desc: 'Aadhaar & document verified local experts for safe doorstep service.', icon: ShieldCheck },
    { title: 'Transparent Pricing', desc: 'Standardized rate cards with zero hidden inspection fees.', icon: Clock },
    { title: 'Local District Coverage', desc: 'Prompt doorstep coverage across Balrampur Sadar, Tulsipur & Utraula.', icon: MapPin },
    { title: 'Convenient Booking', desc: 'Instant booking with live partner assignment in minutes.', icon: CheckCircle2 },
  ];

  const steps = [
    { num: '01', title: 'Choose a Service', desc: 'Select from 13+ verified local service categories on OneDistrict app.' },
    { num: '02', title: 'Book a Professional', desc: 'Pick your preferred date and convenient time slot.' },
    { num: '03', title: 'Get Service Completed', desc: 'Sit back while an approved local partner handles your job.' },
  ];

  const scrollToServices = () => {
    document.getElementById('services-section')?.scrollIntoView({ behavior: 'smooth' });
  };

  return (
    <div className="min-h-screen bg-[#F7F9FC] text-slate-900 font-sans selection:bg-blue-100 selection:text-blue-900">
      {/* 2.1 Navigation Header */}
      <header className="bg-white border-b border-slate-200/80 sticky top-0 z-50 backdrop-blur-md bg-white/90">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 py-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-[#0B2463] flex items-center justify-center text-white shadow-md shadow-blue-900/20">
              <span className="font-black text-xl tracking-wider">1D</span>
            </div>
            <div>
              <span className="font-black text-2xl tracking-tight text-[#0B2463] block leading-none">
                OneDistrict
              </span>
              <span className="text-[10px] font-extrabold text-[#FF7900] tracking-wider uppercase block mt-0.5">
                BALRAMPUR DISTRICT
              </span>
            </div>
          </div>

          <a
            href={PLAY_STORE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-[#2563EB] hover:bg-blue-700 text-white text-xs font-bold shadow-md shadow-blue-600/20 transition-all"
          >
            <Smartphone className="w-4 h-4" />
            <span>Get Mobile App</span>
          </a>
        </div>
      </header>

      {/* 2.2 Hero Section */}
      <section className="relative overflow-hidden pt-12 sm:pt-20 pb-16 sm:pb-24 bg-gradient-to-b from-white to-[#F7F9FC]">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 grid grid-cols-1 lg:grid-cols-12 gap-12 items-center">
          <div className="lg:col-span-7 text-center lg:text-left space-y-6">
            <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-orange-50 border border-orange-200 text-[#FF7900] text-xs font-bold">
              <Star className="w-3.5 h-3.5 fill-[#FF7900]" />
              <span>Your District. Your Services. One App.</span>
            </div>

            <h1 className="text-4xl sm:text-6xl font-black tracking-tight text-slate-900 leading-[1.1]">
              OneDistrict
            </h1>

            <p className="text-2xl sm:text-3xl font-black text-[#0B2463] tracking-tight">
              "Har Samasya Ka Ek Samadhan"
            </p>

            <p className="text-base sm:text-lg text-slate-600 font-medium max-w-2xl leading-relaxed">
              Discover and book trusted local services in your district. Find verified professionals for everyday needs, right at your fingertips.
            </p>

            <div className="flex flex-col sm:flex-row items-center justify-center lg:justify-start gap-4 pt-2">
              <a
                href={PLAY_STORE_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="w-full sm:w-auto inline-flex items-center justify-center gap-3 px-8 py-4 rounded-xl bg-[#2563EB] hover:bg-blue-700 text-white font-extrabold text-sm shadow-xl shadow-blue-600/25 transition-all transform hover:-translate-y-0.5"
              >
                <Smartphone className="w-5 h-5" />
                <span>Download OneDistrict App</span>
                <ArrowRight className="w-4 h-4" />
              </a>

              <button
                onClick={scrollToServices}
                className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-6 py-4 rounded-xl bg-white border border-slate-200 text-slate-700 hover:bg-slate-50 font-bold text-sm transition-all"
              >
                <span>Explore Our Services</span>
                <ChevronDown className="w-4 h-4" />
              </button>
            </div>
          </div>

          {/* Illustrative Mobile App Mockup */}
          <div className="lg:col-span-5 flex justify-center">
            <div className="relative w-full max-w-[320px] bg-slate-900 p-4 rounded-[40px] shadow-2xl border-4 border-slate-800">
              <div className="bg-[#0B2463] rounded-[30px] p-5 text-white space-y-4">
                <div className="flex items-center justify-between border-b border-white/10 pb-3">
                  <div>
                    <p className="font-black text-sm">OneDistrict App</p>
                    <p className="text-[10px] text-blue-200 font-semibold">Balrampur Sadar</p>
                  </div>
                  <span className="px-2 py-0.5 rounded-full bg-emerald-500 text-[9px] font-black text-white">LIVE</span>
                </div>

                <div className="bg-white/10 backdrop-blur-md p-3 rounded-xl border border-white/10 space-y-1">
                  <p className="text-[10px] uppercase font-bold text-[#FF7900]">POPULAR SERVICE</p>
                  <p className="text-xs font-bold">Split AC Jet Servicing</p>
                  <p className="text-[11px] font-extrabold text-emerald-400">₹599 • Verified Partner</p>
                </div>

                <div className="grid grid-cols-2 gap-2 text-center text-[10px] font-bold">
                  <div className="bg-white text-slate-900 p-2.5 rounded-xl">⚡ Electrician</div>
                  <div className="bg-white text-slate-900 p-2.5 rounded-xl">💧 Plumbing</div>
                  <div className="bg-white text-slate-900 p-2.5 rounded-xl">🔨 Carpentry</div>
                  <div className="bg-white text-slate-900 p-2.5 rounded-xl">✨ Cleaning</div>
                </div>

                <div className="w-full py-2.5 bg-[#FF7900] text-center font-extrabold text-xs rounded-xl text-white">
                  Confirm Booking →
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* 2.3 Services Section */}
      <section id="services-section" className="py-16 sm:py-24 bg-white border-y border-slate-200/80">
        <div className="max-w-7xl mx-auto px-4 sm:px-6">
          <div className="text-center max-w-2xl mx-auto mb-16">
            <h2 className="text-3xl sm:text-4xl font-black text-slate-900 tracking-tight mb-3">
              Everything You Need, Right Here
            </h2>
            <p className="text-slate-600 font-medium text-sm sm:text-base">
              Explore 13+ specialized home service categories offered across Balrampur District.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {categories.map((cat, idx) => {
              const Icon = cat.icon;
              return (
                <div
                  key={idx}
                  className="p-6 rounded-2xl bg-[#F7F9FC] border border-slate-200/80 hover:border-blue-300 transition-all hover:shadow-lg hover:shadow-blue-500/5 group"
                >
                  <div className="w-12 h-12 rounded-xl bg-white border border-slate-200 text-[#0B2463] group-hover:bg-[#2563EB] group-hover:text-white flex items-center justify-center mb-4 transition-colors">
                    <Icon className="w-6 h-6" />
                  </div>
                  <h3 className="font-extrabold text-slate-900 text-base mb-1.5">{cat.name}</h3>
                  <p className="text-slate-500 text-xs leading-relaxed font-medium">{cat.desc}</p>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* 2.4 Why OneDistrict Section */}
      <section className="py-16 sm:py-24 bg-[#F7F9FC]">
        <div className="max-w-7xl mx-auto px-4 sm:px-6">
          <div className="text-center max-w-2xl mx-auto mb-16">
            <h2 className="text-3xl sm:text-4xl font-black text-slate-900 tracking-tight mb-3">
              Why District Residents Choose OneDistrict
            </h2>
            <p className="text-slate-600 font-medium text-sm">
              Built specifically for district doorstep needs with maximum trust and safety.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
            {benefits.map((b, idx) => {
              const Icon = b.icon;
              return (
                <div key={idx} className="p-6 rounded-2xl bg-white border border-slate-200/80 shadow-sm text-center">
                  <div className="w-12 h-12 rounded-2xl bg-blue-50 text-[#2563EB] flex items-center justify-center mx-auto mb-4">
                    <Icon className="w-6 h-6" />
                  </div>
                  <h3 className="font-extrabold text-slate-900 text-sm mb-2">{b.title}</h3>
                  <p className="text-slate-500 text-xs font-medium leading-relaxed">{b.desc}</p>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* 2.5 How It Works */}
      <section className="py-16 sm:py-24 bg-white border-t border-slate-200/80">
        <div className="max-w-7xl mx-auto px-4 sm:px-6">
          <div className="text-center max-w-2xl mx-auto mb-16">
            <h2 className="text-3xl sm:text-4xl font-black text-slate-900 tracking-tight mb-3">
              How OneDistrict Works
            </h2>
            <p className="text-slate-600 font-medium text-sm">Book verified doorstep service in 3 simple steps</p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            {steps.map((s, idx) => (
              <div key={idx} className="p-8 rounded-2xl bg-[#F7F9FC] border border-slate-200/80 relative">
                <span className="text-4xl font-black text-blue-200 block mb-4">{s.num}</span>
                <h3 className="font-extrabold text-slate-900 text-lg mb-2">{s.title}</h3>
                <p className="text-slate-500 text-xs font-medium leading-relaxed">{s.desc}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* 2.6 District Coverage */}
      <section className="py-16 sm:py-20 bg-[#0B2463] text-white">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 text-center space-y-8">
          <h2 className="text-3xl sm:text-4xl font-black tracking-tight">Active District Coverage</h2>
          <p className="text-blue-200 text-sm font-medium max-w-xl mx-auto">
            Providing verified doorstep home services across Balrampur district hubs.
          </p>

          <div className="flex flex-wrap justify-center gap-3">
            {['Balrampur Sadar', 'Tulsipur', 'Utraula', 'Civil Lines', 'Hospital Colony', 'Station Road'].map((loc, i) => (
              <span key={i} className="px-4 py-2 rounded-xl bg-white/10 border border-white/20 text-xs font-extrabold text-white">
                📍 {loc}
              </span>
            ))}
          </div>
        </div>
      </section>

      {/* 2.7 Final CTA and Footer */}
      <footer className="bg-white border-t border-slate-200">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 py-12 flex flex-col sm:flex-row items-center justify-between gap-6">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-[#0B2463] flex items-center justify-center text-white font-black text-xl">
              1D
            </div>
            <div>
              <span className="font-black text-xl text-[#0B2463] block leading-none">OneDistrict</span>
              <span className="text-[10px] font-bold text-slate-400">Har Samasya Ka Ek Samadhan</span>
            </div>
          </div>

          <div className="flex flex-wrap items-center justify-center gap-6 text-xs font-bold text-slate-600">
            <a href={PLAY_STORE_URL} target="_blank" rel="noopener noreferrer" className="hover:text-blue-600 transition-colors">
              Google Play App
            </a>
            <a href="/admin" className="hover:text-blue-600 transition-colors">
              Admin Operations Portal
            </a>
          </div>

          <p className="text-xs font-medium text-slate-400">
            © {new Date().getFullYear()} OneDistrict. All rights reserved.
          </p>
        </div>
      </footer>
    </div>
  );
};
