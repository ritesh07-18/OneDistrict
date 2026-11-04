import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';

class TestServiceCatalog {
  TestServiceCatalog._();

  /// Subcategories list per category
  static final Map<String, List<TestSubcategoryItem>> subcategories = {
    'Electrician': [
      TestSubcategoryItem(id: 'elec_sc1', name: 'Switch & Socket', categoryName: 'Electrician', icon: Icons.power_rounded),
      TestSubcategoryItem(id: 'elec_sc2', name: 'Fan Services', categoryName: 'Electrician', icon: Icons.mode_fan_off_rounded),
      TestSubcategoryItem(id: 'elec_sc3', name: 'Lighting Services', categoryName: 'Electrician', icon: Icons.lightbulb_outline_rounded),
      TestSubcategoryItem(id: 'elec_sc4', name: 'Wiring & Installation', categoryName: 'Electrician', icon: Icons.cable_rounded),
      TestSubcategoryItem(id: 'elec_sc5', name: 'MCB & Fuse Services', categoryName: 'Electrician', icon: Icons.electrical_services_rounded),
      TestSubcategoryItem(id: 'elec_sc6', name: 'Fault Repair', categoryName: 'Electrician', icon: Icons.report_problem_rounded),
      TestSubcategoryItem(id: 'elec_sc7', name: 'Inverter & Battery', categoryName: 'Electrician', icon: Icons.battery_charging_full_rounded),
      TestSubcategoryItem(id: 'elec_sc8', name: 'Doorbell & Accessories', categoryName: 'Electrician', icon: Icons.doorbell_rounded),
      TestSubcategoryItem(id: 'elec_sc9', name: 'Earthing & Safety', categoryName: 'Electrician', icon: Icons.shield_rounded),
      TestSubcategoryItem(id: 'elec_sc10', name: 'Electrical Inspection', categoryName: 'Electrician', icon: Icons.search_rounded),
    ],
    'Plumbing': [
      TestSubcategoryItem(id: 'plumb_sc1', name: 'Tap Repair & Replacement', categoryName: 'Plumbing', icon: Icons.water_drop_rounded),
      TestSubcategoryItem(id: 'plumb_sc2', name: 'Pipe Leakage Repair', categoryName: 'Plumbing', icon: Icons.plumbing_rounded),
      TestSubcategoryItem(id: 'plumb_sc3', name: 'Toilet & Flush Repair', categoryName: 'Plumbing', icon: Icons.wc_rounded),
      TestSubcategoryItem(id: 'plumb_sc4', name: 'Drainage & Blockage Cleaning', categoryName: 'Plumbing', icon: Icons.cleaning_services_rounded),
      TestSubcategoryItem(id: 'plumb_sc5', name: 'Shower & Washbasin Installation', categoryName: 'Plumbing', icon: Icons.shower_rounded),
      TestSubcategoryItem(id: 'plumb_sc6', name: 'Water Motor & Pump Repair', categoryName: 'Plumbing', icon: Icons.speed_rounded),
      TestSubcategoryItem(id: 'plumb_sc7', name: 'Water Tank Installation & Repair', categoryName: 'Plumbing', icon: Icons.water_damage_rounded),
      TestSubcategoryItem(id: 'plumb_sc8', name: 'New Plumbing Work', categoryName: 'Plumbing', icon: Icons.add_business_rounded),
      TestSubcategoryItem(id: 'plumb_sc9', name: 'Plumbing Inspection Visit', categoryName: 'Plumbing', icon: Icons.search_rounded),
    ],
    'Carpentry': [
      TestSubcategoryItem(id: 'carp_sc1', name: 'Furniture Repair', categoryName: 'Carpentry', icon: Icons.chair_rounded),
      TestSubcategoryItem(id: 'carp_sc2', name: 'Furniture Assembly', categoryName: 'Carpentry', icon: Icons.build_rounded),
      TestSubcategoryItem(id: 'carp_sc3', name: 'Door & Window', categoryName: 'Carpentry', icon: Icons.door_front_door_rounded),
      TestSubcategoryItem(id: 'carp_sc4', name: 'Lock & Hardware', categoryName: 'Carpentry', icon: Icons.lock_rounded),
      TestSubcategoryItem(id: 'carp_sc5', name: 'Cabinet & Wardrobe', categoryName: 'Carpentry', icon: Icons.kitchen_rounded),
      TestSubcategoryItem(id: 'carp_sc6', name: 'Bed & Sofa', categoryName: 'Carpentry', icon: Icons.bed_rounded),
      TestSubcategoryItem(id: 'carp_sc7', name: 'Shelf & Wall Mount', categoryName: 'Carpentry', icon: Icons.shelves),
      TestSubcategoryItem(id: 'carp_sc8', name: 'Modular Furniture', categoryName: 'Carpentry', icon: Icons.dashboard_customize_rounded),
      TestSubcategoryItem(id: 'carp_sc9', name: 'Custom Carpentry', categoryName: 'Carpentry', icon: Icons.design_services_rounded),
      TestSubcategoryItem(id: 'carp_sc10', name: 'Carpentry Inspection', categoryName: 'Carpentry', icon: Icons.search_rounded),
    ],
  };

  /// Complete Catalog Mapping
  static final Map<String, List<TestSubService>> catalog = {
    'Electrician': [
      TestSubService(
        id: 'elec_1',
        name: 'Switch & Socket Replacement',
        categoryName: 'Electrician',
        subcategoryName: 'Switch & Socket',
        imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&auto=format&fit=crop&q=80',
        description: 'Safe replacement of 6A/16A electrical switches, modular plates & sockets.',
        startingPrice: 149.0,
        unitLabel: 'per switch',
        pricingType: 'starting',
        whatsIncluded: ['Safety inspection', 'Mounting & wiring check', 'Post-service cleanup'],
        whatsExcluded: ['Switch/socket spare parts', 'Wall masonry repair'],
      ),
      TestSubService(
        id: 'elec_2',
        name: 'Ceiling Fan Installation',
        categoryName: 'Electrician',
        subcategoryName: 'Fan Services',
        imageUrl: 'https://images.unsplash.com/photo-1541123437800-1bb1317badc2?w=500&auto=format&fit=crop&q=80',
        description: 'Assembly and ceiling mounting of ceiling fans, wall fans or exhaust fans.',
        startingPrice: 199.0,
        unitLabel: 'per fan',
        whatsIncluded: ['Rod connection', 'Blade assembly & balancing', 'Regulator test'],
        whatsExcluded: ['Fan hook installation', 'Extra wiring above 2 meters'],
      ),
      TestSubService(
        id: 'elec_3',
        name: 'LED Light & Chandelier Fitting',
        categoryName: 'Electrician',
        subcategoryName: 'Lighting Services',
        imageUrl: 'https://images.unsplash.com/photo-1507473885765-e6ed057f782c?w=500&auto=format&fit=crop&q=80',
        description: 'Installation of tube lights, LED panel lights, chandeliers or fancy wall lamps.',
        startingPrice: 129.0,
        unitLabel: 'per light',
        whatsIncluded: ['Drilling & mounting', 'Wire connection', 'Voltage test'],
        whatsExcluded: ['False ceiling cutting', 'Chandelier assembly over 5 kg'],
      ),
      TestSubService(
        id: 'elec_4',
        name: 'Room Wiring & Rewiring',
        categoryName: 'Electrician',
        subcategoryName: 'Wiring & Installation',
        imageUrl: 'https://images.unsplash.com/photo-1558494949-ef010cbdcc31?w=500&auto=format&fit=crop&q=80',
        description: 'Concealed or open copper wire laying for room, kitchen, or complete flat.',
        startingPrice: 499.0,
        unitLabel: 'per room',
        whatsIncluded: ['Fire-resistant wire installation', 'Earthing check', 'Circuit testing'],
        whatsExcluded: ['Conduit pipes & casing', 'Wall plastering'],
      ),
      TestSubService(
        id: 'elec_5',
        name: 'MCB & DB Box Repair',
        categoryName: 'Electrician',
        subcategoryName: 'MCB & Fuse Services',
        imageUrl: 'https://images.unsplash.com/photo-1544725176-7c40e5a71c5e?w=500&auto=format&fit=crop&q=80',
        description: 'Fixing frequent tripping MCBs, main breaker replacement & DB box wiring.',
        startingPrice: 249.0,
        unitLabel: 'per MCB',
        whatsIncluded: ['Diagnostic load check', 'Terminal tightening', 'Short circuit test'],
        whatsExcluded: ['New MCB breaker component cost'],
      ),
      TestSubService(
        id: 'elec_6',
        name: 'Inverter & Battery Connection',
        categoryName: 'Electrician',
        subcategoryName: 'Inverter & Battery',
        imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=500&auto=format&fit=crop&q=80',
        description: 'Inverter & battery setup, changeover switch connection & line separation.',
        startingPrice: 399.0,
        unitLabel: 'per setup',
        whatsIncluded: ['Distilled water check', 'Battery terminal connection', 'Overload testing'],
        whatsExcluded: ['Inverter trolley or battery purchase'],
      ),
    ],
    'Plumbing': [
      TestSubService(
        id: 'plumb_1',
        name: 'Tap Repair & Replacement',
        categoryName: 'Plumbing',
        subcategoryName: 'Tap Repair & Replacement',
        imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=500&auto=format&fit=crop&q=80',
        description: 'Fixing leaking taps, washer replacement, broken tap spindles and new tap installation.',
        startingPrice: 149.0,
        unitLabel: 'per tap',
        whatsIncluded: ['Washer change', 'Thread Teflon sealing', 'Pressure test'],
        whatsExcluded: ['New tap fixture or mixer unit'],
      ),
      TestSubService(
        id: 'plumb_2',
        name: 'Pipe Leakage Repair',
        categoryName: 'Plumbing',
        subcategoryName: 'Pipe Leakage Repair',
        imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
        description: 'Repairing leaking CPVC, PVC, GI or copper water pipes and joints.',
        startingPrice: 249.0,
        unitLabel: 'per joint',
        whatsIncluded: ['Leak localization', 'Pipe sealing / socket joint fitment', 'Flow check'],
        whatsExcluded: ['Major concealed wall breaking'],
      ),
      TestSubService(
        id: 'plumb_3',
        name: 'Toilet & Flush Repair',
        categoryName: 'Plumbing',
        subcategoryName: 'Toilet & Flush Repair',
        imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
        description: 'Fixing flush tank leakages, siphon/ballcock mechanism replacement & commode repair.',
        startingPrice: 299.0,
        whatsIncluded: ['Flush mechanism diagnostic', 'Internal valve adjustment', 'Leak sealing'],
        whatsExcluded: ['Ceramic commode replacement'],
      ),
      TestSubService(
        id: 'plumb_4',
        name: 'Drainage & Blockage Cleaning',
        categoryName: 'Plumbing',
        subcategoryName: 'Drainage & Blockage Cleaning',
        imageUrl: 'https://images.unsplash.com/photo-1507089947368-19c1da9775ae?w=500&auto=format&fit=crop&q=80',
        description: 'Unclogging blocked bathroom floor drains, kitchen sinks, washbasins & traps.',
        startingPrice: 349.0,
        whatsIncluded: ['Drain auger cleaning', 'Trap clearing & flushing', 'Sanitizing wash'],
        whatsExcluded: ['Main underground sewer line excavation'],
      ),
      TestSubService(
        id: 'plumb_5',
        name: 'Shower & Washbasin Installation',
        categoryName: 'Plumbing',
        subcategoryName: 'Shower & Washbasin Installation',
        imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
        description: 'Installation or replacement of overhead showers, hand showers, washbasins & mixers.',
        startingPrice: 299.0,
        whatsIncluded: ['Wall bracket drilling', 'Gasket sealing', 'Hot & cold alignment'],
        whatsExcluded: ['Ceramic basin or brass shower kit'],
      ),
      TestSubService(
        id: 'plumb_6',
        name: 'Water Motor & Pump Repair',
        categoryName: 'Plumbing',
        subcategoryName: 'Water Motor & Pump Repair',
        imageUrl: 'https://images.unsplash.com/photo-1507089947368-19c1da9775ae?w=500&auto=format&fit=crop&q=80',
        description: 'Fixing non-priming water pumps, motor capacitor change, pressure switch & installation.',
        startingPrice: 499.0,
        whatsIncluded: ['Check valve test', 'Electrical motor connection', 'Prime pressure check'],
        whatsExcluded: ['Motor winding or new pump unit'],
      ),
      TestSubService(
        id: 'plumb_7',
        name: 'Water Tank Installation & Repair',
        categoryName: 'Plumbing',
        subcategoryName: 'Water Tank Installation & Repair',
        imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
        description: 'Overhead water tank leakage fixing, float valve fitting, inlet/outlet piping & installation.',
        startingPrice: 599.0,
        whatsIncluded: ['Ball valve & float valve setup', 'Tank connector fitment', 'Overflow check'],
        whatsExcluded: ['Plastic water tank unit'],
      ),
      TestSubService(
        id: 'plumb_8',
        name: 'New Plumbing Work',
        categoryName: 'Plumbing',
        subcategoryName: 'New Plumbing Work',
        imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
        description: 'New water pipe line laying, fresh bathroom or kitchen plumbing connections.',
        startingPrice: 999.0,
        whatsIncluded: ['Pipe layout design', 'Joint solvent welding', 'Pressure test'],
        whatsExcluded: ['Masonry wall cutting & plastering'],
      ),
    ],
    'Carpentry': [
      TestSubService(
        id: 'carp_1',
        name: 'Door Lock & Handle Fitting',
        categoryName: 'Carpentry',
        subcategoryName: 'Lock & Hardware',
        imageUrl: 'https://images.unsplash.com/photo-1533090161767-e6ffed986c88?w=500&auto=format&fit=crop&q=80',
        description: 'Installation of Mortise locks, latch locks, handle sets & deadbolts.',
        startingPrice: 249.0,
        whatsIncluded: ['Door chisel work', 'Latch alignment', 'Smooth key test'],
        whatsExcluded: ['Lock hardware set'],
      ),
      TestSubService(
        id: 'carp_2',
        name: 'Furniture & Bed Assembly',
        categoryName: 'Carpentry',
        subcategoryName: 'Furniture Assembly',
        imageUrl: 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=500&auto=format&fit=crop&q=80',
        description: 'Bed assembly, wardrobe fitting, study table & flat-pack furniture setup.',
        startingPrice: 399.0,
        whatsIncluded: ['Hardware tightening', 'Leveling check'],
        whatsExcluded: ['Wall anchoring anchors'],
      ),
    ],
    'RO / Water Purifier Service': [
      TestSubService(
        id: 'ro_1',
        name: 'RO Filter & Membrane Replacement',
        categoryName: 'RO / Water Purifier Service',
        subcategoryName: 'Filter & Membrane Replacement',
        imageUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=500&auto=format&fit=crop&q=80',
        description: 'Complete filter change (Sediment, Carbon, RO Membrane) and TDS calibration.',
        startingPrice: 499.0,
        whatsIncluded: ['Filter replacement labor', 'TDS testing', 'Leakage test'],
        whatsExcluded: ['Extra booster pump if faulty'],
      ),
    ],
    "Women's Salon & Beauty": [
      TestSubService(
        id: 'sal_1',
        name: 'Fruit / Gold Glow Facial',
        categoryName: "Women's Salon & Beauty",
        subcategoryName: 'Facial & Skin Care',
        imageUrl: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?w=500&auto=format&fit=crop&q=80',
        description: 'Deep cleansing, steam, blackhead removal, fruit/gold facial & face mask at home.',
        startingPrice: 699.0,
        whatsIncluded: ['Hygienic single-use kit', 'Facial massage'],
        whatsExcluded: ['Hair styling'],
      ),
    ],
    'Makeup Services': [
      TestSubService(
        id: 'mu_1',
        name: 'HD Party Makeover & Hair',
        categoryName: 'Makeup Services',
        subcategoryName: 'Party Makeup',
        imageUrl: 'https://images.unsplash.com/photo-1487412720507-e7ab37603c6f?w=500&auto=format&fit=crop&q=80',
        description: 'HD party makeup, eye makeup, false lashes, draping & hair styling by senior artist.',
        startingPrice: 1999.0,
        whatsIncluded: ['Branded cosmetics', 'Saree/Lehenga draping', 'Lashes'],
        whatsExcluded: ['Hair extensions'],
      ),
    ],
    'CCTV / Security Installation': [
      TestSubService(
        id: 'cctv_1',
        name: 'IP & HD Camera Setup',
        categoryName: 'CCTV / Security Installation',
        subcategoryName: 'CCTV Installation',
        imageUrl: 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?w=500&auto=format&fit=crop&q=80',
        description: 'Mounting cameras, DVR/NVR configuration, mobile app live stream pairing.',
        startingPrice: 499.0,
        unitLabel: 'per camera',
        whatsIncluded: ['BNC/DC connector fitting', 'Mobile remote view setup'],
        whatsExcluded: ['CCTV camera hardware & hard disk'],
      ),
    ],
    'Cooking Assistance': [
      TestSubService(
        id: 'cook_1',
        name: 'Daily Meal Cook (Lunch & Dinner)',
        categoryName: 'Cooking Assistance',
        subcategoryName: 'Daily Cooking',
        imageUrl: 'https://images.unsplash.com/photo-1556910103-1c02745aae4d?w=500&auto=format&fit=crop&q=80',
        description: 'Experienced North Indian cook for fresh Roti, Sabzi, Dal & Rice preparation.',
        startingPrice: 299.0,
        unitLabel: 'per visit',
        whatsIncluded: ['Cooking for up to 5 people', 'Kitchen counter wipe'],
        whatsExcluded: ['Grocery purchasing'],
      ),
    ],
    'AC & Appliance Repair': [
      TestSubService(
        id: 'ac_1',
        name: 'AC Foam Jet Servicing',
        categoryName: 'AC & Appliance Repair',
        subcategoryName: 'AC Services',
        imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=500&auto=format&fit=crop&q=80',
        description: 'High-pressure foam jet cleaning for split/window AC indoor & outdoor units.',
        startingPrice: 599.0,
        whatsIncluded: ['Jacket cleaning', 'Filter wash', 'Gas pressure check'],
        whatsExcluded: ['Gas top-up (charged separately if needed)'],
      ),
      TestSubService(
        id: 'ac_2',
        name: 'AC Refrigerant Gas Charging',
        categoryName: 'AC & Appliance Repair',
        subcategoryName: 'AC Services',
        imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=500&auto=format&fit=crop&q=80',
        description: 'R32 / R410 / R22 refrigerant refilling with leak testing.',
        startingPrice: 1499.0,
        whatsIncluded: ['Nitrogen leak test', 'Complete vacuuming', 'Gas refilling'],
        whatsExcluded: ['Compressor replacement'],
      ),
    ],
    'Home Cleaning': [
      TestSubService(
        id: 'clean_1',
        name: 'Full House Deep Cleaning',
        categoryName: 'Home Cleaning',
        subcategoryName: 'Full Home Deep Cleaning',
        imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=500&auto=format&fit=crop&q=80',
        description: 'Complete 360° deep cleaning of bedrooms, living area, kitchen, balcony & bathrooms.',
        startingPrice: 1999.0,
        unitLabel: 'per BHK',
        pricingType: 'per_bhk',
        whatsIncluded: ['Floor scrubbing machine', 'Window glass cleaning', 'Cobweb removal'],
        whatsExcluded: ['Inside wardrobe organization'],
      ),
    ],
    'Pest Control': [
      TestSubService(
        id: 'pest_1',
        name: 'Cockroach & Ant Herbal Gel',
        categoryName: 'Pest Control',
        subcategoryName: 'Cockroach Control',
        imageUrl: 'https://images.unsplash.com/photo-1611284446314-60a58ac0deb9?w=500&auto=format&fit=crop&q=80',
        description: 'Odorless herbal gel application in kitchen cabinets, drains & corners.',
        startingPrice: 799.0,
        whatsIncluded: ['Single-visit gel application', 'Drain spray', '6-month warranty'],
        whatsExcluded: ['Bedbug chemical spray'],
      ),
    ],
    'Home Painting': [
      TestSubService(
        id: 'paint_1',
        name: 'Interior Wall Painting',
        categoryName: 'Home Painting',
        subcategoryName: 'Interior Painting',
        imageUrl: 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?w=500&auto=format&fit=crop&q=80',
        description: 'Wall putty, primer coat & 2 coats of premium washable emulsion paint.',
        startingPrice: 12.0,
        unitLabel: 'per sq.ft.',
        pricingType: 'per_sqft',
        whatsIncluded: ['Furniture masking & covering', 'Sanding', '2 coats emulsion'],
        whatsExcluded: ['Major wall seepage civil work'],
      ),
    ],
    'Home Improvement': [
      TestSubService(
        id: 'imp_1',
        name: 'POP & False Ceiling Repair',
        categoryName: 'Home Improvement',
        subcategoryName: 'False Ceiling',
        imageUrl: 'https://images.unsplash.com/photo-1503387762-592deb58ef4e?w=500&auto=format&fit=crop&q=80',
        description: 'Gypsum board patch work, ceiling crack filling & cornice molding repair.',
        startingPrice: 499.0,
        whatsIncluded: ['Gypsum putty finish', 'Surface smoothing'],
        whatsExcluded: ['Electrical light fixture re-wiring'],
      ),
    ],
    "Men's Grooming": [
      TestSubService(
        id: 'mg_1',
        name: 'Haircut & Beard Trim Combo',
        categoryName: "Men's Grooming",
        subcategoryName: 'Haircut & Beard Combo',
        imageUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?w=500&auto=format&fit=crop&q=80',
        description: 'Precision haircut, razor beard shaping, head wash & soothing aftershave.',
        startingPrice: 299.0,
        whatsIncluded: ['Sanitized cape & tools', 'Head wash'],
        whatsExcluded: ['Hair color'],
      ),
    ],
    'Massage & Spa': [
      TestSubService(
        id: 'spa_1',
        name: 'Deep Tissue Body Massage (60m)',
        categoryName: 'Massage & Spa',
        subcategoryName: 'Body Massage',
        imageUrl: 'https://images.unsplash.com/photo-1544161515-4ab6ce6db874?w=500&auto=format&fit=crop&q=80',
        description: '60-min therapeutic muscle tension release massage by certified therapist at home.',
        startingPrice: 1299.0,
        whatsIncluded: ['Disposable bedsheets', 'Aromatic oils', 'Hot towel wipe'],
        whatsExcluded: ['Steam bath setup'],
      ),
    ],
    'Household Help': [
      TestSubService(
        id: 'hh_1',
        name: 'Daily Maid / Cleaning Assistant',
        categoryName: 'Household Help',
        subcategoryName: 'Daily House Cleaning',
        imageUrl: 'https://images.unsplash.com/photo-1527515637462-cff94eecc1ac?w=500&auto=format&fit=crop&q=80',
        description: 'Sweeping, mopping, dusting, utensil washing & daily domestic chores helper.',
        startingPrice: 249.0,
        unitLabel: 'per visit',
        whatsIncluded: ['2 hours of household chores', 'Sweeping & mopping'],
        whatsExcluded: ['Cooking meals'],
      ),
    ],
  };

  /// Category-Specific Dynamic Questions Map
  static final Map<String, List<TestBookingQuestion>> categoryQuestions = {
    'Electrician': const [
      TestBookingQuestion(
        id: 'q_elec_1',
        categoryName: 'Electrician',
        questionText: 'Are you using existing equipment or new equipment?',
        questionType: 'single_choice',
        options: ['Existing Equipment (Repair/Replace)', 'New Equipment (Fresh Installation)'],
      ),
      TestBookingQuestion(
        id: 'q_elec_2',
        categoryName: 'Electrician',
        questionText: 'Is the power supply active in your area?',
        questionType: 'single_choice',
        options: ['Yes, Active', 'No, Power Cut', 'Frequent Tripping'],
      ),
    ],
    'Plumbing': const [
      TestBookingQuestion(
        id: 'q_plumb_1',
        categoryName: 'Plumbing',
        questionText: 'Service Requirement Type:',
        questionType: 'single_choice',
        options: ['Repair Existing Fitting', 'Install New Fitting / Pipe', 'Unclog Drainage Blockage'],
      ),
      TestBookingQuestion(
        id: 'q_plumb_2',
        categoryName: 'Plumbing',
        questionText: 'Primary Plumbing Fixture Area:',
        questionType: 'single_choice',
        options: ['Bathroom', 'Kitchen Sink', 'Washbasin', 'Overhead Tank', 'Water Motor / Pump', 'Main Supply Line'],
      ),
      TestBookingQuestion(
        id: 'q_plumb_3',
        categoryName: 'Plumbing',
        questionText: 'Is water leakage actively overflowing?',
        questionType: 'single_choice',
        options: ['Yes, Active Leakage', 'Dripping Slowly', 'No Leakage / New Work'],
      ),
    ],
    'Carpentry': const [
      TestBookingQuestion(
        id: 'q_carp_1',
        categoryName: 'Carpentry',
        questionText: 'Select furniture / woodwork item:',
        questionType: 'single_choice',
        options: ['Door & Lock', 'Bed / Wardrobe', 'Modular Kitchen Cabinet', 'Chair / Table', 'Window / Hinge', 'Wall Shelf'],
      ),
      TestBookingQuestion(
        id: 'q_carp_2',
        categoryName: 'Carpentry',
        questionText: 'Select wood material type:',
        questionType: 'single_choice',
        options: ['Plywood / Laminate', 'Solid Teak Wood', 'MDF / Engineered Wood', 'Not Sure'],
      ),
    ],
    'RO / Water Purifier Service': const [
      TestBookingQuestion(
        id: 'q_ro_1',
        categoryName: 'RO / Water Purifier Service',
        questionText: 'Select your RO Water Purifier Brand:',
        questionType: 'single_choice',
        options: ['Kent', 'Aquaguard / Eureka Forbes', 'Livpure', 'Pureit', 'Havells', 'LG', 'Other Brand'],
      ),
      TestBookingQuestion(
        id: 'q_ro_2',
        categoryName: 'RO / Water Purifier Service',
        questionText: 'Usage Purpose:',
        questionType: 'single_choice',
        options: ['Domestic (Home)', 'Commercial (Office/Restaurant)'],
      ),
    ],
    "Women's Salon & Beauty": const [
      TestBookingQuestion(
        id: 'q_sal_1',
        categoryName: "Women's Salon & Beauty",
        questionText: 'Skin / Hair Sensitivity Info:',
        questionType: 'single_choice',
        options: ['Normal Skin', 'Sensitive Skin', 'Dry / Oily Skin'],
      ),
    ],
    'Makeup Services': const [
      TestBookingQuestion(
        id: 'q_mu_1',
        categoryName: 'Makeup Services',
        questionText: 'Occasion Type:',
        questionType: 'single_choice',
        options: ['Party / Event', 'Bridal Makeup', 'Engagement / Reception', 'Haldi / Mehendi'],
      ),
      TestBookingQuestion(
        id: 'q_mu_2',
        categoryName: 'Makeup Services',
        questionText: 'Additional Requirements:',
        questionType: 'multi_choice',
        options: ['Hairstyling', 'Saree / Lehenga Draping', 'False Eyelashes', 'Nail Art'],
      ),
    ],
    'CCTV / Security Installation': const [
      TestBookingQuestion(
        id: 'q_cctv_1',
        categoryName: 'CCTV / Security Installation',
        questionText: 'Property Type:',
        questionType: 'single_choice',
        options: ['Independent House', 'Apartment', 'Retail Shop / Showroom', 'Office / Warehouse'],
      ),
    ],
    'Cooking Assistance': const [
      TestBookingQuestion(
        id: 'q_cook_1',
        categoryName: 'Cooking Assistance',
        questionText: 'Family Dietary Preference:',
        questionType: 'single_choice',
        options: ['Pure Vegetarian', 'Vegetarian & Non-Vegetarian', 'Jain Food'],
      ),
      TestBookingQuestion(
        id: 'q_cook_2',
        categoryName: 'Cooking Assistance',
        questionText: 'Number of Family Members:',
        questionType: 'single_choice',
        options: ['1 - 2 People', '3 - 5 People', '6+ People'],
      ),
    ],
    'AC & Appliance Repair': const [
      TestBookingQuestion(
        id: 'q_ac_1',
        categoryName: 'AC & Appliance Repair',
        questionText: 'Select Appliance Brand:',
        questionType: 'single_choice',
        options: ['Voltas', 'LG', 'Daikin', 'Samsung', 'Whirlpool', 'Godrej', 'Haier', 'Other'],
      ),
      TestBookingQuestion(
        id: 'q_ac_2',
        categoryName: 'AC & Appliance Repair',
        questionText: 'Primary Fault Symptom:',
        questionType: 'single_choice',
        options: ['Not Cooling / Heating', 'Water Leakage', 'No Power / Dead', 'Strange Noise', 'Gas Leakage'],
      ),
    ],
    'Home Cleaning': const [
      TestBookingQuestion(
        id: 'q_clean_1',
        categoryName: 'Home Cleaning',
        questionText: 'Select Property Size:',
        questionType: 'single_choice',
        options: ['1 BHK', '2 BHK', '3 BHK', '4 BHK / Villa'],
      ),
      TestBookingQuestion(
        id: 'q_clean_2',
        categoryName: 'Home Cleaning',
        questionText: 'Furnished State:',
        questionType: 'single_choice',
        options: ['Fully Furnished', 'Semi Furnished', 'Empty / Move-In / Move-Out'],
      ),
    ],
    'Pest Control': const [
      TestBookingQuestion(
        id: 'q_pest_1',
        categoryName: 'Pest Control',
        questionText: 'Target Pest Type:',
        questionType: 'single_choice',
        options: ['Cockroach & Ants', 'Termite', 'Bed Bugs', 'Mosquitoes', 'Rodents / Rats'],
      ),
    ],
    'Home Painting': const [
      TestBookingQuestion(
        id: 'q_paint_1',
        categoryName: 'Home Painting',
        questionText: 'Painting Scope:',
        questionType: 'single_choice',
        options: ['Full House Interior', 'Single Room', 'Exterior Painting', 'Touch-up & Seepage Repair'],
      ),
    ],
    'Home Improvement': const [
      TestBookingQuestion(
        id: 'q_imp_1',
        categoryName: 'Home Improvement',
        questionText: 'Improvement Area:',
        questionType: 'single_choice',
        options: ['False Ceiling', 'Modular Kitchen', 'Bathroom Upgrade', 'Wall Panels', 'Waterproofing'],
      ),
    ],
    "Men's Grooming": const [
      TestBookingQuestion(
        id: 'q_mg_1',
        categoryName: "Men's Grooming",
        questionText: 'Preferred Hair Cut Style:',
        questionType: 'single_choice',
        options: ['Classic Fade', 'Crew Cut', 'Beard Trim & Shape', 'Scissors Only'],
      ),
    ],
    'Massage & Spa': const [
      TestBookingQuestion(
        id: 'q_spa_1',
        categoryName: 'Massage & Spa',
        questionText: 'Massage Therapy Duration:',
        questionType: 'single_choice',
        options: ['60 Minutes', '90 Minutes', '120 Minutes'],
      ),
    ],
    'Household Help': const [
      TestBookingQuestion(
        id: 'q_hh_1',
        categoryName: 'Household Help',
        questionText: 'Booking Schedule:',
        questionType: 'single_choice',
        options: ['One-time Visit', 'Daily (Monthly Package)', 'Alternate Days'],
      ),
    ],
  };

  static double getInspectionFee(String categoryName) {
    switch (categoryName) {
      case 'Electrician':
      case 'Plumbing':
      case 'Carpentry':
        return 99.0;
      case 'AC & Appliance Repair':
      case 'CCTV / Security Installation':
      case 'RO / Water Purifier Service':
        return 149.0;
      case 'Home Painting':
      case 'Home Improvement':
        return 199.0;
      default:
        return 99.0;
    }
  }

  static List<TestSubService> getSubServices(String categoryName) {
    return catalog[categoryName] ?? catalog['Electrician']!;
  }

  static List<TestBookingQuestion> getQuestions(String categoryName) {
    return categoryQuestions[categoryName] ?? categoryQuestions['Electrician']!;
  }
}
